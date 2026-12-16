function Invoke-DcCore {
    param(
        [string[]] $Arguments = @(),
        [ValidateSet('Default', 'Windows')][string] $Engine = 'Default',
        [string] $Name = 'dc'
    )

    $final = $Arguments
    if (Test-DcNeedsInteraction -Arguments $Arguments) {
        try {
            $final = Resolve-DcInteractiveArgument -Arguments $Arguments -Engine $Engine
        }
        catch [System.OperationCanceledException] {
            Write-Host 'Cancelled.' -ForegroundColor DarkGray
            $global:LASTEXITCODE = 130
            return
        }

        $line = Format-DcCommandLine -Name $Name -Arguments $final
        Write-Host "> $line" -ForegroundColor Cyan
        Add-DcHistory -Line $line
    }

    Invoke-DockerCompose -Arguments $final -Engine $Engine
}

function dc {
    <#
    .SYNOPSIS
    Smart wrapper around `docker compose`.

    .DESCRIPTION
    With arguments it behaves exactly like `docker compose`:
        dc up -d
        dc logs -f web

    Interactive mode (requires gum) starts when:
        dc                  choose a command, its flags and services
        dc up --pick        choose services for the given command
        dc exec             choose a running service and the command to run

    The resolved command is echoed and added to PSReadLine history, so it
    can be repeated with the Up arrow.

    Environment:
        DC_DEBUG=1          print the docker command line before running

    .EXAMPLE
    dc

    .EXAMPLE
    dc up -d --build

    .EXAMPLE
    dc logs --pick
    #>
    Invoke-DcCore -Arguments ([string[]]$args) -Engine Default -Name 'dc'
}

function dcw {
    <#
    .SYNOPSIS
    Same as dc, but targets the Windows containers engine.

    .DESCRIPTION
    The engine is selected via (first match wins):
        $env:DCW_CONTEXT    name of a docker context
        desktop-windows     Docker Desktop context, if it exists
        $env:DCW_HOST       docker host URI
        npipe:////./pipe/docker_engine_windows

    Your default docker context is not switched.

    .EXAMPLE
    dcw up -d

    .EXAMPLE
    dcw exec
    #>
    Invoke-DcCore -Arguments ([string[]]$args) -Engine Windows -Name 'dcw'
}
