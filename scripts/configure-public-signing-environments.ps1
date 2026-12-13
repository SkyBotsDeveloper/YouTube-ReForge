[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge',
    [switch] $ConfirmBranchOnlyInUi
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
        $reviewRules = @($existing.protection_rules | Where-Object { $_.type -ceq 'required_reviewers' })
        $existingReviewers = if ($reviewRules.Count -eq 1) { @($reviewRules[0].reviewers) } else { @() }
        $existingPolicy = $existing.deployment_branch_policy
        $policiesText = & $gh.Source api "repos/$Repository/environments/$environmentName/deployment-branch-policies"
        if ($LASTEXITCODE -ne 0) { throw "Could not verify branch policy for existing environment $environmentName." }
        $policies = @(($policiesText | ConvertFrom-Json).branch_policies)
        if ($existing.can_admins_bypass -ne $false) {
            throw "Environment $environmentName still allows administrator bypass. Disable that option in Settings > Environments before provisioning signing secrets."
        }
        if ($reviewRules.Count -ne 1 -or $existingReviewers.Count -ne 1 -or
            $existingReviewers[0].type -cne 'User' -or
            $existingReviewers[0].reviewer.id -ne $reviewerId -or
            $reviewRules[0].prevent_self_review -ne $false) {
            throw "Environment $environmentName must require only the authenticated owner, with prevent_self_review=false. It was left unchanged."
        }
        if ($existingPolicy.custom_branch_policies -ne $true -or $existingPolicy.protected_branches -ne $false -or
            $policies.Count -ne 1 -or $policies[0].name -cne 'main') {
            throw "Environment $environmentName must allow exactly one selected policy named main. It was left unchanged."
        }
        $typeProperty = $policies[0].PSObject.Properties['type']
        if ($typeProperty -and $policies[0].type -cne 'branch') {
            throw "Environment $environmentName main policy is tag-scoped. It was left unchanged."
        }
        if (-not $typeProperty -and -not $ConfirmBranchOnlyInUi) {
            throw "GitHub omitted the branch/tag type for $environmentName. Verify Ref type=Branch and no Tag rules in Settings, then rerun with -ConfirmBranchOnlyInUi."
        }
        Write-Output "Environment $environmentName passed the API-visible checks and was left unchanged."
        continue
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
        if ($policies.Count -ne 0) { throw "Environment $environmentName already has an unexpected deployment policy; it was left unchanged." }
        $branchPayload = @{ name = 'main'; type = 'branch' } | ConvertTo-Json -Compress
        $branchPayload | & $gh.Source api --method POST "repos/$Repository/environments/$environmentName/deployment-branch-policies" --input - --jq .name
        if ($LASTEXITCODE -ne 0) { throw "Failed to restrict $environmentName to main." }
    }

    $verifyText = & $gh.Source api "repos/$Repository/environments/$environmentName"
    if ($LASTEXITCODE -ne 0) { throw "Could not verify the new environment $environmentName." }
    $verified = $verifyText | ConvertFrom-Json
    if ($verified.can_admins_bypass -ne $false) {
        throw "Environment $environmentName was created, but GitHub's default administrator bypass must be disabled in Settings > Environments before signing secrets can be provisioned."
    }
}

Write-Output 'Both signing environments passed the API-visible owner, branch-policy, and administrator-bypass checks.'
Write-Output 'No signing secrets were migrated by this script.'

