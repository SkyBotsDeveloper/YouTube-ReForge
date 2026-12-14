[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$workRoot = Join-Path $repoRoot '.work'
$testRoot = Join-Path $workRoot ('.environment-audit-binding-' + [Guid]::NewGuid().ToString('N'))
if (Test-Path -LiteralPath $testRoot) { throw 'Environment-audit test directory collision.' }
$null = [IO.Directory]::CreateDirectory($testRoot)

try {
    $repository = 'SkyBotsDeveloper/YouTube-ReForge'
    $helper = Join-Path $PSScriptRoot 'signing-environment-audit-helper.ps1'
    $mockAudit = Join-Path $testRoot 'mock-audit.ps1'
    $capturePath = Join-Path $testRoot 'captured-arguments.json'
    $mockSource = @'
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Repository,
    [switch] $ConfirmBranchOnlyInUi
)
$result = [ordered]@{
    Repository = $Repository
    ConfirmBranchOnlyInUi = [bool]$ConfirmBranchOnlyInUi
}
[IO.File]::WriteAllText('__CAPTURE_PATH__', ($result | ConvertTo-Json -Compress))
'@.Replace('__CAPTURE_PATH__', $capturePath)
    [IO.File]::WriteAllText($mockAudit, $mockSource, [Text.Encoding]::UTF8)

    . $helper
    Invoke-SigningEnvironmentAudit -Repository $repository -EnvironmentAuditPath $mockAudit
    $withoutConfirmation = Get-Content -LiteralPath $capturePath -Raw | ConvertFrom-Json
    if ($withoutConfirmation.Repository -cne $repository -or $withoutConfirmation.ConfirmBranchOnlyInUi) {
        throw 'Hashtable splatting did not bind the repository and default switch values correctly.'
    }

    Invoke-SigningEnvironmentAudit -Repository $repository -EnvironmentAuditPath $mockAudit -ConfirmBranchOnlyInUi
    $withConfirmation = Get-Content -LiteralPath $capturePath -Raw | ConvertFrom-Json
    if ($withConfirmation.Repository -cne $repository -or -not $withConfirmation.ConfirmBranchOnlyInUi) {
        throw 'Hashtable splatting did not bind the repository and confirmation switch correctly.'
    }

    $legacyArguments = @('-Repository', $repository)
    $legacyFailure = $null
    try { & $mockAudit @legacyArguments }
    catch { $legacyFailure = $_.Exception.Message }
    if (-not $legacyFailure -or $legacyFailure -notmatch [regex]::Escape($repository)) {
        throw 'The regression fixture did not reproduce the previous array-splat parameter-binding failure.'
    }

    foreach ($scriptName in @('configure-github-rvp-signing-secrets.ps1', 'configure-github-release-signing-secrets.ps1')) {
        $path = Join-Path $PSScriptRoot $scriptName
        $source = [IO.File]::ReadAllText($path)
        if (-not $source.Contains(". (Join-Path `$PSScriptRoot 'signing-environment-audit-helper.ps1')") -or
            -not $source.Contains('Invoke-SigningEnvironmentAudit -Repository $Repository -EnvironmentAuditPath $environmentAudit') -or
            $source.Contains('& $environmentAudit @auditArguments')) {
            throw "$scriptName does not use the tested hashtable-splat audit helper."
        }

        $auditIndex = $source.IndexOf('Invoke-SigningEnvironmentAudit -Repository $Repository', [StringComparison]::Ordinal)
        if ($scriptName -eq 'configure-github-rvp-signing-secrets.ps1') {
            $writeIndex = $source.IndexOf("Invoke-GhInput -Arguments @('secret', 'set'", [StringComparison]::Ordinal)
        }
        else {
            $writeIndex = $source.IndexOf("Send-GhSecret -Name 'REFORGE_ANDROID_KEYSTORE_BASE64'", [StringComparison]::Ordinal)
        }
        if ($auditIndex -lt 0 -or $writeIndex -lt 0 -or $auditIndex -ge $writeIndex) {
            throw "$scriptName does not run the Environment audit before secret provisioning."
        }
    }

    'Environment-audit binding regression tests passed: the old positional-array failure was reproduced, named hashtable binding passed with and without the switch, and both provisioners audit before any secret write.'
}
finally {
    $resolvedRoot = [IO.Path]::GetFullPath($testRoot)
    $workspacePrefix = $repoRoot.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if ($resolvedRoot.StartsWith($workspacePrefix, [StringComparison]::OrdinalIgnoreCase) -and
        (Split-Path -Leaf $resolvedRoot) -match '^\.environment-audit-binding-[0-9a-f]{32}$' -and
        (Test-Path -LiteralPath $resolvedRoot -PathType Container)) {
        Remove-Item -LiteralPath $resolvedRoot -Recurse -Force
    }
}

