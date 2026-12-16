$script:WindowsEnginePipe = 'npipe:////./pipe/docker_engine_windows'
$script:HasDesktopWindowsContext = $null

function Get-DcEngineArgument {
    <#
    .SYNOPSIS
    Returns docker CLI global arguments that select the target engine.

    .DESCRIPTION
    Engine 'Default' uses whatever docker is configured for.
    Engine 'Windows' targets the Windows containers engine:
      1. $env:DCW_CONTEXT if set (name of a docker context);
      2. the 'desktop-windows' context if it exists (Docker Desktop);
      3. otherwise the Windows engine named pipe via --host.
    #>
    param([ValidateSet('Default', 'Windows')][string] $Engine = 'Default')

    if ($Engine -eq 'Default') { return , @() }

    if ($env:DCW_CONTEXT) { return , @('--context', $env:DCW_CONTEXT) }

    if ($null -eq $script:HasDesktopWindowsContext) {
        $contexts = & docker context ls --format '{{.Name}}' 2>$null
        $script:HasDesktopWindowsContext = [bool]($contexts -contains 'desktop-windows')
    }
    if ($script:HasDesktopWindowsContext) { return , @('--context', 'desktop-windows') }

    $hostUri = if ($env:DCW_HOST) { $env:DCW_HOST } else { $script:WindowsEnginePipe }
    , @('--host', $hostUri)
}

function Invoke-DockerCompose {
    <#
    .SYNOPSIS
    Runs `docker [engine args] compose <Arguments>` and preserves the exit code.
    #>
    param(
        [string[]] $Arguments = @(),
        [ValidateSet('Default', 'Windows')][string] $Engine = 'Default',
        [switch] $PassThru
    )

    $engineArgs = Get-DcEngineArgument -Engine $Engine
    $all = @($engineArgs) + @('compose') + @($Arguments)

    if ($env:DC_DEBUG) {
        Write-Host ('> docker ' + ($all -join ' ')) -ForegroundColor DarkGray
    }

    if ($PassThru) {
        return & docker @all
    }
    & docker @all
    $global:LASTEXITCODE = $LASTEXITCODE
}

function Get-DcRunningService {
    <#
    .SYNOPSIS
    Names of services of the current project that have running containers.
    #>
    param(
        [string[]] $ComposeArguments = @(),
        [ValidateSet('Default', 'Windows')][string] $Engine = 'Default'
    )

    $engineArgs = Get-DcEngineArgument -Engine $Engine
    $out = & docker @engineArgs compose @ComposeArguments ps --services --status running 2>$null
    if ($LASTEXITCODE -ne 0) { return , @() }
    , @($out | Where-Object { $_ })
}
