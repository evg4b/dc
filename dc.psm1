Set-StrictMode -Version Latest

$private = Get-ChildItem -Path (Join-Path $PSScriptRoot 'Private') -Filter '*.ps1' -ErrorAction SilentlyContinue
$public = Get-ChildItem -Path (Join-Path $PSScriptRoot 'Public') -Filter '*.ps1' -ErrorAction SilentlyContinue

foreach ($file in @($private) + @($public)) {
    if ($file) { . $file.FullName }
}

Register-DcCompleter

Export-ModuleMember -Function 'dc', 'dcw'
