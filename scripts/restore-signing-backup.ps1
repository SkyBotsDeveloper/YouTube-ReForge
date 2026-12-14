[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string] $Backup,

    [string] $Destination,

    [switch] $VerifyOnly
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Security
Add-Type -AssemblyName System.IO.Compression

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$backupPath = [IO.Path]::GetFullPath($Backup)
if ([IO.Path]::GetExtension($backupPath) -ne '.ytrbackup') { throw 'The backup file must use the .ytrbackup extension.' }
if (-not (Test-Path -LiteralPath $backupPath -PathType Leaf)) { throw 'The encrypted backup file does not exist.' }
if ($VerifyOnly) {
    if (-not [string]::IsNullOrWhiteSpace($Destination)) {
        throw 'Do not supply a destination with -VerifyOnly; no files will be extracted.'
    }
    $destinationPath = $null
    $parent = $null
}
else {
    if ([string]::IsNullOrWhiteSpace($Destination)) { throw 'Specify -Destination when restoring files.' }
    $destinationPath = [IO.Path]::GetFullPath($Destination)
    if ($destinationPath.StartsWith($repoRoot + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) {
        throw 'Restore the signing material outside the project workspace.'
    }
    if (Test-Path -LiteralPath $destinationPath) { throw 'The restore destination already exists; refusing to overwrite it.' }
    $parent = Split-Path -Parent $destinationPath
    if (-not (Test-Path -LiteralPath $parent -PathType Container)) { throw 'The restore parent directory must already exist.' }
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

$magic = [Text.Encoding]::ASCII.GetBytes('YTRBACKUP1')
$backupBytes = [IO.File]::ReadAllBytes($backupPath)
$associatedData = $null
$salt = $null
$nonce = $null
$tag = $null
$ciphertext = $null
$phraseCharacters = $null
$phraseBytes = $null
$key = $null
$plainBytes = $null
$archiveMemory = $null
$archive = $null
$temporaryDirectory = $null
$directorySecurity = $null
$createdDestination = $false
$aes = $null
$securePhrase = $null
try {
    $headerLength = $magic.Length + 32 + 12
    $tagLength = 16
    if ($backupBytes.Length -lt ($headerLength + $tagLength + 1)) { throw 'Encrypted backup is truncated.' }
    $actualMagic = [byte[]]::new($magic.Length)
    [Array]::Copy($backupBytes, 0, $actualMagic, 0, $magic.Length)
    if (-not [Security.Cryptography.CryptographicOperations]::FixedTimeEquals($magic, $actualMagic)) {
        throw 'Encrypted backup format is not recognized.'
    }
    $associatedData = [byte[]]::new($headerLength)
    [Array]::Copy($backupBytes, 0, $associatedData, 0, $headerLength)
    $salt = [byte[]]::new(32)
    $nonce = [byte[]]::new(12)
    $tag = [byte[]]::new($tagLength)
    [Array]::Copy($backupBytes, $magic.Length, $salt, 0, $salt.Length)
    [Array]::Copy($backupBytes, $magic.Length + $salt.Length, $nonce, 0, $nonce.Length)
    [Array]::Copy($backupBytes, $headerLength, $tag, 0, $tagLength)
    $cipherLength = $backupBytes.Length - $headerLength - $tagLength
    $ciphertext = [byte[]]::new($cipherLength)
    [Array]::Copy($backupBytes, $headerLength + $tagLength, $ciphertext, 0, $cipherLength)

    $securePhrase = Read-Host 'Enter the offline backup recovery phrase' -AsSecureString
    $phraseCharacters = Convert-SecureStringToCharacters $securePhrase
    $securePhrase.Dispose()
    if ($phraseCharacters.Length -lt 24 -or $phraseCharacters.Where({ [int]$_ -lt 0x20 -or [int]$_ -gt 0x7e }).Count -gt 0) {
        throw 'The recovery phrase format is invalid.'
    }
    $phraseBytes = [Text.Encoding]::UTF8.GetBytes($phraseCharacters)
    [Array]::Clear($phraseCharacters, 0, $phraseCharacters.Length)
    $phraseCharacters = $null
    $key = [Security.Cryptography.Rfc2898DeriveBytes]::Pbkdf2(
        $phraseBytes, $salt, 600000, [Security.Cryptography.HashAlgorithmName]::SHA512, 32
    )
    $plainBytes = [byte[]]::new($cipherLength)
    $aes = [Security.Cryptography.AesGcm]::new($key, 16)
    try { $aes.Decrypt($nonce, $ciphertext, $tag, $plainBytes, $associatedData) }
    catch [Security.Cryptography.AuthenticationTagMismatchException] {
        throw 'Backup authentication failed. Check the recovery phrase and backup integrity.'
    }

    $archiveMemory = [IO.MemoryStream]::new($plainBytes, $false)
    $archive = [IO.Compression.ZipArchive]::new($archiveMemory, [IO.Compression.ZipArchiveMode]::Read, $true)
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
    $actualNames = @($archive.Entries | ForEach-Object FullName | Sort-Object -CaseSensitive)
    $expectedSorted = @($expectedNames | Sort-Object -CaseSensitive)
    if ($actualNames.Count -ne $expectedSorted.Count -or ($actualNames -join "`n") -cne ($expectedSorted -join "`n")) {
        throw 'Backup contents do not match the expected signing-identity inventory.'
    }
    $totalExpanded = [long]0
    foreach ($entry in $archive.Entries) {
        if ($entry.Length -gt 1048576) { throw 'A backup entry exceeds the 1 MiB safety limit.' }
        $totalExpanded += $entry.Length
    }
    if ($totalExpanded -gt 4194304) { throw 'The backup exceeds the 4 MiB expanded-size safety limit.' }

    if ($VerifyOnly) {
        'Encrypted backup authenticated and decrypted in memory; expected inventory and size checks passed. No signing files were extracted.'
        return
    }

    $currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User
    $systemSid = [Security.Principal.SecurityIdentifier]::new('S-1-5-18')
    $directorySecurity = [Security.AccessControl.DirectorySecurity]::new()
    $directorySecurity.SetAccessRuleProtection($true, $false)
    $inheritance = [Security.AccessControl.InheritanceFlags]::ContainerInherit -bor [Security.AccessControl.InheritanceFlags]::ObjectInherit
    foreach ($sid in @($currentSid, $systemSid)) {
        $rule = [Security.AccessControl.FileSystemAccessRule]::new(
            $sid, [Security.AccessControl.FileSystemRights]::FullControl, $inheritance,
            [Security.AccessControl.PropagationFlags]::None, [Security.AccessControl.AccessControlType]::Allow
        )
        $directorySecurity.AddAccessRule($rule)
    }

    $temporaryDirectory = Join-Path $parent ('.ytr-restore-' + [Guid]::NewGuid().ToString('N'))
    if (Test-Path -LiteralPath $temporaryDirectory) { throw 'Temporary restore directory collision.' }
    $null = [IO.Directory]::CreateDirectory($temporaryDirectory)
    Set-Acl -LiteralPath $temporaryDirectory -AclObject $directorySecurity
    foreach ($entry in $archive.Entries) {
        $relativePath = $entry.FullName.Replace('/', [IO.Path]::DirectorySeparatorChar)
        $outputPath = [IO.Path]::GetFullPath((Join-Path $temporaryDirectory $relativePath))
        $rootPrefix = $temporaryDirectory.TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
        if (-not $outputPath.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw 'Backup contains a path outside the restore directory.'
        }
        $null = [IO.Directory]::CreateDirectory((Split-Path -Parent $outputPath))
        $source = $entry.Open()
        $target = [IO.File]::Open($outputPath, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
        try { $source.CopyTo($target); $target.Flush($true) }
        finally { $source.Dispose(); $target.Dispose() }
        if ((Get-Item -LiteralPath $outputPath).Length -ne $entry.Length) {
            throw 'An extracted backup entry failed its length check.'
        }
    }

    [IO.Directory]::Move($temporaryDirectory, $destinationPath)
    $createdDestination = $true
    'Signing identities restored to a new directory with user+SYSTEM-only ACLs: ' + $destinationPath
    'The three recovery passphrases are plaintext files inside that ACL-protected directory; protect them before copying keys into .secrets.'
}
finally {
    if ($archive) { $archive.Dispose() }
    if ($archiveMemory) { $archiveMemory.Dispose() }
    if ($aes) { $aes.Dispose() }
    if ($securePhrase) { $securePhrase.Dispose() }
    foreach ($bytes in @($magic, $backupBytes, $associatedData, $salt, $nonce, $tag, $ciphertext, $phraseBytes, $key, $plainBytes)) {
        if ($bytes) { [Array]::Clear($bytes, 0, $bytes.Length) }
    }
    if ($phraseCharacters) { [Array]::Clear($phraseCharacters, 0, $phraseCharacters.Length) }
    if (-not $createdDestination -and $temporaryDirectory -and (Test-Path -LiteralPath $temporaryDirectory -PathType Container)) {
        $resolvedTemp = [IO.Path]::GetFullPath($temporaryDirectory)
        $resolvedParent = [IO.Path]::GetFullPath($parent).TrimEnd([IO.Path]::DirectorySeparatorChar) + [IO.Path]::DirectorySeparatorChar
        if ($resolvedTemp.StartsWith($resolvedParent, [StringComparison]::OrdinalIgnoreCase) -and
            (Split-Path -Leaf $resolvedTemp) -match '^\.ytr-restore-[0-9a-f]{32}$') {
            Remove-Item -LiteralPath $resolvedTemp -Recurse -Force
        }
    }
}

