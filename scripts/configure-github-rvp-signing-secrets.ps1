[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge'
)

$ErrorActionPreference = 'Stop'
if ($Repository -ne 'SkyBotsDeveloper/YouTube-ReForge') {
    throw 'This provisioning script is locked to SkyBotsDeveloper/YouTube-ReForge.'
}

function Invoke-GhInput {
    param(
        [Parameter(Mandatory)] [string[]] $Arguments,
        [Parameter(Mandatory)] [byte[]] $InputBytes
    )

    $gh = Get-Command gh -ErrorAction Stop
    $start = [System.Diagnostics.ProcessStartInfo]::new()
    $start.FileName = $gh.Source
    $start.UseShellExecute = $false
    $start.RedirectStandardInput = $true
    $start.RedirectStandardOutput = $true
    $start.RedirectStandardError = $true
    foreach ($argument in $Arguments) { $start.ArgumentList.Add($argument) }

    $process = [System.Diagnostics.Process]::new()
    $process.StartInfo = $start
    if (-not $process.Start()) { throw 'Could not start GitHub CLI.' }
    try {
        $process.StandardInput.BaseStream.Write($InputBytes, 0, $InputBytes.Length)
        $process.StandardInput.Close()
        $stdoutTask = $process.StandardOutput.ReadToEndAsync()
        $stderrTask = $process.StandardError.ReadToEndAsync()
        $process.WaitForExit()
        $stdout = $stdoutTask.GetAwaiter().GetResult()
        $stderr = $stderrTask.GetAwaiter().GetResult()
        if ($process.ExitCode -ne 0) {
            throw "GitHub CLI failed while storing a repository secret (exit $($process.ExitCode)). $($stderr.Trim())"
        }
        if ($stdout -match '(?i)error|failed') { throw 'GitHub CLI returned a secret-storage error.' }
    }
    finally {
        $process.Dispose()
    }
}

$repoRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$secretRoot = Join-Path $repoRoot '.secrets'
$fingerprintPath = Join-Path $secretRoot 'revanced-pgp-fingerprint-v2.txt'
$privateKeyPath = Join-Path $secretRoot 'revanced-private-key-v2.asc'
$passphrasePath = Join-Path $secretRoot 'protected\rvp-passphrase-v2.dpapi'

foreach ($path in @($fingerprintPath, $privateKeyPath, $passphrasePath)) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Required local signing file is missing: $path" }
}

$secretAcl = Get-Acl -LiteralPath $secretRoot
if (-not $secretAcl.AreAccessRulesProtected) { throw 'The .secrets directory must have protected ACLs before provisioning.' }
$currentSid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$allowedSids = @($currentSid, 'S-1-5-18')
foreach ($entry in $secretAcl.Access) {
    $entrySid = $entry.IdentityReference.Translate([Security.Principal.SecurityIdentifier]).Value
    if ($entrySid -notin $allowedSids -or $entry.AccessControlType -ne 'Allow') {
        throw 'The .secrets ACL is broader than the current user and SYSTEM; refusing to transmit keys.'
    }
}

$fingerprint = (Get-Content -LiteralPath $fingerprintPath -Raw).Trim().ToUpperInvariant()
if ($fingerprint -notmatch '^[0-9A-F]{40}$') { throw 'The stored PGP fingerprint is not a 40-character OpenPGP fingerprint.' }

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

$existingSecrets = (& $gh.Source secret list --repo $Repository 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository secret names; refusing to overwrite anything.' }
foreach ($name in @('REFORGE_RVP_PGP_PRIVATE_KEY', 'REFORGE_RVP_PGP_PASSPHRASE')) {
    if ($existingSecrets -match "(?m)^\s*$([regex]::Escape($name))\s") {
        throw "Repository secret $name already exists. Remove or review it explicitly before provisioning this signer."
    }
}

$existingVariables = (& $gh.Source variable list --repo $Repository 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository variable names; refusing to overwrite anything.' }
if ($existingVariables -match '(?m)^\s*REFORGE_RVP_SIGNING_FINGERPRINT\s') {
    throw 'Repository variable REFORGE_RVP_SIGNING_FINGERPRINT already exists. Review it explicitly before provisioning this signer.'
}

Add-Type -AssemblyName System.Security
$cipher = [IO.File]::ReadAllBytes($passphrasePath)
$passphraseBytes = $null
$privateKeyBytes = $null
try {
    $passphraseBytes = [Security.Cryptography.ProtectedData]::Unprotect(
        $cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    if ($passphraseBytes.Length -lt 32) { throw 'The decrypted signing passphrase is unexpectedly short.' }
    $privateKeyBytes = [IO.File]::ReadAllBytes($privateKeyPath)

    Invoke-GhInput -Arguments @('secret', 'set', 'REFORGE_RVP_PGP_PRIVATE_KEY', '--repo', $Repository) -InputBytes $privateKeyBytes
    # Store only the 64 hex characters. The cloud workflow appends the CR used by this
    # Windows-generated GPG key when creating its Linux --passphrase-file.
    Invoke-GhInput -Arguments @('secret', 'set', 'REFORGE_RVP_PGP_PASSPHRASE', '--repo', $Repository) -InputBytes $passphraseBytes
    & $gh.Source variable set REFORGE_RVP_SIGNING_FINGERPRINT --body $fingerprint --repo $Repository
    if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI failed to store the public PGP fingerprint variable.' }
    'Configured the protected PGP key and passphrase plus the public fingerprint. Secret contents were not printed.'
}
finally {
    if ($cipher) { [Array]::Clear($cipher, 0, $cipher.Length) }
    if ($passphraseBytes) { [Array]::Clear($passphraseBytes, 0, $passphraseBytes.Length) }
    if ($privateKeyBytes) { [Array]::Clear($privateKeyBytes, 0, $privateKeyBytes.Length) }
}
