[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge',
    [switch] $PermitLegacyRepositorySecrets
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
if ($Repository -ne 'SkyBotsDeveloper/YouTube-ReForge') {
    throw 'This provisioning script is locked to SkyBotsDeveloper/YouTube-ReForge.'
}

function Send-GhSecret {
    param([Parameter(Mandatory)] [string] $Name, [Parameter(Mandatory)] [byte[]] $Value)
    $gh = Get-Command gh -ErrorAction Stop
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $gh.Source
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($arg in @('secret','set',$Name,'--repo',$Repository,'--env','reforge-release-signing')) { $start.ArgumentList.Add($arg) }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    if (-not $process.Start()) { throw 'Could not start GitHub CLI.' }
    try {
        $process.StandardInput.BaseStream.Write($Value, 0, $Value.Length)
        $process.StandardInput.Close()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $outText = $stdout.GetAwaiter().GetResult()
        $errText = $stderr.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0 -or $outText -match '(?i)error|failed') {
            throw "GitHub CLI could not store secret $Name (exit $($process.ExitCode)). $($errText.Trim())"
        }
    }
    finally { $process.Dispose() }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$secretRoot = (Resolve-Path (Join-Path $repoRoot '.secrets')).Path
$keystorePath = Join-Path $secretRoot 'android\youtube-reforge-release-v2.p12'
$certificatePath = Join-Path $secretRoot 'android\youtube-reforge-release-v2-cert.pem'
$passphrasePath = Join-Path $secretRoot 'protected\android-keystore-passphrase-v2.dpapi'
foreach ($path in @($keystorePath, $certificatePath, $passphrasePath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required v2 release-signing file is missing: $path" }
}

$acl = Get-Acl -LiteralPath $secretRoot
if (-not $acl.AreAccessRulesProtected) { throw '.secrets must have protected ACLs before provisioning.' }
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
foreach ($entry in $acl.Access) {
    $sid = $entry.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
    if ($sid -notin @($currentSid,'S-1-5-18') -or $entry.AccessControlType -ne 'Allow') {
        throw '.secrets ACL is broader than the current user and SYSTEM.'
    }
}

$openssl = Get-Command openssl -ErrorAction Stop
$fingerprintText = & $openssl.Source x509 -in $certificatePath -noout -fingerprint -sha256 2>$null | Out-String
if ($LASTEXITCODE -ne 0 -or $fingerprintText -notmatch '(?i)Fingerprint=([0-9A-F:]+)') {
    throw 'Could not read the public v2 Android release certificate.'
}
$certificateFingerprint = ($Matches[1] -replace ':','').ToUpperInvariant()
if ($certificateFingerprint -ne '812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780') {
    throw 'The public certificate does not match the existing persistent v2 Android identity.'
}

$gh = Get-Command gh -ErrorAction Stop
$activeLogin = (& $gh.Source api user --jq .login 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $activeLogin -ne 'SkyBotsDeveloper') {
    throw 'The active GitHub CLI identity is not SkyBotsDeveloper; no secrets were changed.'
}
$repositoryInfo = (& $gh.Source api repos/$Repository --jq '{full_name,visibility,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $repositoryInfo.full_name -ne $Repository -or
    $repositoryInfo.visibility -ne 'public' -or -not $repositoryInfo.permissions.admin) {
    throw 'The active account lacks verified admin access to the public source repository; no secrets were changed.'
}

$environmentName = 'reforge-release-signing'
$userIdText = (& $gh.Source api user --jq .id 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $userIdText -notmatch '^[1-9][0-9]{0,14}$') { throw 'Could not verify the GitHub environment reviewer identity.' }
$environmentText = & $gh.Source api "repos/$Repository/environments/$environmentName" 2>$null
if ($LASTEXITCODE -ne 0) { throw "The protected environment $environmentName is missing; configure it before sending signing material." }
$environment = $environmentText | ConvertFrom-Json
$reviewerIds = @($environment.protection_rules | Where-Object { $_.type -eq 'required_reviewers' } |
    ForEach-Object { $_.reviewers } | ForEach-Object { $_.reviewer.id })
$branchPoliciesText = & $gh.Source api "repos/$Repository/environments/$environmentName/deployment-branch-policies" 2>$null
if ($LASTEXITCODE -ne 0) { throw "Could not verify the $environmentName branch restriction; no secrets were changed." }
$branchPolicies = @(($branchPoliciesText | ConvertFrom-Json).branch_policies)
if (($reviewerIds -notcontains [long]$userIdText) -or
    $environment.deployment_branch_policy.custom_branch_policies -ne $true -or
    -not ($branchPolicies | Where-Object { $_.name -ceq 'main' })) {
    throw "The $environmentName environment must require the owner as reviewer and allow only main before signing material is sent."
}

$names = @('REFORGE_ANDROID_KEYSTORE_BASE64','REFORGE_ANDROID_KEYSTORE_PASSWORD')
$existingRepoSecrets = (& $gh.Source secret list --repo $Repository 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository-scoped secret names; refusing to provision.' }
$existingEnvironmentSecrets = (& $gh.Source secret list --repo $Repository --env $environmentName 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect environment-scoped secret names; refusing to provision.' }
foreach ($name in $names) {
    if ($existingEnvironmentSecrets -match "(?m)^\s*$([regex]::Escape($name))\s") {
        throw "Environment secret $name already exists. It was not overwritten."
    }
    if ($existingRepoSecrets -match "(?m)^\s*$([regex]::Escape($name))\s" -and -not $PermitLegacyRepositorySecrets) {
        throw "Repository-scoped secret $name already exists. Confirm it is the same persistent v2 identity, then rerun with -PermitLegacyRepositorySecrets; no values were read or changed."
    }
}

$encryptedPassphrase = [IO.File]::ReadAllBytes($passphrasePath)
$passphrase = $null
$keystoreBytes = $null
$keystoreBase64 = $null
try {
    $passphrase = [Security.Cryptography.ProtectedData]::Unprotect(
        $encryptedPassphrase, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    $plain = [Text.Encoding]::ASCII.GetString($passphrase)
    if ($passphrase.Length -ne 64 -or $plain -notmatch '^[0-9A-F]{64}$') {
        throw 'The protected release-keystore passphrase has an unexpected v2 format.'
    }
    $keystoreBytes = [IO.File]::ReadAllBytes($keystorePath)
    $keystoreBase64 = [Text.Encoding]::ASCII.GetBytes([Convert]::ToBase64String($keystoreBytes))
    Send-GhSecret -Name 'REFORGE_ANDROID_KEYSTORE_BASE64' -Value $keystoreBase64
    Send-GhSecret -Name 'REFORGE_ANDROID_KEYSTORE_PASSWORD' -Value $passphrase
    $verifiedEnvironmentSecrets = (& $gh.Source secret list --repo $Repository --env $environmentName 2>$null | Out-String)
    if ($LASTEXITCODE -ne 0 -or @($names | Where-Object { $verifiedEnvironmentSecrets -notmatch "(?m)^\s*$([regex]::Escape($_))\s" }).Count -ne 0) {
        throw 'Environment-scoped release secrets could not be read back by name; repository-scoped copies were left untouched.'
    }
    'Configured the existing v2 Android keystore and passphrase in the reviewer-gated release-signing environment.'
    'Secret contents were not printed. These CI secrets are not an offline backup.'
    if ($PermitLegacyRepositorySecrets -and $existingRepoSecrets) {
        'Prior repository-scoped secret copies were left unchanged. After verifying the environment-scoped signed-build workflow, remove only the named legacy repository-scoped copies.'
    }
}
finally {
    foreach ($bytes in @($encryptedPassphrase,$passphrase,$keystoreBytes,$keystoreBase64)) {
        if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
}
