$script:ComposeFileNames = @(
    'compose.yaml'
    'compose.yml'
    'docker-compose.yaml'
    'docker-compose.yml'
)

$script:ComposeOverrideNames = @(
    'compose.override.yaml'
    'compose.override.yml'
    'docker-compose.override.yaml'
    'docker-compose.override.yml'
)

function Get-ComposeFileArgument {
    <#
    .SYNOPSIS
    Extracts compose files passed explicitly via -f / --file from an argument list.
    #>
    param([string[]] $Arguments)

    $files = [System.Collections.Generic.List[string]]::new()
    for ($i = 0; $i -lt $Arguments.Count; $i++) {
        $arg = $Arguments[$i]
        if ($arg -in '-f', '--file') {
            if ($i + 1 -lt $Arguments.Count) { $files.Add($Arguments[++$i]) }
        }
        elseif ($arg -like '--file=*') { $files.Add($arg.Substring(7)) }
        elseif ($arg -like '-f=*') { $files.Add($arg.Substring(3)) }
    }
    , $files.ToArray()
}

function Find-ComposeFile {
    <#
    .SYNOPSIS
    Resolves the list of compose files the same way docker compose does.

    .DESCRIPTION
    Priority:
      1. Files passed with -f / --file in the argument list.
      2. COMPOSE_FILE environment variable (split by COMPOSE_PATH_SEPARATOR or ';').
      3. The first compose.yaml / docker-compose.yml found in the current
         directory or any parent, plus its override file if present.
    #>
    param(
        [string[]] $Arguments = @(),
        [string] $Path = (Get-Location).ProviderPath
    )

    $explicit = Get-ComposeFileArgument -Arguments $Arguments
    if ($explicit.Count -gt 0) {
        return , @($explicit | ForEach-Object { [System.IO.Path]::GetFullPath($_, $Path) })
    }

    if ($env:COMPOSE_FILE) {
        $separator = if ($env:COMPOSE_PATH_SEPARATOR) { $env:COMPOSE_PATH_SEPARATOR } else { [System.IO.Path]::PathSeparator }
        $files = $env:COMPOSE_FILE -split [regex]::Escape($separator) | Where-Object { $_ }
        return , @($files | ForEach-Object { [System.IO.Path]::GetFullPath($_, $Path) })
    }

    $dir = [System.IO.DirectoryInfo]::new($Path)
    while ($dir) {
        foreach ($name in $script:ComposeFileNames) {
            $candidate = Join-Path $dir.FullName $name
            if (Test-Path -LiteralPath $candidate -PathType Leaf) {
                $result = [System.Collections.Generic.List[string]]::new()
                $result.Add($candidate)
                foreach ($override in $script:ComposeOverrideNames) {
                    $overridePath = Join-Path $dir.FullName $override
                    if (Test-Path -LiteralPath $overridePath -PathType Leaf) {
                        $result.Add($overridePath)
                        break
                    }
                }
                return , $result.ToArray()
            }
        }
        $dir = $dir.Parent
    }

    , @()
}
