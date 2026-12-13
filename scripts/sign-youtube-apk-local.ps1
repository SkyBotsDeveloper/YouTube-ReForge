param(
    [Parameter(Mandatory = $true)][string]$StageApk,
    [Parameter(Mandatory = $true)][ValidateRange(1,99999999)][int]$ReleaseSequence,
    [Parameter(Mandatory = $true)][string]$OutputApk
)

$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).Path
$OutputRoot = (Resolve-Path -LiteralPath (Join-Path $Root 'output')).Path
$WorkRoot = (Resolve-Path -LiteralPath (Join-Path $Root '.work')).Path
$StagePath = (Resolve-Path -LiteralPath $StageApk).Path
$StageProvenancePath = "$StagePath.provenance.json"
$StageLogPath = "$StagePath.patch.log"
$OutputPath = [IO.Path]::GetFullPath((Join-Path $Root $OutputApk))

function Assert-Within([string]$Path, [string]$Parent, [string]$Label) {
    $fullPath = [IO.Path]::GetFullPath($Path)
    $fullParent = [IO.Path]::GetFullPath($Parent).TrimEnd('\') + '\'
    if (-not $fullPath.StartsWith($fullParent, [StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing $Label outside the project workspace."
    }
    return $fullPath
}

function Get-Sha256([string]$Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()
}

function ConvertTo-Hex([byte[]]$Bytes) {
    return -join ($Bytes | ForEach-Object { $_.ToString('x2') })
}

function Invoke-Aapt([string[]]$Arguments) {
    $result = & $script:Aapt @Arguments 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "Android manifest inspection failed: $($result.Trim())" }
    return $result
}

function Get-ApkInfo([string]$Badging) {
    $packageMatch = [regex]::Match($Badging, "(?m)^package: name='([^']+)' versionCode='([^']*)' versionName='([^']*)'")
    $sdkMatch = [regex]::Match($Badging, "(?m)^sdkVersion:'(\d+)'")
    if (-not $packageMatch.Success -or -not $sdkMatch.Success) { throw 'Cannot parse the APK package, version, and minimum SDK.' }
    return [pscustomobject]@{
        Package = $packageMatch.Groups[1].Value
        VersionCode = [long]$packageMatch.Groups[2].Value
        VersionName = $packageMatch.Groups[3].Value
        MinSdk = [int]$sdkMatch.Groups[1].Value
    }
}

function Get-NativeLibraryHashes([string]$Path) {
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    $sha = [Security.Cryptography.SHA256]::Create()
    $map = @{}
    try {
        foreach ($entry in $zip.Entries) {
            if ($entry.FullName -match '^lib/[^/]+/.+\.so$') {
                $stream = $entry.Open()
                try { $map[$entry.FullName] = ConvertTo-Hex ($sha.ComputeHash($stream)) }
                finally { $stream.Dispose() }
            }
        }
    }
    finally { $sha.Dispose(); $zip.Dispose() }
    return $map
}

function Get-ApkZipFailure([string]$Path) {
    $zip = [IO.Compression.ZipFile]::OpenRead($Path)
    try {
        foreach ($entry in $zip.Entries) {
            $stream = $entry.Open()
            try {
                $buffer = New-Object byte[] 65536
                while ($stream.Read($buffer, 0, $buffer.Length) -gt 0) { }
            }
            catch { return $entry.FullName }
            finally { $stream.Dispose() }
        }
    }
    finally { $zip.Dispose() }
    return $null
}

$StagePath = Assert-Within $StagePath $OutputRoot 'stage APK'
$OutputPath = Assert-Within $OutputPath $OutputRoot 'signed APK'
if (-not (Test-Path -LiteralPath $StageProvenancePath -PathType Leaf) -or
    -not (Test-Path -LiteralPath $StageLogPath -PathType Leaf)) {
    throw 'Stage provenance and patch log are required beside the patch-stage APK.'
}
if ((Test-Path -LiteralPath $OutputPath) -or
    (Test-Path -LiteralPath "$OutputPath.provenance.json") -or
    (Test-Path -LiteralPath "$OutputPath.patch.log")) {
    throw 'Refusing to overwrite an existing signed release or its records.'
}

$Record = Get-Content -LiteralPath $StageProvenancePath -Raw -Encoding UTF8 | ConvertFrom-Json
if ($Record.schema -ne 'youtube-reforge-apk-provenance/v1') { throw 'Unknown patch-stage provenance schema.' }
$ExpectedStageHash = Get-Sha256 $StagePath
if ($Record.stage.sha256 -ne $ExpectedStageHash) { throw 'Patch-stage checksum differs from its provenance.' }
if ($Record.source.packageName -ne 'com.google.android.youtube' -or $Record.source.versionName -ne '20.40.45') {
    throw 'Patch-stage provenance does not identify the verified supported YouTube source.'
}
if ($Record.patchBundle.repository -ne 'https://gitlab.com/revanced/revanced-patches' -or
    $Record.patchBundle.commit -ne '015fe10a23ea5b919a3fda6e7da2c176517ae75d' -or
    $Record.patchBundle.version -ne '6.1.0') {
    throw 'Patch-stage provenance does not identify the pinned official ReVanced Patches source.'
}
if ($Record.verification.sourceApkSignatureVerified -ne $true -or
    $Record.verification.googleCertificateMatch -ne $true -or
    $Record.verification.cliSignatureAndAttestationVerified -ne $true -or
    $Record.verification.verificationBypassUsed -ne $false -or
    $Record.verification.nativeLibrariesPreserved -ne $true -or
    $Record.verification.updaterClassesAndManifestVerified -ne $true) {
    throw 'Required source, official CLI, no-bypass, architecture, or updater integration checks are missing.'
}
if ($Record.features.upstreamDefaultEnabledPatches -ne $true -or
    $Record.features.customBranding -ne $true -or
    $Record.features.stablePackageIdentity -ne $true -or
    $Record.features.officialGmsCoreSupport -ne $true -or
    $Record.features.disableSentryTelemetry -ne $true -or
    $Record.features.predictiveBackGesture -ne $true -or
    $Record.features.monotonicVersionCode -ne $true -or
    $Record.features.inAppUpdaterPatchEmbedded -ne $true -or
    $Record.features.inAppUpdaterDeviceTested -ne $false) {
    throw 'Stage provenance does not reflect the required compatible feature set and untested runtime status.'
}
if ($Record.features.inAppUpdaterClientIdConfigured -isnot [bool]) {
    throw 'Stage provenance does not state whether the GitHub App client ID is configured.'
}
$Sequence = [int]$Record.patchResults.releaseSequence
if ($Sequence -ne $ReleaseSequence -or $Record.patchResults.versionCodeStrategy -ne '2000000000 + GitHub Actions run_number') {
    throw 'Stage release sequence does not match the existing monotonic versionCode policy.'
}
$ExpectedVersionCode = 2000000000L + $ReleaseSequence
if ($Record.stage.versionCode -ne $ExpectedVersionCode -or $ExpectedVersionCode -gt 2147483647) {
    throw 'Stage versionCode is not monotonic or exceeds Android signed integer bounds.'
}
$PatchLogBytes = [IO.File]::ReadAllBytes($StageLogPath)
$PatchHashProvider = [Security.Cryptography.SHA256]::Create()
try { $PatchLogHash = ConvertTo-Hex ($PatchHashProvider.ComputeHash($PatchLogBytes)) }
finally { $PatchHashProvider.Dispose() }
if ($Record.patchResults.patchLogSha256 -ne $PatchLogHash) { throw 'Patch log checksum differs from stage provenance.' }
$LogText = [Text.Encoding]::UTF8.GetString($PatchLogBytes)
$SuccessfulPatches = @([regex]::Matches($LogText, 'INFO:\s+"([^"]+)" succeeded') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
if ($SuccessfulPatches.Count -ne $Record.patchResults.appliedCount) { throw 'Patch log success count differs from stage provenance.' }
foreach ($patchName in $Record.patchResults.explicitlyEnabled) {
    if ($SuccessfulPatches -notcontains $patchName) { throw "Patch log is missing required enabled patch: $patchName" }
}
foreach ($patchName in $Record.patchResults.explicitlyDisabled) {
    if ($SuccessfulPatches -contains $patchName) { throw "A safety-excluded patch was applied: $patchName" }
}

$AndroidTools = Join-Path $Root '.work\android-build-tools-36.0.0'
$script:Aapt = Join-Path $AndroidTools 'aapt.exe'
$ApksignerJar = Join-Path $AndroidTools 'lib\apksigner.jar'
$Java = (Get-Command java.exe -ErrorAction Stop).Source
$KeyStore = Join-Path $Root '.secrets\android\youtube-reforge-release-v2.p12'
$ProtectedPassword = Join-Path $Root '.secrets\protected\android-keystore-passphrase-v2.dpapi'
foreach ($file in @($script:Aapt, $ApksignerJar, $KeyStore, $ProtectedPassword)) {
    if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { throw "Required local signing input is unavailable: $([IO.Path]::GetFileName($file))" }
}

$StageBadging = Invoke-Aapt @('dump','badging',$StagePath)
$StageInfo = Get-ApkInfo $StageBadging
if ($StageInfo.Package -ne 'app.youtube.reforge' -or $StageInfo.VersionName -ne '20.40.45' -or
    $StageInfo.MinSdk -lt 28 -or $StageInfo.VersionCode -ne $ExpectedVersionCode -or
    $StageBadging -notmatch "application-label:'YouTube ReForge'") {
    throw 'Patch-stage manifest identity, label, SDK, or versionCode is invalid.'
}
$StagePermissions = Invoke-Aapt @('dump','permissions',$StagePath)
$StageManifest = Invoke-Aapt @('dump','xmltree',$StagePath,'AndroidManifest.xml')
if ($StagePermissions -notmatch 'android\.permission\.REQUEST_INSTALL_PACKAGES' -or
    $StageManifest -notmatch 'app\.youtube\.reforge\.updater\.UpdateInstallReceiver') {
    throw 'Patch-stage updater permission or private receiver is absent from the APK manifest.'
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$TempName = 'sign-local-' + [guid]::NewGuid().ToString('N')
$WorkPath = Join-Path $WorkRoot $TempName
New-Item -ItemType Directory -Path $WorkPath | Out-Null
$WorkPath = Assert-Within $WorkPath $WorkRoot 'temporary signing workspace'
$ExistingPassword = [Environment]::GetEnvironmentVariable('REFORGE_ANDROID_KEYSTORE_PASSWORD','Process')
if (-not [string]::IsNullOrEmpty($ExistingPassword)) {
    throw 'Refusing to replace an existing process-level release-key password variable.'
}
$EncryptedBytes = $null
$PasswordBytes = $null
$PasswordText = $null
$PasswordEnvironmentSet = $false
$TemporaryOutputs = @()
try {
    $EncryptedBytes = [IO.File]::ReadAllBytes($ProtectedPassword)
    $PasswordBytes = [Security.Cryptography.ProtectedData]::Unprotect(
        $EncryptedBytes, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    $PasswordText = [Text.Encoding]::ASCII.GetString($PasswordBytes)
    if ($PasswordBytes.Length -ne 64 -or $PasswordText -notmatch '^[0-9A-F]{64}$') {
        throw 'The protected v2 release-key passphrase has an unexpected format.'
    }
    [Environment]::SetEnvironmentVariable('REFORGE_ANDROID_KEYSTORE_PASSWORD',$PasswordText,'Process')
    $PasswordEnvironmentSet = $true

    $SignedPath = Join-Path $WorkPath 'youtube-reforge.apk'
    $SignLog = Join-Path $WorkPath 'apksigner-sign.log'
    $SignArgs = @('-jar',$ApksignerJar,'sign','--ks',$KeyStore,'--ks-type','PKCS12',
        '--ks-key-alias','youtube-reforge-release-v2',
        '--ks-pass','env:REFORGE_ANDROID_KEYSTORE_PASSWORD',
        '--key-pass','env:REFORGE_ANDROID_KEYSTORE_PASSWORD','--out',$SignedPath,$StagePath)
    $SignOutput = & $Java @SignArgs 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) {
        [IO.File]::WriteAllText($SignLog,$SignOutput,[Text.Encoding]::UTF8)
        throw 'Android release signing failed; secret values were not written to the log.'
    }

    $VerifyOutput = & $Java -jar $ApksignerJar verify --verbose --print-certs $SignedPath 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw 'apksigner rejected the release-signed APK.' }
    $CertificateMatch = [regex]::Match($VerifyOutput,'(?m)^Signer(?:\s+#\d+|\s+\([^)]*\))\s+certificate SHA-256 digest:\s*([0-9A-Fa-f:]+)\s*$')
    if (-not $CertificateMatch.Success -or $CertificateMatch.Groups[1].Value.Replace(':','').ToUpperInvariant() -ne
        '812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780') {
        throw 'Release APK certificate does not match the existing v2 signing identity.'
    }
    # The baseline release is signed by the persistent release key with APK Signature Scheme v3.
    # v3 is supported from Android 9 / API 28, the project's verified minimum.
    # The alias is named v2 for key-identity generation history; it does not
    # imply that the APK must contain the older v2 signature scheme.
    if ($VerifyOutput -notmatch '(?m)^Verified using v3 scheme .*: true\r?$') {
        throw 'Release APK signature scheme v3 did not verify.'
    }
    $ReleaseBadging = Invoke-Aapt @('dump','badging',$SignedPath)
    $ReleaseInfo = Get-ApkInfo $ReleaseBadging
    if ($ReleaseInfo.Package -ne $StageInfo.Package -or $ReleaseInfo.VersionCode -ne $StageInfo.VersionCode -or
        $ReleaseInfo.VersionName -ne $StageInfo.VersionName -or $ReleaseInfo.MinSdk -ne $StageInfo.MinSdk -or
        $ReleaseBadging -notmatch "application-label:'YouTube ReForge'") {
        throw 'Release signing changed the package, label, version, or minimum Android version.'
    }
    $StageLibraries = Get-NativeLibraryHashes $StagePath
    $ReleaseLibraries = Get-NativeLibraryHashes $SignedPath
    if (($StageLibraries.Count -eq 0) -or ($StageLibraries.Count -ne $ReleaseLibraries.Count)) {
        throw 'Native architecture inventory differs between stage and release APK.'
    }
    foreach ($name in $StageLibraries.Keys) {
        if ($ReleaseLibraries[$name] -ne $StageLibraries[$name]) { throw "Signing changed native library: $name" }
    }
    $ZipFailure = Get-ApkZipFailure $SignedPath
    if ($ZipFailure) { throw "Release APK ZIP integrity failed at $ZipFailure." }

    $ReleaseHash = Get-Sha256 $SignedPath
    $Schemes = @('v3')
    if ($VerifyOutput -match '(?m)^Verified using v2 scheme .*: true\r?$') { $Schemes += 'v2' }
    if ($VerifyOutput -match 'Verified using v3\.1 scheme.*?: true') { $Schemes += 'v3.1' }
    $Record | Add-Member -MemberType NoteProperty -Name release -Value ([pscustomobject]@{
        fileName = [IO.Path]::GetFileName($OutputPath)
        sha256 = $ReleaseHash
        signingCertificateSha256 = '812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780'
        signerAlias = 'youtube-reforge-release-v2'
        signatureSchemesVerified = $Schemes
    }) -Force
    $ProvenanceOut = "$OutputPath.provenance.json"
    $PatchLogOut = "$OutputPath.patch.log"
    foreach ($file in @($ProvenanceOut,$PatchLogOut)) {
        if (Test-Path -LiteralPath $file) { throw 'Refusing to overwrite an existing release record.' }
    }
    $TempApk = "$OutputPath.tmp-$([guid]::NewGuid().ToString('N'))"
    $TempProvenance = "$ProvenanceOut.tmp-$([guid]::NewGuid().ToString('N'))"
    $TempPatchLog = "$PatchLogOut.tmp-$([guid]::NewGuid().ToString('N'))"
    $TemporaryOutputs = @($TempApk,$TempProvenance,$TempPatchLog)
    Copy-Item -LiteralPath $SignedPath -Destination $TempApk
    [IO.File]::WriteAllText($TempProvenance,($Record | ConvertTo-Json -Depth 40) + "`n",[Text.Encoding]::UTF8)
    Copy-Item -LiteralPath $StageLogPath -Destination $TempPatchLog
    $PromotionPairs = @(
        [pscustomobject]@{Source=$TempApk; Destination=$OutputPath},
        [pscustomobject]@{Source=$TempProvenance; Destination=$ProvenanceOut},
        [pscustomobject]@{Source=$TempPatchLog; Destination=$PatchLogOut}
    )
    foreach ($pair in $PromotionPairs) {
        if (Test-Path -LiteralPath $pair.Destination) { throw 'Refusing to overwrite a release output created concurrently.' }
        Move-Item -LiteralPath $pair.Source -Destination $pair.Destination
    }
    if ((Get-Sha256 $OutputPath) -ne $ReleaseHash) { throw 'Published signed APK hash changed during finalization.' }
    Write-Output "Signed RC candidate: $OutputPath"
    Write-Output "SHA-256: $ReleaseHash"
    Write-Output "Android signing certificate verified; updater runtime remains untested."
}
finally {
    if ($PasswordEnvironmentSet) { [Environment]::SetEnvironmentVariable('REFORGE_ANDROID_KEYSTORE_PASSWORD',$null,'Process') }
    foreach ($bytes in @($EncryptedBytes,$PasswordBytes)) {
        if ($bytes) { [Array]::Clear($bytes,0,$bytes.Length) }
    }
    $PasswordText = $null
    foreach ($tempFile in $TemporaryOutputs) {
        if ($tempFile -and (Test-Path -LiteralPath $tempFile -PathType Leaf)) {
            $resolvedTemp = [IO.Path]::GetFullPath($tempFile)
            $resolvedOutputParent = [IO.Path]::GetFullPath($OutputRoot).TrimEnd('\') + '\'
            $tempName = [IO.Path]::GetFileName($resolvedTemp)
            $allowedTempName = $tempName -match '^youtube-reforge-rc2\.apk\.tmp-' -or
                $tempName -match '^youtube-reforge-rc2\.apk\.provenance\.json\.tmp-' -or
                $tempName -match '^youtube-reforge-rc2\.apk\.patch\.log\.tmp-'
            if ($resolvedTemp.StartsWith($resolvedOutputParent,[StringComparison]::OrdinalIgnoreCase) -and $allowedTempName) {
                Remove-Item -LiteralPath $resolvedTemp -Force
            }
            else { throw 'Refusing to clean an unexpected release temporary file.' }
        }
    }
    $ResolvedWork = [IO.Path]::GetFullPath($WorkPath)
    $ResolvedWorkParent = [IO.Path]::GetFullPath($WorkRoot).TrimEnd('\') + '\'
    if ($ResolvedWork.StartsWith($ResolvedWorkParent,[StringComparison]::OrdinalIgnoreCase) -and
        [IO.Path]::GetFileName($ResolvedWork).StartsWith('sign-local-',[StringComparison]::Ordinal)) {
        Remove-Item -LiteralPath $ResolvedWork -Recurse -Force
    }
    else {
        throw 'Refusing to clean an unexpected temporary signing path.'
    }
}
