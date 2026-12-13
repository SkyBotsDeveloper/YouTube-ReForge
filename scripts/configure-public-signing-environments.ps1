[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge'
)

$ErrorActionPreference = 'Stop'
if ($Repository -cne 'SkyBotsDeveloper/YouTube-ReForge') {
    throw 'This helper is locked to the public YouTube ReForge source repository.'
}
$gh = Get-Command gh -ErrorAction Stop

$login = (& $gh.Source api user --jq .login).Trim()
if ($LASTEXITCODE -ne 0 -or $login -cne 'SkyBotsDeveloper') {
    throw 'Authenticate gh as SkyBotsDeveloper before configuring signing environments.'
}
$userIdText = (& $gh.Source api user --jq .id).Trim()
if ($LASTEXITCODE -ne 0 -or $userIdText -notmatch '^[1-9][0-9]{0,14}$') {
    throw 'GitHub did not return a valid authenticated reviewer ID.'
}
$repositoryInfoText = & $gh.Source api "repos/$Repository"
if ($LASTEXITCODE -ne 0) { throw 'Could not read the source repository; no environment was changed.' }
$repositoryInfo = $repositoryInfoText | ConvertFrom-Json
if ($repositoryInfo.visibility -ne 'public' -or -not $repositoryInfo.permissions.admin) {
    throw 'Expected an admin session for the public source repository.'
}

$reviewerId = [long] $userIdText
$environmentNames = @('reforge-patch-signing', 'reforge-release-signing')
$environmentListText = & $gh.Source api "repos/$Repository/environments?per_page=100"
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect existing signing environments; no environment was changed.' }
$environmentList = $environmentListText | ConvertFrom-Json
$existingNames = @($environmentList.environments | ForEach-Object { $_.name })
foreach ($environmentName in $environmentNames) {
    if ($existingNames -ccontains $environmentName) {
        $existingText = & $gh.Source api "repos/$Repository/environments/$environmentName"
        if ($LASTEXITCODE -ne 0) { throw "Could not inspect existing environment $environmentName; it was not changed." }
        $existing = $existingText | ConvertFrom-Json
        $existingReviewers = @($existing.protection_rules | Where-Object { $_.type -eq 'required_reviewers' } |
            ForEach-Object { $_.reviewers } | ForEach-Object { $_.reviewer.id })
        $existingPolicy = $existing.deployment_branch_policy
        $policiesText = & $gh.Source api "repos/$Repository/environments/$environmentName/deployment-branch-policies"
        if ($LASTEXITCODE -ne 0) { throw "Could not verify branch policy for existing environment $environmentName." }
        $policies = @(($policiesText | ConvertFrom-Json).branch_policies)
        if (($existingReviewers -contains $reviewerId) -and
                ($existingPolicy.custom_branch_policies -eq $true) -and
                ($policies.name -ccontains 'main')) {
            Write-Output "Environment $environmentName already has the expected reviewer and main-only policy; left unchanged."
            continue
        }
        throw "Environment $environmentName already exists with different protection. It was left unchanged; review it manually before running sign workflows."
    }

    $payload = @{
        wait_timer = 0
        prevent_self_review = $false
        reviewers = @(@{ type = 'User'; id = $reviewerId })
        deployment_branch_policy = @{
            protected_branches = $false
            custom_branch_policies = $true
        }
    } | ConvertTo-Json -Depth 5 -Compress

    $payload | & $gh.Source api --method PUT "repos/$Repository/environments/$environmentName" --input - --jq .name
    if ($LASTEXITCODE -ne 0) { throw "Failed to configure environment $environmentName." }

    $policiesText = & $gh.Source api "repos/$Repository/environments/$environmentName/deployment-branch-policies"
    if ($LASTEXITCODE -ne 0) { throw "Could not verify branch policy for $environmentName." }
    $policies = @(($policiesText | ConvertFrom-Json).branch_policies)
    if (-not ($policies | Where-Object { $_.name -ceq 'main' })) {
        $branchPayload = @{ name = 'main' } | ConvertTo-Json -Compress
        $branchPayload | & $gh.Source api --method POST "repos/$Repository/environments/$environmentName/deployment-branch-policies" --input - --jq .name
        if ($LASTEXITCODE -ne 0) { throw "Failed to restrict $environmentName to main." }
    }
}

Write-Output 'Configured both signing environments with the authenticated owner as the required reviewer and main-only deployment policy.'
Write-Output 'Move the existing release/signing secrets to the matching environment secret stores before running a signing workflow.'
