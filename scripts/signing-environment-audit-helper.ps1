function Invoke-SigningEnvironmentAudit {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string] $Repository,
        [Parameter(Mandatory)] [string] $EnvironmentAuditPath,
        [switch] $ConfirmBranchOnlyInUi
    )

    if (-not (Test-Path -LiteralPath $EnvironmentAuditPath -PathType Leaf)) {
        throw 'The read-only signing Environment audit script is missing.'
    }

    $auditArguments = @{ Repository = $Repository }
    if ($ConfirmBranchOnlyInUi) {
        $auditArguments['ConfirmBranchOnlyInUi'] = $true
    }

    & $EnvironmentAuditPath @auditArguments | Out-Null
}

