[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $MetadataFile,
    [Parameter(Mandatory)] [string] $SignatureFile
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$secretRoot = Join-Path $repoRoot '.secrets'
$privateKey = Join-Path $secretRoot 'updater\metadata-signing-private-v2.pem'
$publicKey = Join-Path $secretRoot 'updater\metadata-signing-public-v2.pem'
$protectedPassphrase = Join-Path $secretRoot 'protected\metadata-passphrase-v2.dpapi'
$metadataPath = [IO.Path]::GetFullPath($MetadataFile)
$signaturePath = [IO.Path]::GetFullPath($SignatureFile)
$trustedPublicPemSha256 = '34541543857F9753C247F447973D965F2324F5174685C29F44CEE1E73C6ACED9'
$releaseCertificateSha256 = '812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780'
$packageName = 'app.youtube.reforge'

foreach ($path in @($metadataPath, $privateKey, $publicKey, $protectedPassphrase)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required update-signing input is missing: $path" }
}
if ($metadataPath.StartsWith($secretRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Release metadata must be outside .secrets.'
}
if ($signaturePath.StartsWith($secretRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Detached signatures must be outside .secrets.'
}
if (Test-Path -LiteralPath $signaturePath) { throw 'Refusing to overwrite an existing metadata signature.' }
$secretAcl = Get-Acl -LiteralPath $secretRoot
if (-not $secretAcl.AreAccessRulesProtected) { throw 'The .secrets ACL must be protected before signing.' }
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
foreach ($entry in $secretAcl.Access) {
    $entrySid = $entry.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
    if ($entrySid -notin @($currentSid, 'S-1-5-18') -or $entry.AccessControlType -ne 'Allow') {
        throw 'The .secrets ACL is broader than the current user and SYSTEM.'
    }
}
$actualPemHash = (Get-FileHash -LiteralPath $publicKey -Algorithm SHA256).Hash.ToUpperInvariant()
if ($actualPemHash -ne $trustedPublicPemSha256) { throw 'The public trust key does not match the existing v2 metadata signing identity.' }

$payload = [IO.File]::ReadAllBytes($metadataPath)
if ($payload.Length -gt 32768 -or $payload.Length -eq 0 -or $payload[$payload.Length - 1] -ne 10) {
    throw 'Metadata must be a non-empty canonical ASCII document ending in LF and no larger than 32 KiB.'
}
foreach ($byte in $payload) {
    if ($byte -eq 13 -or $byte -eq 0 -or ($byte -ne 10 -and ($byte -lt 0x20 -or $byte -gt 0x7e))) {
        throw 'Metadata must contain printable ASCII with LF-only line endings.'
    }
}
$text = [Text.Encoding]::ASCII.GetString($payload)
$expectedKeys = @('schema','channel','packageName','versionName','versionCode','minSdk','abis','signingCertificateSha256','apkUrl','apkSize','apkSha256','publishedAt')
$lines = @($text.Substring(0, $text.Length - 1).Split("`n"))
if ($lines.Count -ne $expectedKeys.Count) { throw 'Metadata fields are missing, duplicated, or extra.' }
$values = @{}
for ($index = 0; $index -lt $expectedKeys.Count; $index++) {
    $split = $lines[$index].IndexOf('=')
    if ($split -lt 1 -or $lines[$index].Substring(0, $split) -cne $expectedKeys[$index]) {
        throw 'Metadata fields are not in the required canonical order.'
    }
    $values[$expectedKeys[$index]] = $lines[$index].Substring($split + 1)
    if ([string]::IsNullOrEmpty($values[$expectedKeys[$index]])) { throw 'Metadata contains an empty field.' }
}
if ($values.schema -cne 'youtube-reforge-release-v1' -or $values.channel -cne 'stable' -or $values.packageName -cne $packageName) {
    throw 'Metadata schema, channel, or package identity is not the configured stable release.'
}
if ($values.signingCertificateSha256.ToUpperInvariant() -cne $releaseCertificateSha256) { throw 'Metadata does not pin the persistent v2 Android release certificate.' }
if ($values.versionName -notmatch '^[A-Za-z0-9._+-]{1,96}$' -or $values.versionCode -notmatch '^[1-9][0-9]{0,18}$') { throw 'Metadata version is malformed.' }
if ($values.minSdk -notmatch '^([1-9][0-9]{0,2}|1000)$') { throw 'Metadata minimum SDK must match the actual APK manifest.' }
if ($values.abis -notmatch '^(arm64-v8a|armeabi-v7a|x86|x86_64)(,(arm64-v8a|armeabi-v7a|x86|x86_64))*$') { throw 'Metadata ABI list is invalid.' }
$abis = @($values.abis.Split(','))
if (($abis | Sort-Object -Unique) -join ',' -cne $values.abis) { throw 'Metadata ABI list must be unique and sorted.' }
try { $apkUri = [Uri]::new($values.apkUrl, [UriKind]::Absolute) }
catch { throw 'Metadata APK URL is invalid.' }
if ($apkUri.Scheme -cne 'https' -or [string]::IsNullOrEmpty($apkUri.Host) -or $apkUri.UserInfo -or $apkUri.Fragment -or ($apkUri.Port -ne 443)) {
    throw 'Metadata APK URL must be HTTPS on the default TLS port with no user info or fragment.'
}
if ($values.apkSize -notmatch '^[1-9][0-9]{0,8}$' -or [long]$values.apkSize -gt 536870912) { throw 'Metadata APK length is outside the 1..512 MiB range.' }
if ($values.apkSha256 -notmatch '^[A-Fa-f0-9]{64}$') { throw 'Metadata APK digest is not SHA-256 hex.' }
if ($values.publishedAt -notmatch '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d{1,9})?Z$') { throw 'Metadata publication timestamp must be canonical UTC RFC 3339.' }
try { [void][DateTimeOffset]::Parse($values.publishedAt, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::RoundtripKind) }
catch { throw 'Metadata publication timestamp is invalid.' }

$cipher = [IO.File]::ReadAllBytes($protectedPassphrase)
$passphrase = $null
$temporarySignature = $signaturePath + '.tmp.' + [Guid]::NewGuid().ToString('N')
$process = $null
try {
    $passphrase = [Security.Cryptography.ProtectedData]::Unprotect(
        $cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    if ($passphrase.Length -ne 64 -or [Text.Encoding]::ASCII.GetString($passphrase) -notmatch '^[0-9A-F]{64}$') {
        throw 'The protected update signing passphrase has an unexpected v2 format.'
    }
    $openssl = Get-Command openssl -ErrorAction Stop
    $start = [Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $openssl.Source
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($arg in @('dgst','-sha256','-sign',$privateKey,'-passin','stdin','-out',$temporarySignature,$metadataPath)) {
        $start.ArgumentList.Add($arg)
    }
    $process = [Diagnostics.Process]::new()
    $process.StartInfo = $start
    if (-not $process.Start()) { throw 'Could not start OpenSSL for metadata signing.' }
    try {
        $process.StandardInput.BaseStream.Write($passphrase, 0, $passphrase.Length)
        $process.StandardInput.Close()
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $stdout = $stdoutTask.GetAwaiter().GetResult()
        $stderr = $stderrTask.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0) { throw "OpenSSL could not sign the release metadata (exit $($process.ExitCode)). $($stderr.Trim())" }
    }
    finally { $process.Dispose(); $process = $null }

    if (-not (Test-Path -LiteralPath $temporarySignature -PathType Leaf)) { throw 'OpenSSL returned success without producing a signature.' }
    $verify = [Diagnostics.ProcessStartInfo]::new()
    $verify.FileName = $openssl.Source
    $verify.UseShellExecute = $false
    $verify.RedirectStandardOutput = $true
    $verify.RedirectStandardError = $true
    foreach ($arg in @('dgst','-sha256','-verify',$publicKey,'-signature',$temporarySignature,$metadataPath)) { $verify.ArgumentList.Add($arg) }
    $verifier = [Diagnostics.Process]::new()
    $verifier.StartInfo = $verify
    if (-not $verifier.Start()) { throw 'Could not start OpenSSL signature verification.' }
    try {
        $verifyOut = $verifier.StandardOutput.ReadToEndAsync()
        $verifyErr = $verifier.StandardError.ReadToEndAsync()
        $verifier.WaitForExit()
        $verifyText = $verifyOut.GetAwaiter().GetResult() + $verifyErr.GetAwaiter().GetResult()
        if ($verifier.ExitCode -ne 0 -or $verifyText -notmatch 'Verified OK') { throw 'The generated signature did not verify against the pinned v2 public key.' }
    }
    finally { $verifier.Dispose() }

    $rawSignature = [IO.File]::ReadAllBytes($temporarySignature)
    $encodedSignature = [Text.Encoding]::ASCII.GetBytes([Convert]::ToBase64String($rawSignature))
    $target = [IO.File]::Open($signaturePath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $target.Write($encodedSignature, 0, $encodedSignature.Length); $target.Flush($true) }
    finally { $target.Dispose(); [Array]::Clear($rawSignature, 0, $rawSignature.Length); [Array]::Clear($encodedSignature, 0, $encodedSignature.Length) }
    'Release metadata signature created and verified with the existing v2 P-256 identity.'
    'Metadata bytes: ' + $payload.Length
    'Signature bytes: ' + (Get-Item -LiteralPath $signaturePath).Length
}
finally {
    if ($process) { $process.Dispose() }
    if ($cipher) { [Array]::Clear($cipher, 0, $cipher.Length) }
    if ($passphrase) { [Array]::Clear($passphrase, 0, $passphrase.Length) }
    if (Test-Path -LiteralPath $temporarySignature -PathType Leaf) { Remove-Item -LiteralPath $temporarySignature -Force }
}

