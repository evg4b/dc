function Test-Gum {
    [bool](Get-Command gum -CommandType Application -ErrorAction SilentlyContinue)
}

function Assert-Gum {
    if (-not (Test-Gum)) {
        throw "gum is required for interactive mode. Install it with: winget install charmbracelet.gum  (or scoop install charm-gum)"
    }
}

function Invoke-GumRaw {
    param([string[]] $Arguments)

    $output = & gum @Arguments
    if ($LASTEXITCODE -ne 0) { throw [System.OperationCanceledException]::new('Cancelled by user.') }
    @($output | Where-Object { $_ -ne $null -and $_ -ne '' })
}

function Select-DcItem {
    <#
    .SYNOPSIS
    Lets the user pick one or many items with gum (choose for short lists,
    filter for long ones). Throws OperationCanceledException on Esc / Ctrl+C.
    #>
    param(
        [Parameter(Mandatory)][string[]] $Items,
        [string] $Header = 'Select',
        [switch] $Multiple,
        [string[]] $Selected = @(),
        [int] $FilterThreshold = 12
    )

    if ($Items.Count -eq 0) { return , @() }
    Assert-Gum

    $useFilter = $Items.Count -gt $FilterThreshold
    $gumArgs = [System.Collections.Generic.List[string]]::new()

    if ($useFilter) {
        $gumArgs.AddRange([string[]]@('filter', '--header', $Header, '--placeholder', 'type to filter...'))
        if ($Multiple) { $gumArgs.Add('--no-limit') } else { $gumArgs.Add('--limit=1') }
        if ($Selected.Count -gt 0) { $gumArgs.Add("--selected=$($Selected -join ',')") }
        $gumArgs.AddRange([string[]]$Items)
    }
    else {
        $gumArgs.AddRange([string[]]@('choose', '--header', $Header))
        if ($Multiple) { $gumArgs.Add('--no-limit') }
        if ($Selected.Count -gt 0) { $gumArgs.Add("--selected=$($Selected -join ',')") }
        $gumArgs.Add('--')
        $gumArgs.AddRange([string[]]$Items)
    }

    , (Invoke-GumRaw -Arguments $gumArgs.ToArray())
}

function Read-DcInput {
    param(
        [string] $Header = '',
        [string] $Placeholder = '',
        [string] $Value = ''
    )

    Assert-Gum
    $gumArgs = @('input', '--placeholder', $Placeholder)
    if ($Header) { $gumArgs += @('--header', $Header) }
    if ($Value) { $gumArgs += @('--value', $Value) }
    $result = Invoke-GumRaw -Arguments $gumArgs
    if ($result.Count -gt 0) { $result[0] } else { '' }
}

function Confirm-Dc {
    param([Parameter(Mandatory)][string] $Prompt)

    Assert-Gum
    & gum confirm $Prompt
    $LASTEXITCODE -eq 0
}
