[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.IO.Compression

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$restoreScript = Join-Path $PSScriptRoot 'restore-signing-backup.ps1'
$workRoot = Join-Path $repoRoot '.work'
$testRoot = Join-Path $workRoot ('.backup-verify-selftest-' + [Guid]::NewGuid().ToString('N'))
if (Test-Path -LiteralPath $testRoot) { throw 'Synthetic verification test directory collision.' }
$null = [IO.Directory]::CreateDirectory($testRoot)

$expectedNames = @(
    'private/revanced-private-key.asc',
    'public/revanced-public-key-ring.gpg',
    'public/revanced-pgp-fingerprint.txt',
    'private/openpgp-revocation-certificate.rev',
    'private/android-release-keystore.p12',
    'public/android-release-certificate.pem',
    'private/update-metadata-signing-key.pem',
    'public/update-metadata-signing-key.pem',
    'recovery-passphrases/rvp-passphrase.txt',
    'recovery-passphrases/android-keystore-passphrase.txt',
    'recovery-passphrases/metadata-passphrase.txt',
    'README-restore.txt'
)
$script:VerificationFixturePhrase = 'Disposable synthetic backup verification phrase 2026'

function Read-Host {
    [CmdletBinding()]
    param([string] $Prompt, [switch] $AsSecureString)
    if (-not $AsSecureString -or $Prompt -cne 'Enter the offline backup recovery phrase') {
        throw 'The synthetic test intercepted an unexpected prompt.'
    }
    ConvertTo-SecureString -String $VerificationFixturePhrase -AsPlainText -Force
}

function New-EncryptedFixture {
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] [string[]] $EntryNames,
        [Parameter(Mandatory)] [string] $Phrase
    )
    $memory = [IO.MemoryStream]::new()
    $zip = $null
    $zipBytes = $null
    $phraseBytes = $null
    $salt = $null
    $nonce = $null
    $tag = $null
    $associatedData = $null
    $key = $null
    $ciphertext = $null
    $container = $null
    $aes = $null
    try {
        $zip = [IO.Compression.ZipArchive]::new($memory, [IO.Compression.ZipArchiveMode]::Create, $true)
        for ($index = 0; $index -lt $EntryNames.Count; $index++) {
            $entry = $zip.CreateEntry($EntryNames[$index], [IO.Compression.CompressionLevel]::NoCompression)
            $stream = $entry.Open()
            $fixtureBytes = [Text.Encoding]::UTF8.GetBytes("Synthetic fixture item $index")
            try { $stream.Write($fixtureBytes, 0, $fixtureBytes.Length) }
            finally {
                $stream.Dispose()
                [Array]::Clear($fixtureBytes, 0, $fixtureBytes.Length)
            }
        }
        $zip.Dispose()
        $zip = $null
        $zipBytes = $memory.ToArray()

        $magic = [Text.Encoding]::ASCII.GetBytes('YTRBACKUP1')
        $salt = [byte[]]::new(32)
        $nonce = [byte[]]::new(12)
        $tag = [byte[]]::new(16)
        [Security.Cryptography.RandomNumberGenerator]::Fill($salt)
        [Security.Cryptography.RandomNumberGenerator]::Fill($nonce)
        $associatedData = [byte[]]::new($magic.Length + $salt.Length + $nonce.Length)
        [Array]::Copy($magic, 0, $associatedData, 0, $magic.Length)
        [Array]::Copy($salt, 0, $associatedData, $magic.Length, $salt.Length)
        [Array]::Copy($nonce, 0, $associatedData, $magic.Length + $salt.Length, $nonce.Length)
        $phraseBytes = [Text.Encoding]::UTF8.GetBytes($Phrase)
        $key = [Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2(
            $phraseBytes, $salt, 600000, [Security.Cryptography.HashAlgorithmName]::SHA512, 32
        )
        $ciphertext = [byte[]]::new($zipBytes.Length)
        $aes = [Security.Cryptography.AesGcm]::new($key, 16)
        $aes.Encrypt($nonce, $zipBytes, $ciphertext, $tag, $associatedData)
        $container = [byte[]]::new($associatedData.Length + $tag.Length + $ciphertext.Length)
        [Array]::Copy($associatedData, 0, $container, 0, $associatedData.Length)
        [Array]::Copy($tag, 0, $container, $associatedData.Length, $tag.Length)
        [Array]::Copy($ciphertext, 0, $container, $associatedData.Length + $tag.Length, $ciphertext.Length)
        [IO.File]::WriteAllBytes($Path, $container)
    }
    finally {
        if ($zip) { $zip.Dispose() }
        if ($aes) { $aes.Dispose() }
        $memory.Dispose()
        foreach ($bytes in @($zipBytes, $phraseBytes, $salt, $nonce, $tag, $associatedData, $key, $ciphertext, $container)) {
            if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
        }
    }
}

