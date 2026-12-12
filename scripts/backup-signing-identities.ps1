[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $Destination
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.IO.Compression

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$secretRoot = (Resolve-Path (Join-Path $repoRoot '.secrets')).Path
$destinationPath = [IO.Path]::GetFullPath($Destination)
if ([IO.Path]::GetExtension($destinationPath) -ne '.ytrbackup') {
    throw 'Use a new .ytrbackup encrypted-backup filename.'
}
if ($destinationPath.StartsWith($repoRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
    throw 'The backup destination must be outside the project workspace.'
}
if (Test-Path -LiteralPath $destinationPath) { throw 'The destination already exists; refusing to overwrite it.' }
$driveRoot = [IO.Path]::GetPathRoot($destinationPath)
$drive = [IO.DriveInfo]::new($driveRoot)
if (-not $drive.IsReady -or $drive.DriveType -ne [IO.DriveType]::Removable) {
    throw 'Connect a removable offline drive and provide a new .ytrbackup destination on that drive.'
}
$parent = Split-Path -Parent $destinationPath
if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw 'The destination directory must already exist.' }

$fingerprint = (Get-Content -LiteralPath (Join-Path $secretRoot 'revanced-pgp-fingerprint-v2.txt') -Raw).Trim().ToUpperInvariant()
if ($fingerprint -notmatch '^[0-9A-F]{40}$') { throw 'The v2 OpenPGP fingerprint file is invalid.' }
$revocation = Join-Path $secretRoot ("gpg-v2\openpgp-revocs.d\$fingerprint.rev")
$files = @(
    @{ Entry = 'private/revanced-private-key.asc'; Path = (Join-Path $secretRoot 'revanced-private-key-v2.asc') },
    @{ Entry = 'public/revanced-public-key-ring.gpg'; Path = (Join-Path $secretRoot 'revanced-public-key-ring-v2.gpg') },
    @{ Entry = 'public/revanced-pgp-fingerprint.txt'; Path = (Join-Path $secretRoot 'revanced-pgp-fingerprint-v2.txt') },
    @{ Entry = 'private/openpgp-revocation-certificate.rev'; Path = $revocation },
    @{ Entry = 'private/android-release-keystore.p12'; Path = (Join-Path $secretRoot 'android\youtube-reforge-release-v2.p12') },
    @{ Entry = 'public/android-release-certificate.pem'; Path = (Join-Path $secretRoot 'android\youtube-reforge-release-v2-cert.pem') },
    @{ Entry = 'private/update-metadata-signing-key.pem'; Path = (Join-Path $secretRoot 'updater\metadata-signing-private-v2.pem') },
    @{ Entry = 'public/update-metadata-signing-key.pem'; Path = (Join-Path $secretRoot 'updater\metadata-signing-public-v2.pem') }
)
foreach ($item in $files) {
    if (-not (Test-Path -LiteralPath $item.Path -PathType Leaf)) { throw "Required v2 backup input is missing: $($item.Entry)" }
}

$acl = Get-Acl -LiteralPath $secretRoot
if (-not $acl.AreAccessRulesProtected) { throw 'The .secrets ACL must be protected before creating a backup.' }
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
foreach ($item in @($secretRoot) + @(Get-ChildItem -LiteralPath $secretRoot -Force -Recurse | ForEach-Object FullName)) {
    foreach ($entry in (Get-Acl -LiteralPath $item).Access) {
        $entrySid = $entry.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
        if ($entrySid -notin @($currentSid, 'S-1-5-18') -or $entry.AccessControlType -ne 'Allow') {
            throw 'The .secrets ACL is broader than the current user and SYSTEM.'
        }
    }
}

function Get-ProtectedPassphraseBytes([string] $Path) {
    $cipher = [IO.File]::ReadAllBytes($Path)
    $plain = $null
    try {
        $plain = [Security.Cryptography.ProtectedData]::Unprotect(
            $cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
        )
        if ($plain.Length -ne 64) { throw 'A protected v2 passphrase has an unexpected length.' }
        foreach ($character in $plain) {
            if (-not (($character -ge 48 -and $character -le 57) -or ($character -ge 65 -and $character -le 70))) {
                throw 'A protected v2 passphrase has an unexpected format.'
            }
        }
        return ,([byte[]]$plain.Clone())
    }
    finally {
        [Array]::Clear($cipher, 0, $cipher.Length)
        if ($plain) { [Array]::Clear($plain, 0, $plain.Length) }
    }
}

function Convert-SecureStringToCharacters([Security.SecureString] $Value) {
    $pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($Value)
    $characters = [char[]]::new($Value.Length)
    try {
        for ($index = 0; $index -lt $characters.Length; $index++) {
            $characters[$index] = [char][Runtime.InteropServices.Marshal]::ReadInt16($pointer, 2 * $index)
        }
        return ,$characters
    }
    catch {
        [Array]::Clear($characters, 0, $characters.Length)
        throw
    }
    finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer) }
}

