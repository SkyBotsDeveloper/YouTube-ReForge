[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge',
    [switch] $PermitLegacyRepositorySecrets,
    [switch] $ConfirmBranchOnlyInUi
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
$repositoryInfo = (& $gh.Source api repos/$Repository --jq '{full_name,visibility,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $repositoryInfo.full_name -ne $Repository -or
    $repositoryInfo.visibility -ne 'public' -or -not $repositoryInfo.permissions.admin) {
    throw 'The active account lacks verified admin access to the public source repository; no secrets were changed.'
}

$environmentAudit = Join-Path $PSScriptRoot 'verify-signing-environments.ps1'
$auditArguments = @('-Repository', $Repository)
if ($ConfirmBranchOnlyInUi) { $auditArguments += '-ConfirmBranchOnlyInUi' }
& $environmentAudit @auditArguments | Out-Null
if ($LASTEXITCODE -ne 0) { throw 'Signing environment audit failed; no secrets were changed.' }

$environmentName = 'reforge-patch-signing'
$environmentText = & $gh.Source api "repos/$Repository/environments/$environmentName" 2>$null
if ($LASTEXITCODE -ne 0) { throw "The protected environment $environmentName is missing; configure it before sending signing material." }
$environment = $environmentText | ConvertFrom-Json

$names = @('REFORGE_RVP_PGP_PRIVATE_KEY', 'REFORGE_RVP_PGP_PASSPHRASE')
$existingRepoSecrets = (& $gh.Source secret list --repo $Repository 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository-scoped secret names; refusing to continue.' }
$existingEnvironmentSecrets = (& $gh.Source secret list --repo $Repository --env $environmentName 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect environment-scoped secret names; refusing to continue.' }
foreach ($name in $names) {
    if ($existingEnvironmentSecrets -match "(?m)^\s*$([regex]::Escape($name))\s") {
        throw "Environment secret $name already exists. It was not overwritten."
    }
    if ($existingRepoSecrets -match "(?m)^\s*$([regex]::Escape($name))\s" -and -not $PermitLegacyRepositorySecrets) {
        throw "Repository-scoped secret $name already exists. Confirm it is the same persistent v2 identity, then rerun with -PermitLegacyRepositorySecrets; no values were read or changed."
    }
}

$existingVariablesText = (& $gh.Source variable list --repo $Repository --json name,value 2>$null | Out-String)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect repository variable names and public values.' }
$existingVariables = @($existingVariablesText | ConvertFrom-Json)
$existingFingerprintVariables = @($existingVariables | Where-Object { $_.name -ceq 'REFORGE_RVP_SIGNING_FINGERPRINT' })
if ($existingFingerprintVariables.Count -gt 1) { throw 'Multiple PGP fingerprint variables were returned; nothing was changed.' }
$setFingerprintVariable = $existingFingerprintVariables.Count -eq 0
if (-not $setFingerprintVariable -and $existingFingerprintVariables[0].value -cne $fingerprint) {
    throw 'Existing repository PGP fingerprint differs from the local persistent v2 identity; nothing was changed.'
}

Add-Type -AssemblyName System.Security
$cipher = [IO.File]::ReadAllBytes($passphrasePath)
$passphraseBytes = $null
$privateKeyBytes = $null
try {
    $passphraseBytes = [Security.Cryptography.ProtectedData]::Unprotect(
        $cipher, $null, [Security.Cryptography.DataProtectionScope]::CurrentUser
    )
    $passphraseValid = $passphraseBytes.Length -eq 64
    if ($passphraseValid) {
        foreach ($byte in $passphraseBytes) {
            if (($byte -lt 48 -or $byte -gt 57) -and ($byte -lt 65 -or $byte -gt 70) -and ($byte -lt 97 -or $byte -gt 102)) {
                $passphraseValid = $false
                break
            }
        }
    }
    if (-not $passphraseValid) {
        throw 'The decrypted PGP signing passphrase does not match the existing v2 format; no signing material was sent.'
    }

    $gpgCommand = Get-Command gpg -ErrorAction SilentlyContinue
    $gpgPath = if ($gpgCommand) { $gpgCommand.Source } else { Join-Path $env:ProgramFiles 'Git\usr\bin\gpg.exe' }
    if (-not (Test-Path -LiteralPath $gpgPath -PathType Leaf)) {
        throw 'GnuPG is required to verify the local private-key fingerprint; no signing material was sent.'
    }
    $keyRecords = @(& $gpgPath --no-options --batch --with-colons --import-options show-only --dry-run --import $privateKeyPath 2>$null)
    if ($LASTEXITCODE -ne 0) { throw 'GnuPG could not inspect the local private key in read-only mode; no signing material was sent.' }
    $keyFingerprints = @($keyRecords | Where-Object { $_ -match '^fpr:' } |
        ForEach-Object { ($_ -split ':')[9].ToUpperInvariant() })
    if ($fingerprint -notin $keyFingerprints) {
        throw 'The local private key does not match the saved PGP v2 fingerprint; no signing material was sent.'
    }
    $privateKeyBytes = [IO.File]::ReadAllBytes($privateKeyPath)

    Invoke-GhInput -Arguments @('secret', 'set', 'REFORGE_RVP_PGP_PRIVATE_KEY', '--repo', $Repository, '--env', $environmentName) -InputBytes $privateKeyBytes
    # Store only the 64 hex characters. The cloud workflow appends the CR used by this
    # Windows-generated GPG key when creating its Linux --passphrase-file.
    Invoke-GhInput -Arguments @('secret', 'set', 'REFORGE_RVP_PGP_PASSPHRASE', '--repo', $Repository, '--env', $environmentName) -InputBytes $passphraseBytes
    $verifiedEnvironmentSecrets = (& $gh.Source secret list --repo $Repository --env $environmentName 2>$null | Out-String)
    if ($LASTEXITCODE -ne 0 -or @($names | Where-Object { $verifiedEnvironmentSecrets -notmatch "(?m)^\s*$([regex]::Escape($_))\s" }).Count -ne 0) {
        throw 'Environment-scoped signing secrets could not be read back by name; repository-scoped copies were left untouched.'
    }
    if ($setFingerprintVariable) {
        & $gh.Source variable set REFORGE_RVP_SIGNING_FINGERPRINT --body $fingerprint --repo $Repository
        if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI failed to store the public PGP fingerprint variable.' }
    }
    $verifiedVariables = @((& $gh.Source variable list --repo $Repository --json name,value 2>$null | Out-String) | ConvertFrom-Json)
    if ($LASTEXITCODE -ne 0 -or @($verifiedVariables | Where-Object {
        $_.name -ceq 'REFORGE_RVP_SIGNING_FINGERPRINT' -and $_.value -ceq $fingerprint
    }).Count -ne 1) {
        throw 'Public PGP fingerprint variable could not be verified; environment secrets remain staged and repository secrets remain unchanged.'
    }
    'Configured the PGP key and passphrase in the reviewer-gated patch-signing environment plus the public fingerprint. Secret contents were not printed.'
    if ($PermitLegacyRepositorySecrets -and $existingRepoSecrets) {
        'Prior repository-scoped secret copies were left unchanged. After verifying the environment-scoped signed-bundle workflow, remove only the named legacy repository-scoped copies.'
    }
}
finally {
    if ($cipher) { [Array]::Clear($cipher, 0, $cipher.Length) }
    if ($passphraseBytes) { [Array]::Clear($passphraseBytes, 0, $passphraseBytes.Length) }
    if ($privateKeyBytes) { [Array]::Clear($privateKeyBytes, 0, $privateKeyBytes.Length) }
}

