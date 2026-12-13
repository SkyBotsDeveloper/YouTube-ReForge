[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
param(
    [Parameter(Mandatory)] [string] $ApkPath,
    [Parameter(Mandatory)] [string] $DeviceTestRecordPath,
    [Parameter(Mandatory)] [ValidatePattern('^v[A-Za-z0-9._+-]{1,96}$')] [string] $Tag,
    [Parameter(Mandatory)] [switch] $AuthorizePrivateApkTransfer
)

$ErrorActionPreference = 'Stop'
$repository = 'SkyBotsDeveloper/YouTube-ReForge-Private-Releases'
$packageName = 'app.youtube.reforge'
$certificateSha256 = '812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780'
$requiredTests = @(
    'installAndFirstLaunch', 'publicPlayback', 'seeking', 'shorts', 'backgroundPlayback',
    'sponsorBlock', 'returnYouTubeDislike', 'revancedSettings', 'gmsCoreLogin'
)

if (-not $AuthorizePrivateApkTransfer) {
    throw 'Private APK transfer is disabled. Rerun only after explicit owner authorization with -AuthorizePrivateApkTransfer.'
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$outputRoot = [IO.Path]::GetFullPath((Join-Path $repoRoot 'output') + [IO.Path]::DirectorySeparatorChar)
$apk = (Resolve-Path -LiteralPath $ApkPath -ErrorAction Stop).Path
$testRecord = (Resolve-Path -LiteralPath $DeviceTestRecordPath -ErrorAction Stop).Path
if (-not $apk.StartsWith($outputRoot, [StringComparison]::OrdinalIgnoreCase) -or
    [IO.Path]::GetExtension($apk) -ine '.apk') {
    throw 'The release APK must be a project-generated .apk directly under output; source APKs and arbitrary files are rejected.'
}
if ($testRecord.StartsWith((Join-Path $repoRoot '.secrets') + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The device test record must not be stored under .secrets.'
}
$apkHash = (Get-FileHash -LiteralPath $apk -Algorithm SHA256).Hash.ToLowerInvariant()
try { $record = Get-Content -LiteralPath $testRecord -Raw | ConvertFrom-Json }
catch { throw 'The device test record is not valid JSON.' }
if ($record.schema -cne 'youtube-reforge-device-test/v1' -or $record.packageName -cne $packageName -or
    $record.apkSha256 -cne $apkHash -or [int]$record.device.androidApi -lt 28 -or
    [string]::IsNullOrWhiteSpace([string]$record.device.manufacturer) -or
    [string]::IsNullOrWhiteSpace([string]$record.device.model)) {
    throw 'The real-device test record must identify this exact APK, package, manufacturer, model, and Android API 28+.'
}
foreach ($test in $requiredTests) {
    if ($record.tests.$test -isnot [bool] -or -not $record.tests.$test) {
        throw "Required real-device check '$test' is not recorded as passed. No APK was uploaded."
    }
}
try {
    $completedAt = [DateTimeOffset]::Parse([string]$record.completedAt)
    if ($completedAt -gt [DateTimeOffset]::UtcNow.AddMinutes(10)) { throw 'future' }
}
catch { throw 'The device test record must include a valid, non-future completedAt timestamp.' }

$gh = Get-Command gh -ErrorAction Stop
$activeLogin = (& $gh.Source api user --jq .login 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $activeLogin -cne 'SkyBotsDeveloper') {
    throw 'The active GitHub CLI account must be SkyBotsDeveloper; no release was created.'
}
$repoInfoText = & $gh.Source api "repos/$repository" --jq '{full_name,visibility,permissions,default_branch}' 2>$null
if ($LASTEXITCODE -ne 0) { throw 'The private delivery repository is unavailable to this authenticated account.' }
$repoInfo = $repoInfoText | ConvertFrom-Json
if ($repoInfo.full_name -cne $repository -or $repoInfo.visibility -cne 'private' -or -not $repoInfo.permissions.admin -or
    [string]::IsNullOrWhiteSpace([string]$repoInfo.default_branch)) {
    throw 'The target must be the intended private repository, with owner admin access and a default branch.'
}

$tempRoot = Join-Path $repoRoot ('.work\private-release-' + [Guid]::NewGuid().ToString('N'))
$resolvedWork = [IO.Path]::GetFullPath((Join-Path $repoRoot '.work') + [IO.Path]::DirectorySeparatorChar)
if (-not $tempRoot.StartsWith($resolvedWork, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'Temporary release staging path escaped the project .work directory.'
}
[void][IO.Directory]::CreateDirectory($tempRoot)
$draftCreated = $false
try {
    $preflightMetadata = Join-Path $tempRoot 'preflight.txt'
    $buildTools = Join-Path $repoRoot '.work\android-build-tools-36.0.0'
    $aapt = Join-Path $buildTools 'aapt.exe'
    $apksignerJar = Join-Path $buildTools 'lib\apksigner.jar'
    foreach ($requiredFile in @($aapt, $apksignerJar, (Join-Path $repoRoot 'scripts\create-release-metadata.py'),
            (Join-Path $repoRoot 'scripts\sign-update-metadata.ps1'),
            (Join-Path $repoRoot '.secrets\updater\metadata-signing-public-v2.pem'))) {
        if (-not (Test-Path -LiteralPath $requiredFile -PathType Leaf)) { throw "Required verified release tool is missing: $requiredFile" }
    }
    if (-not (Get-Command openssl -ErrorAction SilentlyContinue)) { throw 'OpenSSL is required to verify the previous signed metadata.' }
    $pwsh = Join-Path $PSHOME 'pwsh.exe'
    if (-not (Test-Path -LiteralPath $pwsh -PathType Leaf)) { throw 'PowerShell 7 is required to run the existing update-metadata signer.' }

    $preflightUrl = "https://api.github.com/repos/$repository/releases/assets/1"
    & python (Join-Path $repoRoot 'scripts\create-release-metadata.py') $apk `
        --url $preflightUrl --allowed-host api.github.com --output $preflightMetadata `
        --aapt $aapt --apksigner-jar $apksignerJar
    if ($LASTEXITCODE -ne 0) { throw 'APK package, SDK, ABI, ZIP, hash, or persistent signing-certificate verification failed.' }
    $preflight = Get-Content -LiteralPath $preflightMetadata -Raw -Encoding Ascii
    $versionMatch = [regex]::Match($preflight, '(?m)^versionName=([A-Za-z0-9._+-]{1,96})$')
    $codeMatch = [regex]::Match($preflight, '(?m)^versionCode=([1-9][0-9]{0,18})$')
    if (-not $versionMatch.Success -or -not $codeMatch.Success -or $Tag -cne ('v' + $versionMatch.Groups[1].Value)) {
        throw 'The release tag must exactly equal v followed by the verified APK versionName.'
    }

    $matchingRefsText = & $gh.Source api "repos/$repository/git/matching-refs/tags/$Tag"
    if ($LASTEXITCODE -ne 0) { throw 'Could not check for a pre-existing Git tag; refusing to create a release.' }
    $matchingRefs = @($matchingRefsText | ConvertFrom-Json)
    if ($matchingRefs | Where-Object { $_.ref -ceq "refs/tags/$Tag" }) {
        throw 'The release tag already exists; the script never reuses or overwrites a tag.'
    }

    $latestJson = & $gh.Source release list --repo $repository --exclude-drafts --exclude-pre-releases --limit 1 --json tagName,isDraft,isPrerelease
    if ($LASTEXITCODE -ne 0) { throw 'Could not inspect prior stable private releases; refusing to upload.' }
    $latest = @($latestJson | ConvertFrom-Json | Where-Object { -not $_.isDraft -and -not $_.isPrerelease } | Select-Object -First 1)
    if ($latest.Count -gt 0) {
        $latestMetadataPath = Join-Path $tempRoot 'latest-metadata.txt'
        $latestSignaturePath = Join-Path $tempRoot 'latest-metadata.txt.sig'
        & $gh.Source release download $latest[0].tagName --repo $repository `
            --pattern 'youtube-reforge-release.txt' --pattern 'youtube-reforge-release.txt.sig' --dir $tempRoot
        if ($LASTEXITCODE -ne 0) { throw 'Could not retrieve the latest stable signed metadata; refusing to upload.' }
        if (-not (Test-Path -LiteralPath $latestMetadataPath) -or -not (Test-Path -LiteralPath $latestSignaturePath)) {
            throw 'Latest stable release is missing its signed metadata pair; refusing to upload.'
        }
        $derSignaturePath = Join-Path $tempRoot 'latest-signature.der'
        try { [IO.File]::WriteAllBytes($derSignaturePath, [Convert]::FromBase64String((Get-Content $latestSignaturePath -Raw -Encoding Ascii).Trim())) }
        catch { throw 'Latest release metadata signature is malformed; refusing to upload.' }
        $verifyText = & openssl dgst -sha256 -verify (Join-Path $repoRoot '.secrets\updater\metadata-signing-public-v2.pem') `
            -signature $derSignaturePath $latestMetadataPath 2>&1 | Out-String
        if ($LASTEXITCODE -ne 0 -or $verifyText -notmatch 'Verified OK') { throw 'Latest stable release metadata signature does not verify under the pinned v2 identity.' }
        $oldMetadata = Get-Content $latestMetadataPath -Raw -Encoding Ascii
        $oldCode = [regex]::Match($oldMetadata, '(?m)^versionCode=([1-9][0-9]{0,18})$')
        $oldMinSdk = [regex]::Match($oldMetadata, '(?m)^minSdk=([1-9][0-9]{0,3})$')
        $oldUrl = [regex]::Match($oldMetadata, '(?m)^apkUrl=(https://api\.github\.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/assets/[1-9][0-9]{0,18})$')
        if ($oldMetadata -notmatch '(?m)^schema=youtube-reforge-release-v1$' -or
            $oldMetadata -notmatch '(?m)^channel=stable$' -or
            $oldMetadata -notmatch ('(?m)^packageName=' + [regex]::Escape($packageName) + '$') -or
            $oldMetadata -notmatch ('(?im)^signingCertificateSha256=' + $certificateSha256 + '$') -or
            -not $oldCode.Success -or -not $oldMinSdk.Success -or [int]$oldMinSdk.Groups[1].Value -lt 28 -or
            -not $oldUrl.Success) {
            throw 'Latest signed metadata does not match this app, signer, API floor, or private asset host.'
        }
        if ([long]$codeMatch.Groups[1].Value -le [long]$oldCode.Groups[1].Value) {
            throw 'The candidate APK versionCode is not strictly newer than the latest verified stable release.'
        }
    }

    if (-not $PSCmdlet.ShouldProcess("private repository $repository", "Create a draft release and upload the explicitly authorized APK $($apk)")) {
        'Preflight passed; -WhatIf made no GitHub release or APK upload.'
        return
    }

    & $gh.Source release create $Tag --repo $repository --target $repoInfo.default_branch --draft `
        --title "YouTube ReForge $($versionMatch.Groups[1].Value)" `
        --notes 'Private, owner-authorized YouTube ReForge build. Signed metadata and device test record were checked locally.'
    if ($LASTEXITCODE -ne 0) { throw 'GitHub could not create the private draft release.' }
    $draftCreated = $true
    $uploadApk = Join-Path $tempRoot 'youtube-reforge.apk'
    New-Item -ItemType HardLink -Path $uploadApk -Target $apk | Out-Null
    & $gh.Source release upload $Tag $uploadApk --repo $repository
    if ($LASTEXITCODE -ne 0) { throw 'APK upload to the private draft release failed; the draft remains unpublished.' }

    $releaseText = & $gh.Source api "repos/$repository/releases/tags/$Tag"
    if ($LASTEXITCODE -ne 0) { throw 'Could not read back the private draft release.' }
    $release = $releaseText | ConvertFrom-Json
    $apkAssets = @($release.assets | Where-Object { $_.name -ceq 'youtube-reforge.apk' -and $_.state -ceq 'uploaded' })
    if ($apkAssets.Count -ne 1) { throw 'The draft release did not contain exactly one complete APK asset; it remains unpublished.' }

    $metadataPath = Join-Path $tempRoot 'youtube-reforge-release.txt'
    $signaturePath = Join-Path $tempRoot 'youtube-reforge-release.txt.sig'
    $assetUrl = "https://api.github.com/repos/$repository/releases/assets/$($apkAssets[0].id)"
    & python (Join-Path $repoRoot 'scripts\create-release-metadata.py') $apk `
        --url $assetUrl --allowed-host api.github.com --output $metadataPath `
        --aapt $aapt --apksigner-jar $apksignerJar
    if ($LASTEXITCODE -ne 0) { throw 'Release metadata generation failed; the draft remains unpublished.' }
    & $pwsh -NoProfile -File (Join-Path $repoRoot 'scripts\sign-update-metadata.ps1') `
        -MetadataFile $metadataPath -SignatureFile $signaturePath
    if ($LASTEXITCODE -ne 0 -or -not (Test-Path -LiteralPath $signaturePath -PathType Leaf)) {
        throw 'Release metadata signing or local verification failed; the draft remains unpublished.'
    }
    & $gh.Source release upload $Tag $metadataPath $signaturePath --repo $repository
    if ($LASTEXITCODE -ne 0) { throw 'Signed metadata assets could not be attached; the draft remains unpublished.' }

    $verifiedDraftText = & $gh.Source api "repos/$repository/releases/$($release.id)"
    if ($LASTEXITCODE -ne 0) { throw 'Could not verify the complete private draft release; it remains unpublished.' }
    $verifiedDraft = $verifiedDraftText | ConvertFrom-Json
    $expectedNames = @('youtube-reforge.apk','youtube-reforge-release.txt','youtube-reforge-release.txt.sig')
    $actualNames = @($verifiedDraft.assets | Where-Object { $_.state -ceq 'uploaded' } | ForEach-Object { $_.name } | Sort-Object)
    if ($actualNames.Count -ne 3 -or (@($actualNames) -join '|') -cne (@($expectedNames | Sort-Object) -join '|')) {
        throw 'The private draft asset set is incomplete or contains an unexpected file; it remains unpublished.'
    }

    & $gh.Source api --method PATCH "repos/$repository/releases/$($release.id)" -F draft=false | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'GitHub failed to publish the verified private release.' }
    $publishedText = & $gh.Source api "repos/$repository/releases/$($release.id)" --jq '{draft,prerelease,tag_name}'
    if ($LASTEXITCODE -ne 0) { throw 'Could not verify the published private release state.' }
    $published = $publishedText | ConvertFrom-Json
    if ($published.draft -or $published.prerelease -or $published.tag_name -cne $Tag) {
        throw 'The private GitHub Release did not publish in the expected stable state.'
    }
    "Published signed YouTube ReForge release $Tag to the authorized private repository."
    "APK SHA-256: $apkHash"
    'The APK was never sent to the public source repository or website.'
}
catch {
    if ($draftCreated) { Write-Warning "An unpublished private draft may remain at $repository/$Tag; inspect it before retrying. No public release was intentionally created." }
    throw
}
finally {
    if (Test-Path -LiteralPath $tempRoot -PathType Container) {
        $deleteTarget = (Resolve-Path -LiteralPath $tempRoot).Path
        if (-not $deleteTarget.StartsWith($resolvedWork, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Refusing to remove a temporary path outside project .work.'
        }
        Remove-Item -LiteralPath $deleteTarget -Recurse -Force
    }
}
