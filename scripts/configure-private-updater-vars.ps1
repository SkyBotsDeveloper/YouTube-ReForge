[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidatePattern('^(Iv1\.[A-Za-z0-9]{8,128}|Iv23[A-Za-z0-9]{8,128})$')]
    [string] $GitHubAppClientId
)

$ErrorActionPreference = 'Stop'
$sourceRepository = 'SkyBotsDeveloper/YouTube-ReForge'
$deliveryRepository = 'SkyBotsDeveloper/YouTube-ReForge-Private-Releases'
$expectedRepositoryId = '1494841928'
$gh = Get-Command gh -ErrorAction Stop

$login = (& $gh.Source api user --jq .login 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $login -cne 'SkyBotsDeveloper') {
    throw 'Authenticate gh as SkyBotsDeveloper before configuring updater variables.'
}
$sourceInfo = (& $gh.Source api "repos/$sourceRepository" --jq '{full_name,visibility,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $sourceInfo.full_name -cne $sourceRepository -or
        $sourceInfo.visibility -cne 'public' -or -not $sourceInfo.permissions.admin) {
    throw 'The active account must be an administrator of the public source repository.'
}
$deliveryInfo = (& $gh.Source api "repos/$deliveryRepository" --jq '{id,full_name,visibility,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $deliveryInfo.full_name -cne $deliveryRepository -or
        [string]$deliveryInfo.id -cne $expectedRepositoryId -or
        $deliveryInfo.visibility -cne 'private' -or -not $deliveryInfo.permissions.admin) {
    throw 'The delivery repository identity, private visibility, or admin access did not match the verified target.'
}

$existing = (& $gh.Source variable list --repo $sourceRepository --json name,value 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect existing Actions variable names and values; nothing was changed.' }
$expected = @{
    REFORGE_GITHUB_APP_CLIENT_ID = $GitHubAppClientId
    REFORGE_PRIVATE_RELEASE_REPOSITORY_ID = $expectedRepositoryId
}
foreach ($name in $expected.Keys) {
    $current = @($existing | Where-Object { $_.name -ceq $name })
    if ($current.Count -gt 0 -and $current[0].value -cne $expected[$name]) {
        throw "Actions variable $name already has a different value. It was not overwritten."
    }
}
foreach ($name in $expected.Keys) {
    if (@($existing | Where-Object { $_.name -ceq $name }).Count -eq 0) {
        & $gh.Source variable set $name --body $expected[$name] --repo $sourceRepository
        if ($LASTEXITCODE -ne 0) { throw "Could not create Actions variable $name." }
    }
}
$verified = (& $gh.Source variable list --repo $sourceRepository --json name,value 2>$null | Out-String | ConvertFrom-Json)
foreach ($name in $expected.Keys) {
    $entry = @($verified | Where-Object { $_.name -ceq $name })
    if ($entry.Count -ne 1 -or $entry[0].value -cne $expected[$name]) {
        throw "Actions variable $name did not verify after configuration."
    }
}
Write-Output 'Verified the two non-secret updater variables on the public source repository.'
Write-Output 'No token, client secret, key, or private asset was stored.'

