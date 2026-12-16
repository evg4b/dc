function New-DcCompletion {
    param([string] $Text, [string] $Tooltip = $Text, [string] $Type = 'ParameterValue')
    [System.Management.Automation.CompletionResult]::new($Text, $Text, $Type, $Tooltip)
}

function Get-DcCompletion {
    <#
    .SYNOPSIS
    Completion results for dc / dcw: subcommands, flags, services, profiles.
    #>
    param(
        [string] $WordToComplete,
        [System.Management.Automation.Language.CommandAst] $CommandAst,
        [int] $CursorPosition
    )

    # tokens before the word being completed (skip the command name itself)
    $tokens = @($CommandAst.CommandElements |
        Select-Object -Skip 1 |
        Where-Object { $_.Extent.EndOffset -lt $CursorPosition -or
            ($_.Extent.EndOffset -eq $CursorPosition -and -not $WordToComplete) } |
        ForEach-Object { $_.Extent.Text.Trim('"', "'") })

    $previous = if ($tokens.Count -gt 0) { $tokens[-1] } else { $null }
    $split = Split-DcArgument -Arguments $tokens

    $project = $null
    try {
        $project = Get-ComposeProject -Files (Find-ComposeFile -Arguments $split.Global)
    }
    catch { }

    # value of a flag
    if ($previous -eq '--profile') {
        if ($project) {
            $project.Profiles | Where-Object { $_ -like "$WordToComplete*" } | ForEach-Object { New-DcCompletion $_ "profile $_" }
        }
        return
    }
    if ($previous -in $script:ComposeGlobalValueFlags) { return }  # let PowerShell complete paths

    if (-not $split.Command) {
        if ($WordToComplete.StartsWith('-')) {
            @($script:ComposeGlobalValueFlags + @('--dry-run', '--compatibility', '--all-resources', '--version')) |
                Where-Object { $_ -like "$WordToComplete*" } |
                ForEach-Object { New-DcCompletion $_ $_ 'ParameterName' }
            return
        }
        $script:ComposeSubcommands | Where-Object { $_ -like "$WordToComplete*" } | ForEach-Object {
            $def = $script:DcCommands[$_]
            New-DcCompletion $_ $(if ($def) { $def.Description } else { "docker compose $_" }) 'Command'
        }
        return
    }

    $def = $script:DcCommands[$split.Command]

    if ($WordToComplete.StartsWith('-')) {
        $flags = @($script:PickFlag)
        if ($def) { $flags += $def.Options }
        $flags | Where-Object { $_ -like "$WordToComplete*" } | ForEach-Object { New-DcCompletion $_ $_ 'ParameterName' }
        return
    }

    if (-not $project) { return }

    # exec/run: only the first positional is a service, the rest is the container command
    if ($def -and $def.Services -eq 'Single' -and (Test-DcHasPositional $split.Rest)) { return }

    $already = @($split.Rest | Where-Object { -not $_.StartsWith('-') })
    $project.Services |
        Where-Object { $_.Name -like "$WordToComplete*" -and $_.Name -notin $already } |
        ForEach-Object {
            $tip = $_.Name
            if ($_.Image) { $tip += "  image: $($_.Image)" }
            if ($_.Build) { $tip += '  (build)' }
            if ($_.Profiles.Count -gt 0) { $tip += "  profiles: $($_.Profiles -join ',')" }
            New-DcCompletion $_.Name $tip
        }
}

function Register-DcCompleter {
    $completer = {
        param($wordToComplete, $commandAst, $cursorPosition)
        Get-DcCompletion -WordToComplete $wordToComplete -CommandAst $commandAst -CursorPosition $cursorPosition
    }
    Register-ArgumentCompleter -Native -CommandName 'dc', 'dcw' -ScriptBlock $completer
}
