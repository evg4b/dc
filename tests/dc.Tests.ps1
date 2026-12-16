#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\dc.psd1') -Force
}

Describe 'Compose file discovery' {
    BeforeAll {
        $root = Join-Path $TestDrive 'proj'
        New-Item -ItemType Directory -Path (Join-Path $root 'nested\deep') -Force | Out-Null
        Set-Content (Join-Path $root 'compose.yaml') @'
name: demo
include:
  - extra.yaml
services:
  web:
    image: nginx
  db:
    image: postgres
    profiles: [data]
  api:
    build: ./api
'@
        Set-Content (Join-Path $root 'compose.override.yaml') @'
services:
  web:
    container_name: webby
'@
        Set-Content (Join-Path $root 'extra.yaml') @'
services:
  cache:
    image: redis
'@
    }

    BeforeEach { $env:COMPOSE_FILE = $null }

    It 'finds the compose file and its override from a nested directory' {
        InModuleScope dc -Parameters @{ Path = (Join-Path $root 'nested\deep') } {
            param($Path)
            $files = Find-ComposeFile -Path $Path
            $files | Split-Path -Leaf | Should -Be @('compose.yaml', 'compose.override.yaml')
        }
    }

    It 'prefers files passed with -f' {
        InModuleScope dc -Parameters @{ Path = $root } {
            param($Path)
            $files = Find-ComposeFile -Path $Path -Arguments @('-f', 'extra.yaml', 'up')
            $files | Split-Path -Leaf | Should -Be 'extra.yaml'
        }
    }

    It 'parses services in file order, merges overrides and follows include' {
        InModuleScope dc -Parameters @{ Path = $root } {
            param($Path)
            $project = Get-ComposeProject -Files (Find-ComposeFile -Path $Path)
            $project.Name | Should -Be 'demo'
            $project.Services.Name | Should -Be @('web', 'db', 'api', 'cache')
            ($project.Services | Where-Object Name -EQ 'web').ContainerName | Should -Be 'webby'
            $project.Profiles | Should -Be @('data')
        }
    }
}

Describe 'Argument handling' {
    It 'splits global flags, command and rest' {
        InModuleScope dc {
            $s = Split-DcArgument -Arguments @('-f', 'a.yml', '--profile', 'p', 'exec', 'web', 'sh')
            $s.Global | Should -Be @('-f', 'a.yml', '--profile', 'p')
            $s.Command | Should -Be 'exec'
            $s.Rest | Should -Be @('web', 'sh')
        }
    }

    It 'tokenizes a typed command line with quotes' {
        InModuleScope dc {
            $r = Split-DcCommandLine -Line 'ls -la "/my dir" ''x y'''
            $r | Should -Be @('ls', '-la', '/my dir', 'x y')
        }
    }

    It 'detects when interaction is needed' -TestCases @(
        @{ Arguments = @(); Expected = $true }
        @{ Arguments = @('up', '-d'); Expected = $false }
        @{ Arguments = @('up', '--pick'); Expected = $true }
        @{ Arguments = @('exec'); Expected = $true }
        @{ Arguments = @('exec', 'web', 'sh'); Expected = $false }
        @{ Arguments = @('--version'); Expected = $false }
        @{ Arguments = @('-f', 'x.yml'); Expected = $true }
    ) {
        InModuleScope dc -Parameters @{ A = $Arguments; E = $Expected } {
            param($A, $E)
            Test-DcNeedsInteraction -Arguments $A | Should -Be $E
        }
    }
}

Describe 'Interactive resolution' {
    BeforeAll {
        $root = Join-Path $TestDrive 'interactive'
        New-Item -ItemType Directory -Path $root -Force | Out-Null
        Set-Content (Join-Path $root 'compose.yaml') @'
services:
  web:
    image: nginx
  db:
    image: postgres
'@
    }

    BeforeEach { Push-Location $root }
    AfterEach { Pop-Location }

    It 'builds a full command from picked command, flags and services' {
        InModuleScope dc {
            Mock Select-DcItem {
                switch -Wildcard ($Header) {
                    '*flags*' { , @('-d', '--build') }
                    '*- services*' { , @('db') }
                    default { , @($Items | Where-Object { $_ -like 'up *' }) }
                }
            }
            $r = Resolve-DcInteractiveArgument
            $r | Should -Be @('up', '-d', '--build', 'db')
        }
    }

    It 'asks for service and command for exec' {
        InModuleScope dc {
            Mock Get-DcRunningService { , @('web') }
            Mock Select-DcItem { , @($Items[0]) }
            Mock Read-DcInput { 'bash -l' }
            $r = Resolve-DcInteractiveArgument -Arguments @('exec')
            $r | Should -Be @('exec', 'web', 'bash', '-l')
        }
    }

    It 'defaults to powershell for the Windows engine' {
        InModuleScope dc {
            Mock Get-DcRunningService { , @('db') }
            Mock Select-DcItem { , @($Items[0]) }
            Mock Read-DcInput { $Value }
            $r = Resolve-DcInteractiveArgument -Arguments @('exec') -Engine Windows
            $r | Should -Be @('exec', 'db', 'powershell')
        }
    }

    It 'fails clearly when nothing is running' {
        InModuleScope dc {
            Mock Get-DcRunningService { , @() }
            { Resolve-DcInteractiveArgument -Arguments @('exec') } | Should -Throw '*No running services*'
        }
    }
}

Describe 'Engine selection' {
    AfterEach { $env:DCW_CONTEXT = $null }

    It 'uses no extra arguments for the default engine' {
        InModuleScope dc { Get-DcEngineArgument -Engine Default | Should -BeNullOrEmpty }
    }

    It 'honours DCW_CONTEXT for the Windows engine' {
        $env:DCW_CONTEXT = 'my-win'
        InModuleScope dc {
            $r = Get-DcEngineArgument -Engine Windows
            $r | Should -Be @('--context', 'my-win')
        }
    }
}
