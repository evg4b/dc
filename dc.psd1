@{
    RootModule        = 'dc.psm1'
    ModuleVersion     = '0.1.0'
    GUID              = '6b0f3a8e-4c1d-4f2a-9d7e-2b5c8a1e9f40'
    Author            = 'Evgeny Abramovich'
    Copyright         = '(c) Evgeny Abramovich. MIT License.'
    Description       = 'Smart interactive wrapper around docker compose: dc (default engine) and dcw (Windows containers engine).'
    PowerShellVersion = '7.2'

    RequiredModules   = @(
        @{ ModuleName = 'powershell-yaml'; ModuleVersion = '0.4.7' }
    )

    FunctionsToExport = @('dc', 'dcw')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()

    PrivateData       = @{
        PSData = @{
            Tags         = @('docker', 'compose', 'docker-compose', 'gum', 'interactive', 'windows-containers')
            LicenseUri   = 'https://github.com/evg4b/dc/blob/main/LICENSE'
            ProjectUri   = 'https://github.com/evg4b/dc'
            ExternalModuleDependencies = @()
        }
    }
}
