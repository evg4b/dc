# Catalog of docker compose commands offered in interactive mode.
#   Services : None | Multi | Single  - how services are selected
#   Source   : All | Running | Build | Image - which services are offered
#   Options  : flags offered for selection; Defaults are preselected
#   Command  : $true if a command line to run inside the container is asked for
$script:DcCommands = [ordered]@{
    'up'      = @{ Description = 'Create and start containers'; Services = 'Multi'; Source = 'All'
        Options = @('-d', '--build', '--force-recreate', '--remove-orphans', '--wait', '--no-deps', '--pull=always'); Defaults = @('-d') }
    'down'    = @{ Description = 'Stop and remove containers, networks'; Services = 'None'; Source = 'All'
        Options = @('--remove-orphans', '-v', '--rmi=local'); Defaults = @() }
    'restart' = @{ Description = 'Restart service containers'; Services = 'Multi'; Source = 'Running'
        Options = @(); Defaults = @() }
    'stop'    = @{ Description = 'Stop services'; Services = 'Multi'; Source = 'Running'
        Options = @(); Defaults = @() }
    'start'   = @{ Description = 'Start existing services'; Services = 'Multi'; Source = 'All'
        Options = @(); Defaults = @() }
    'logs'    = @{ Description = 'View output from containers'; Services = 'Multi'; Source = 'All'
        Options = @('-f', '--tail=100', '-t', '--no-log-prefix'); Defaults = @('-f', '--tail=100') }
    'exec'    = @{ Description = 'Execute a command in a running container'; Services = 'Single'; Source = 'Running'
        Options = @(); Defaults = @(); Command = $true }
    'run'     = @{ Description = 'Run a one-off command on a service'; Services = 'Single'; Source = 'All'
        Options = @('--rm', '--build', '--no-deps', '--service-ports'); Defaults = @('--rm'); Command = $true }
    'build'   = @{ Description = 'Build or rebuild services'; Services = 'Multi'; Source = 'Build'
        Options = @('--no-cache', '--pull'); Defaults = @() }
    'pull'    = @{ Description = 'Pull service images'; Services = 'Multi'; Source = 'Image'
        Options = @('--ignore-pull-failures', '-q'); Defaults = @() }
    'ps'      = @{ Description = 'List containers'; Services = 'Multi'; Source = 'All'
        Options = @('-a'); Defaults = @() }
    'top'     = @{ Description = 'Display running processes'; Services = 'Multi'; Source = 'Running'
        Options = @(); Defaults = @() }
    'rm'      = @{ Description = 'Remove stopped service containers'; Services = 'Multi'; Source = 'All'
        Options = @('-f', '-s', '-v'); Defaults = @('-f') }
    'kill'    = @{ Description = 'Force stop service containers'; Services = 'Multi'; Source = 'Running'
        Options = @(); Defaults = @() }
    'watch'   = @{ Description = 'Watch build context and rebuild on change'; Services = 'Multi'; Source = 'All'
        Options = @('--no-up', '--prune'); Defaults = @() }
    'images'  = @{ Description = 'List images used by containers'; Services = 'Multi'; Source = 'All'
        Options = @(); Defaults = @() }
    'config'  = @{ Description = 'Render the resolved compose model'; Services = 'None'; Source = 'All'
        Options = @('--services', '--profiles', '--images', '-q'); Defaults = @() }
}

# Every docker compose subcommand, used for completion.
$script:ComposeSubcommands = @(
    'attach', 'build', 'commit', 'config', 'cp', 'create', 'down', 'events', 'exec', 'export', 'images',
    'kill', 'logs', 'ls', 'pause', 'port', 'ps', 'publish', 'pull', 'push', 'restart', 'rm', 'run',
    'scale', 'start', 'stats', 'stop', 'top', 'unpause', 'up', 'version', 'volumes', 'wait', 'watch'
)

# Global docker compose flags that consume the next token as their value.
$script:ComposeGlobalValueFlags = @(
    '-f', '--file', '-p', '--project-name', '--profile', '--env-file', '--project-directory',
    '--ansi', '--progress', '--parallel'
)

function Split-DcArgument {
    <#
    .SYNOPSIS
    Splits raw dc arguments into global compose flags, the subcommand and
    the rest.
    #>
    param([string[]] $Arguments = @())

    $globalArgs = [System.Collections.Generic.List[string]]::new()
    $i = 0
    while ($i -lt $Arguments.Count) {
        $arg = $Arguments[$i]
        if (-not $arg.StartsWith('-')) { break }
        $globalArgs.Add($arg)
        if ($arg -in $script:ComposeGlobalValueFlags -and $i + 1 -lt $Arguments.Count) {
            $globalArgs.Add($Arguments[++$i])
        }
        $i++
    }

    $command = if ($i -lt $Arguments.Count) { $Arguments[$i] } else { $null }
    $rest = if ($i + 1 -lt $Arguments.Count) { $Arguments[($i + 1)..($Arguments.Count - 1)] } else { @() }

    [pscustomobject]@{
        Global  = $globalArgs.ToArray()
        Command = $command
        Rest    = @($rest)
    }
}

function Get-DcServiceCandidate {
    <#
    .SYNOPSIS
    Services offered for a given catalog source.
    #>
    param(
        [Parameter(Mandatory)] $Project,
        [ValidateSet('All', 'Running', 'Build', 'Image')][string] $Source = 'All',
        [string[]] $ComposeArguments = @(),
        [string] $Engine = 'Default'
    )

    switch ($Source) {
        'Running' {
            $running = Get-DcRunningService -ComposeArguments $ComposeArguments -Engine $Engine
            # keep compose file order
            return , @($Project.Services.Name | Where-Object { $_ -in $running })
        }
        'Build' { return , @($Project.Services | Where-Object { $_.Build } | ForEach-Object Name) }
        'Image' { return , @($Project.Services | Where-Object { $_.Image } | ForEach-Object Name) }
        default { return , @($Project.Services.Name) }
    }
}
