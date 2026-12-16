$script:ComposeCache = @{}

function Read-ComposeYaml {
    param([Parameter(Mandatory)][string] $File)

    $item = Get-Item -LiteralPath $File -ErrorAction Stop
    $key = $item.FullName
    $cached = $script:ComposeCache[$key]
    if ($cached -and $cached.Stamp -eq $item.LastWriteTimeUtc) {
        return $cached.Data
    }

    $raw = [System.IO.File]::ReadAllText($item.FullName)
    $data = if ([string]::IsNullOrWhiteSpace($raw)) { @{} } else { ConvertFrom-Yaml -Yaml $raw -Ordered }
    if ($null -eq $data) { $data = @{} }

    $script:ComposeCache[$key] = @{ Stamp = $item.LastWriteTimeUtc; Data = $data }
    $data
}

function Get-ComposeIncludePath {
    param($Include, [string] $BaseDir)

    foreach ($entry in @($Include)) {
        if ($entry -is [string]) {
            [System.IO.Path]::GetFullPath($entry, $BaseDir)
        }
        elseif ($entry -is [System.Collections.IDictionary] -and $entry['path']) {
            foreach ($p in @($entry['path'])) {
                [System.IO.Path]::GetFullPath([string]$p, $BaseDir)
            }
        }
    }
}

function Get-ComposeProject {
    <#
    .SYNOPSIS
    Parses compose files and returns a merged view of services and profiles.

    .OUTPUTS
    [pscustomobject] with Files, Directory, Name, Services, Profiles.
    Each service has Name, Image, Build, ContainerName, Profiles, Platform.
    #>
    param(
        [string[]] $Files = (Find-ComposeFile)
    )

    if (-not $Files -or $Files.Count -eq 0) { return $null }

    $services = [ordered]@{}
    $projectName = $null
    $visited = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
    $queue = [System.Collections.Generic.Queue[string]]::new()
    foreach ($f in $Files) { $queue.Enqueue($f) }

    while ($queue.Count -gt 0) {
        $file = $queue.Dequeue()
        if (-not $visited.Add($file)) { continue }
        if (-not (Test-Path -LiteralPath $file -PathType Leaf)) {
            Write-Warning "Compose file not found: $file"
            continue
        }

        $doc = Read-ComposeYaml -File $file
        if (-not $projectName -and $doc['name']) { $projectName = [string]$doc['name'] }

        if ($doc['include']) {
            foreach ($inc in Get-ComposeIncludePath -Include $doc['include'] -BaseDir (Split-Path $file -Parent)) {
                $queue.Enqueue($inc)
            }
        }

        $svcMap = $doc['services']
        if (-not ($svcMap -is [System.Collections.IDictionary])) { continue }

        foreach ($name in $svcMap.Keys) {
            $def = $svcMap[$name]
            if (-not ($def -is [System.Collections.IDictionary])) { $def = @{} }

            if (-not $services.Contains($name)) {
                $services[$name] = [pscustomobject]@{
                    Name          = [string]$name
                    Image         = $null
                    Build         = $null
                    ContainerName = $null
                    Profiles      = @()
                    Platform      = $null
                }
            }
            $svc = $services[$name]
            if ($def['image']) { $svc.Image = [string]$def['image'] }
            if ($def['build']) { $svc.Build = $def['build'] }
            if ($def['container_name']) { $svc.ContainerName = [string]$def['container_name'] }
            if ($def['platform']) { $svc.Platform = [string]$def['platform'] }
            if ($def['profiles']) { $svc.Profiles = @($def['profiles'] | ForEach-Object { [string]$_ }) }
        }
    }

    $directory = Split-Path $Files[0] -Parent
    if (-not $projectName) {
        $projectName = if ($env:COMPOSE_PROJECT_NAME) { $env:COMPOSE_PROJECT_NAME } else { (Split-Path $directory -Leaf).ToLowerInvariant() }
    }

    [pscustomobject]@{
        Name      = $projectName
        Directory = $directory
        Files     = $Files
        Services  = @($services.Values)
        Profiles  = @($services.Values | ForEach-Object { $_.Profiles } | Sort-Object -Unique)
    }
}