function Add-ZipBytes([IO.Compression.ZipArchive] $Archive, [string] $Name, [byte[]] $Bytes) {
    $entry = $Archive.CreateEntry($Name, [IO.Compression.CompressionLevel]::Optimal)
    $stream = $entry.Open()
    try { $stream.Write($Bytes, 0, $Bytes.Length) }
    finally { $stream.Dispose() }
}

$rvpPassphrase = $null
$androidPassphrase = $null
$metadataPassphrase = $null
$firstSecure = $null
$secondSecure = $null
$firstCharacters = $null
$secondCharacters = $null
$phraseBytes = $null
$secondPhraseBytes = $null
try {
    $rvpPassphrase = Get-ProtectedPassphraseBytes (Join-Path $secretRoot 'protected\rvp-passphrase-v2.dpapi')
    $androidPassphrase = Get-ProtectedPassphraseBytes (Join-Path $secretRoot 'protected\android-keystore-passphrase-v2.dpapi')
    $metadataPassphrase = Get-ProtectedPassphraseBytes (Join-Path $secretRoot 'protected\metadata-passphrase-v2.dpapi')

    $firstSecure = Read-Host 'Enter a new offline backup recovery phrase (24+ printable characters)' -AsSecureString
    $secondSecure = Read-Host 'Re-enter the offline backup recovery phrase' -AsSecureString
    $firstCharacters = Convert-SecureStringToCharacters $firstSecure
    $secondCharacters = Convert-SecureStringToCharacters $secondSecure
    $firstSecure.Dispose()
    $secondSecure.Dispose()
    if ($firstCharacters.Length -lt 24 -or $firstCharacters.Where({ [int]$_ -lt 0x20 -or [int]$_ -gt 0x7e }).Count -gt 0) {
        throw 'Use at least 24 printable ASCII characters and no line breaks.'
    }
    if ($firstCharacters.Length -ne $secondCharacters.Length) { throw 'The recovery phrases did not match.' }
    $phraseBytes = [Text.Encoding]::UTF8.GetBytes($firstCharacters)
    $secondPhraseBytes = [Text.Encoding]::UTF8.GetBytes($secondCharacters)
    [Array]::Clear($firstCharacters, 0, $firstCharacters.Length)
    [Array]::Clear($secondCharacters, 0, $secondCharacters.Length)
    if (-not [Security.Cryptography.CryptographicOperations]::FixedTimeEquals($phraseBytes, $secondPhraseBytes)) {
        throw 'The recovery phrases did not match.'
    }
    [Array]::Clear($secondPhraseBytes, 0, $secondPhraseBytes.Length)
    $secondPhraseBytes = $null
}
catch {
    foreach ($bytes in @($rvpPassphrase, $androidPassphrase, $metadataPassphrase, $phraseBytes, $secondPhraseBytes)) {
        if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
    foreach ($characters in @($firstCharacters, $secondCharacters)) {
        if ($characters) { [Array]::Clear($characters, 0, $characters.Length) }
    }
    if ($firstSecure) { $firstSecure.Dispose() }
    if ($secondSecure) { $secondSecure.Dispose() }
    throw
}

$temporaryPath = $destinationPath + '.tmp.' + [Guid]::NewGuid().ToString('N')
$memory = $null
$archive = $null
$zipBytes = $null
$salt = $null
$nonce = $null
$tag = $null
$associatedData = $null
$key = $null
$ciphertext = $null
$containerBytes = $null
$onDiskBytes = $null
$readMagic = $null
$readAssociatedData = $null
$readSalt = $null
$readNonce = $null
$readTag = $null
$readCiphertext = $null
$decryptedBytes = $null
$plainHash = $null
$decryptedHash = $null
$aes = $null
$verifyAes = $null
$backupVerified = $false
try {
    $memory = [IO.MemoryStream]::new()
    $archive = [IO.Compression.ZipArchive]::new($memory, [IO.Compression.ZipArchiveMode]::Create, $true)
    foreach ($item in $files) {
        $bytes = [IO.File]::ReadAllBytes($item.Path)
        try { Add-ZipBytes $archive $item.Entry $bytes }
        finally { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
    foreach ($item in @(
        @{ Name = 'recovery-passphrases/rvp-passphrase.txt'; Value = $rvpPassphrase },
        @{ Name = 'recovery-passphrases/android-keystore-passphrase.txt'; Value = $androidPassphrase },
        @{ Name = 'recovery-passphrases/metadata-passphrase.txt'; Value = $metadataPassphrase }
    )) { Add-ZipBytes $archive $item.Name $item.Value }
    $restoreNote = @"
YouTube ReForge v2 signing identity backup

This ZIP contains encrypted private keys and their recovery passphrases. The outer
YTRBACKUP1 file uses PBKDF2-HMAC-SHA512 (600,000 iterations) and AES-256-GCM.
Store the encryption recovery phrase separately from the removable drive.

The OpenPGP key fingerprint is $fingerprint. Its effective GPG signing passphrase is
the 64-character value plus one trailing carriage return. The repository workflow
adds that CR to its temporary passphrase file. The recovery-passphrases directory
stores the 64-character base value.

To restore, run scripts/restore-signing-backup.ps1 with this .ytrbackup file and a
new destination directory. The script authenticates before extracting and restricts
the restored directory to the current user and SYSTEM. The recovery-passphrases
directory contains plaintext passwords after restoration; protect them before moving
the encrypted private files and public trust material into .secrets. The Android app
release key is PKCS#12; the update metadata key is a separately encrypted P-256 PEM.
"@
    $noteBytes = [Text.Encoding]::UTF8.GetBytes($restoreNote)
    try { Add-ZipBytes $archive 'README-restore.txt' $noteBytes }
    finally { [Array]::Clear($noteBytes, 0, $noteBytes.Length) }
    $archive.Dispose()
    $archive = $null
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
    $key = [Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2(
        $phraseBytes, $salt, 600000, [Security.Cryptography.HashAlgorithmName]::SHA512, 32
    )
    $ciphertext = [byte[]]::new($zipBytes.Length)
    $aes = [Security.Cryptography.AesGcm]::new($key, 16)
    $aes.Encrypt($nonce, $zipBytes, $ciphertext, $tag, $associatedData)
    $containerBytes = [byte[]]::new($associatedData.Length + $tag.Length + $ciphertext.Length)
    [Array]::Copy($associatedData, 0, $containerBytes, 0, $associatedData.Length)
    [Array]::Copy($tag, 0, $containerBytes, $associatedData.Length, $tag.Length)
    [Array]::Copy($ciphertext, 0, $containerBytes, $associatedData.Length + $tag.Length, $ciphertext.Length)

    $file = [IO.File]::Open($temporaryPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
    try { $file.Write($containerBytes, 0, $containerBytes.Length); $file.Flush($true) }
    finally { $file.Dispose() }
    $onDiskBytes = [IO.File]::ReadAllBytes($temporaryPath)

    $magicLength = $magic.Length
    $headerLength = $magicLength + 32 + 12
    $tagLength = 16
    if ($onDiskBytes.Length -lt ($headerLength + $tagLength + 1)) { throw 'Encrypted backup is truncated.' }
    $readMagic = [byte[]]::new($magicLength)
    [Array]::Copy($onDiskBytes, 0, $readMagic, 0, $magicLength)
    if (-not [Security.Cryptography.CryptographicOperations]::FixedTimeEquals($magic, $readMagic)) {
        throw 'Encrypted backup format validation failed.'
    }
    $readAssociatedData = [byte[]]::new($headerLength)
    [Array]::Copy($onDiskBytes, 0, $readAssociatedData, 0, $headerLength)
    $readSalt = [byte[]]::new(32)
    $readNonce = [byte[]]::new(12)
    $readTag = [byte[]]::new($tagLength)
    [Array]::Copy($onDiskBytes, $magicLength, $readSalt, 0, $readSalt.Length)
    [Array]::Copy($onDiskBytes, $magicLength + $readSalt.Length, $readNonce, 0, $readNonce.Length)
    [Array]::Copy($onDiskBytes, $headerLength, $readTag, 0, $tagLength)
    $ciphertextLength = $onDiskBytes.Length - $headerLength - $tagLength
    $readCiphertext = [byte[]]::new($ciphertextLength)
    [Array]::Copy($onDiskBytes, $headerLength + $tagLength, $readCiphertext, 0, $ciphertextLength)
    $verifyKey = [Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2(
        $phraseBytes, $readSalt, 600000, [Security.Cryptography.HashAlgorithmName]::SHA512, 32
    )
    $decryptedBytes = [byte[]]::new($ciphertextLength)
    $verifyAes = [Security.Cryptography.AesGcm]::new($verifyKey, 16)
    $verifyAes.Decrypt($readNonce, $readCiphertext, $readTag, $decryptedBytes, $readAssociatedData)
    $plainHash = [Security.Cryptography.SHA256]::HashData($zipBytes)
    $decryptedHash = [Security.Cryptography.SHA256]::HashData($decryptedBytes)
    if (-not [Security.Cryptography.CryptographicOperations]::FixedTimeEquals($plainHash, $decryptedHash)) {
        throw 'The decrypted archive checksum did not match the in-memory archive.'
    }

    [IO.File]::Move($temporaryPath, $destinationPath)
    $backupVerified = $true
    'Encrypted offline backup created and verified: ' + $destinationPath
    'bytes=' + (Get-Item -LiteralPath $destinationPath).Length
    'Store the recovery phrase separately; do not store it beside this file.'
}
finally {
    if ($archive) { $archive.Dispose() }
    if ($aes) { $aes.Dispose() }
    if ($verifyAes) { $verifyAes.Dispose() }
    if ($memory) {
        try { $buffer = $memory.GetBuffer(); [Array]::Clear($buffer, 0, $buffer.Length) } catch {}
        $memory.Dispose()
    }
    foreach ($bytes in @(
        $phraseBytes, $secondPhraseBytes, $rvpPassphrase, $androidPassphrase, $metadataPassphrase,
        $zipBytes, $salt, $nonce, $tag, $associatedData, $key, $ciphertext, $containerBytes,
        $onDiskBytes, $readMagic, $readAssociatedData, $readSalt, $readNonce, $readTag,
        $readCiphertext, $decryptedBytes, $plainHash, $decryptedHash, $verifyKey
    )) {
        if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
    if (-not $backupVerified -and (Test-Path -LiteralPath $temporaryPath -PathType Leaf)) {
        Remove-Item -LiteralPath $temporaryPath -Force
    }
}