try {
    $validFixture = Join-Path $testRoot 'valid.ytrbackup'
    New-EncryptedFixture -Path $validFixture -EntryNames $expectedNames -Phrase $script:VerificationFixturePhrase
    $validOutput = (& $restoreScript -Backup $validFixture -VerifyOnly | Out-String)
    if ($validOutput -notmatch 'authenticated and decrypted in memory' -or $validOutput -match [regex]::Escape($script:VerificationFixturePhrase)) {
        throw 'The valid synthetic fixture did not return a safe verification-only result.'
    }
    $diskFiles = @(Get-ChildItem -LiteralPath $testRoot -Force -File)
    $diskDirectories = @(Get-ChildItem -LiteralPath $testRoot -Force -Directory)
    if ($diskFiles.Count -ne 1 -or $diskFiles[0].Name -cne 'valid.ytrbackup' -or $diskDirectories.Count -ne 0) {
        throw 'Verification-only mode created unexpected files or directories.'
    }

    $tamperedPath = Join-Path $testRoot 'tampered.ytrbackup'
    $tamperedBytes = [IO.File]::ReadAllBytes($validFixture)
    try {
        $tamperedBytes[$tamperedBytes.Length - 1] = $tamperedBytes[$tamperedBytes.Length - 1] -bxor 1
        [IO.File]::WriteAllBytes($tamperedPath, $tamperedBytes)
    }
    finally { [Array]::Clear($tamperedBytes, 0, $tamperedBytes.Length) }
    $tamperRejected = $false
    try { $null = & $restoreScript -Backup $tamperedPath -VerifyOnly }
    catch { $tamperRejected = $_.Exception.Message -match 'Backup authentication failed' }
    if (-not $tamperRejected) { throw 'The synthetic tampered fixture was not rejected by AES-GCM authentication.' }
    $diskDirectories = @(Get-ChildItem -LiteralPath $testRoot -Force -Directory)
    if ($diskDirectories.Count -ne 0) { throw 'A rejected fixture created an unexpected directory.' }

    $badInventoryNames = @($expectedNames)
    $badInventoryNames[0] = 'private/unexpected-test-item.txt'
    $badInventoryPath = Join-Path $testRoot 'bad-inventory.ytrbackup'
    New-EncryptedFixture -Path $badInventoryPath -EntryNames $badInventoryNames -Phrase $script:VerificationFixturePhrase
    $inventoryRejected = $false
    try { $null = & $restoreScript -Backup $badInventoryPath -VerifyOnly }
    catch { $inventoryRejected = $_.Exception.Message -match 'expected signing-identity inventory' }
    if (-not $inventoryRejected) { throw 'The synthetic unexpected inventory was not rejected.' }
    $diskDirectories = @(Get-ChildItem -LiteralPath $testRoot -Force -Directory)
    if ($diskDirectories.Count -ne 0) { throw 'An inventory-rejected fixture created an unexpected directory.' }

    'Backup verification-only synthetic tests passed: valid AES-GCM archive accepted; tampered ciphertext and unexpected inventory rejected; no files extracted.'
}
finally {
    $script:VerificationFixturePhrase = $null
    $resolvedRoot = [IO.Path]::GetFullPath($testRoot)
    $workspacePrefix = $repoRoot.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
    if ($resolvedRoot.StartsWith($workspacePrefix, [StringComparison]::OrdinalIgnoreCase) -and
        (Split-Path -Leaf $resolvedRoot) -match '^\.backup-verify-selftest-[0-9a-f]{32}$' -and
        (Test-Path -LiteralPath $resolvedRoot -PathType Container)) {
        Remove-Item -LiteralPath $resolvedRoot -Recurse -Force
    }
}

