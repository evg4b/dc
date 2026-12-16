$script:PickFlag = '--pick'

function Split-DcCommandLine {
    <#
    .SYNOPSIS
    Splits a typed command line into tokens, honouring single/double quotes.
    #>
    param([string] $Line)

    $tokens = [regex]::Matches($Line, '"([^"]*)"|''([^'']*)''|(\S+)')
    , @($tokens | ForEach-Object {
            if ($_.Groups[1].Success) { $_.Groups[1].Value }
            elseif ($_.Groups[2].Success) { $_.Groups[2].Value }
            else { $_.Groups[3].Value }
        })
}

function Test-DcHasPositional {
    param([string[]] $Tokens = @())
    [bool]($Tokens | Where-Object { -not $_.StartsWith('-') } | Select-Object -First 1)
}

function Format-DcCommandLine {
    param([string] $Name, [string[]] $Arguments)

    $quoted = $Arguments | ForEach-Object {
        if ($_ -match '[\s"''`$;&|]') { "'" + ($_ -replace "'", "''") + "'" } else { $_ }
    }
    (@($Name) + @($quoted)) -join ' '
}

function Add-DcHistory {
    param([string] $Line)

    $psrl = 'Microsoft.PowerShell.PSConsoleReadLine' -as [type]
    if ($psrl) {
        try { $psrl::AddToHistory($Line) } catch { }
    }
}

function Resolve-DcInteractiveArgument {
    <#
    .SYNOPSIS
    Completes a partial dc argument list by asking the user with gum.
    Returns the full argument list for docker compose.

    .DESCRIPTION
    - no subcommand        -> choose a command, its flags and services
    - '--pick' anywhere    -> choose services for the given command
    - exec/run w/o service -> choose a service and the command to run
    #>
    param(
        [string[]] $Arguments = @(),
        [ValidateSet('Default', 'Windows')][string] $Engine = 'Default'
    )

    $split = Split-DcArgument -Arguments $Arguments
    $forcePick = $split.Rest -contains $script:PickFlag
    $rest = @($split.Rest | Where-Object { $_ -ne $script:PickFlag })
    $command = $split.Command
    $chooseFlags = $false

    $files = Find-ComposeFile -Arguments $split.Global
    $project = Get-ComposeProject -Files $files
    if (-not $project) {
        throw "No compose file found in '$((Get-Location).ProviderPath)' or its parents."
    }

    if (-not $command) {
        $labels = foreach ($name in $script:DcCommands.Keys) {
            '{0,-8} {1}' -f $name, $script:DcCommands[$name].Description
        }
        $header = "$($project.Name) ($(@($project.Services).Count) services)" + $(if ($Engine -eq 'Windows') { ' [windows engine]' })
        $picked = Select-DcItem -Items $labels -Header $header
        $command = ($picked[0] -split '\s+', 2)[0]
        $chooseFlags = $true
    }

    $def = $script:DcCommands[$command]
    if (-not $def) {
        return , @($split.Global + @($command) + $rest)
    }

    $flags = @()
    if ($chooseFlags -and $def.Options.Count -gt 0) {
        $flags = Select-DcItem -Items $def.Options -Header "docker compose $command - flags" -Multiple -Selected $def.Defaults
    }

    $services = @()
    $needService = $def.Services -ne 'None' -and ($chooseFlags -or $forcePick -or
        ($def.Services -eq 'Single' -and -not (Test-DcHasPositional $rest)))

    if ($needService) {
        $candidates = Get-DcServiceCandidate -Project $project -Source $def.Source -ComposeArguments $split.Global -Engine $Engine
        if ($candidates.Count -eq 0) {
            $what = if ($def.Source -eq 'Running') { 'running services' } else { 'matching services' }
            throw "No $what in project '$($project.Name)'."
        }

        if ($def.Services -eq 'Single') {
            $services = Select-DcItem -Items $candidates -Header "docker compose $command - service"
        }
        else {
            $services = Select-DcItem -Items $candidates -Header "docker compose $command - services (none = all)" -Multiple
        }
    }

    $inner = @()
    if ($def['Command'] -and $services.Count -gt 0 -and -not (Test-DcHasPositional $rest)) {
        $default = if ($Engine -eq 'Windows') { 'powershell' } else { 'sh' }
        $line = Read-DcInput -Header "Command to run in '$($services[0])'" -Placeholder $default -Value $default
        if ([string]::IsNullOrWhiteSpace($line)) { $line = $default }
        $inner = Split-DcCommandLine -Line $line
    }

    , @($split.Global + @($command) + @($flags) + $rest + @($services) + @($inner))
}

function Test-DcNeedsInteraction {
    param([string[]] $Arguments = @())

    if ($Arguments.Count -eq 0) { return $true }
    if ($Arguments -contains $script:PickFlag) { return $true }

    $split = Split-DcArgument -Arguments $Arguments
    if (-not $split.Command) {
        # only global flags (dc -f other.yml) -> interactive, unless asking for help/version
        return -not ($Arguments | Where-Object { $_ -in '-h', '--help', '-v', '--version', '--dry-run' })
    }
    $def = $script:DcCommands[$split.Command]
    [bool]($def -and $def.Services -eq 'Single' -and $def['Command'] -and -not (Test-DcHasPositional $split.Rest))
}
