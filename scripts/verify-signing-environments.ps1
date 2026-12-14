[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge',
    [switch] $ConfirmBranchOnlyInUi
)

$ErrorActionPreference = 'Stop'
if ($Repository -cne 'SkyBotsDeveloper/YouTube-ReForge') {
    throw 'This read-only audit is locked to the public YouTube ReForge repository.'
}
$gh = Get-Command gh -ErrorAction Stop

$login = (& $gh.Source api user --jq .login).Trim()
if ($LASTEXITCODE -ne 0 -or $login -cne 'SkyBotsDeveloper') {
    throw 'Authenticate gh as SkyBotsDeveloper before auditing signing environments.'
}
$repoText = & $gh.Source api "repos/$Repository" --jq '{full_name,visibility,permissions}'
if ($LASTEXITCODE -ne 0) { throw 'Could not read repository metadata.' }
$repo = $repoText | ConvertFrom-Json
if ($repo.full_name -cne $Repository -or $repo.visibility -cne 'public' -or -not $repo.permissions.admin) {
    throw 'Expected owner-admin access to the public source repository.'
}

$names = @('reforge-patch-signing', 'reforge-release-signing')
$allText = & $gh.Source api "repos/$Repository/environments?per_page=100"
if ($LASTEXITCODE -ne 0) { throw 'Could not list repository environments.' }
$all = $allText | ConvertFrom-Json
foreach ($name in $names) {
    if (-not (@($all.environments | ForEach-Object { $_.name }) -ccontains $name)) {
        throw "Required signing environment $name is missing."
    }
    $envText = & $gh.Source api "repos/$Repository/environments/$name"
    if ($LASTEXITCODE -ne 0) { throw "Could not read environment $name." }
    $env = $envText | ConvertFrom-Json

    $reviewRules = @($env.protection_rules | Where-Object { $_.type -ceq 'required_reviewers' })
    if ($reviewRules.Count -ne 1) { throw "$name must have exactly one required-reviewer rule." }
    $reviewers = @($reviewRules[0].reviewers)
    if ($reviewers.Count -ne 1 -or $reviewers[0].type -cne 'User' -or
        $reviewers[0].reviewer.login -cne 'SkyBotsDeveloper') {
        throw "$name must require only the SkyBotsDeveloper owner as reviewer."
    }
    if ($reviewRules[0].prevent_self_review -ne $false) {
        throw "$name must keep prevent_self_review=false for the single-owner approval process."
    }
    if ($env.can_admins_bypass -ne $false) {
        throw "$name still allows administrator bypass. Disable that option in Settings > Environments before proceeding."
    }
    if ($env.deployment_branch_policy.custom_branch_policies -ne $true -or
        $env.deployment_branch_policy.protected_branches -ne $false) {
        throw "$name must use an explicit selected-branch policy."
    }

    $policyText = & $gh.Source api "repos/$Repository/environments/$name/deployment-branch-policies?per_page=100"
    if ($LASTEXITCODE -ne 0) { throw "Could not read deployment policies for $name." }
    $policyResponse = $policyText | ConvertFrom-Json
    $policies = @($policyResponse.branch_policies)
    if ($policyResponse.total_count -ne 1 -or $policies.Count -ne 1 -or $policies[0].name -cne 'main') {
        throw "$name must have exactly one deployment policy named main; remove extra branch or tag policies only after reviewing them."
    }

    $typeProperty = $policies[0].PSObject.Properties['type']
    if ($typeProperty) {
        if ($policies[0].type -cne 'branch') { throw "$name's main policy is not branch-only." }
        Write-Output "${name}: owner reviewer and single branch:main policy verified; administrator bypass disabled."
    }
    elseif ($ConfirmBranchOnlyInUi) {
        Write-Output "${name}: API verified one main policy; owner confirmed its Ref type is Branch in repository Settings."
    }
    else {
        throw "$name has one main policy, but this GitHub API response omits its branch/tag type. Verify Ref type=Branch and no Tag rules in Settings > Environments, then rerun with -ConfirmBranchOnlyInUi."
    }
}

Write-Output 'Both signing environments passed the read-only protection audit. No secrets were read or changed.'

