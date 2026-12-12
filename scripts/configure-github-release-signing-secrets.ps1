[CmdletBinding()]
param([string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge')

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
    foreach ($arg in @('secret','set',$Name,'--repo',$Repository)) { $start.ArgumentList.Add($arg) }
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
$repositoryInfo = (& $gh.Source api repos/$Repository --jq '{full_name,private,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $repositoryInfo.full_name -ne $Repository -or
    -not $repositoryInfo.private -or -not $repositoryInfo.permissions.admin) {
    throw 'The active account lacks verified admin access to the private target repository; no secrets were changed.'
}
$existing = (& $gh.Source secret list --repo $Repository 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository secret names; refusing to provision.' }
$names = @('REFORGE_ANDROID_KEYSTORE_BASE64','REFORGE_ANDROID_KEYSTORE_PASSWORD')
foreach ($name in $names) {
    if ($existing -match "(?m)^\s*$([regex]::Escape($name))\s") {
        throw "Repository secret $name already exists. Review it explicitly; this script never overwrites secrets."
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
    'Configured the existing v2 Android keystore and passphrase as protected GitHub repository secrets.'
    'Secret contents were not printed. These CI secrets are not an offline backup.'
}
finally {
    foreach ($bytes in @($encryptedPassphrase,$passphrase,$keystoreBytes,$keystoreBase64)) {
        if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
}
