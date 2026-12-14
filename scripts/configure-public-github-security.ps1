[CmdletBinding()]
param(
    [string] $Repository = 'SkyBotsDeveloper/YouTube-ReForge',
    [Parameter(Mandatory)]
    [ValidateNotNullOrEmpty()]
    [string] $RequiredStatusCheck,
    [ValidateRange(0, 6)]
    [int] $RequiredApprovingReviews = 0
)

$ErrorActionPreference = 'Stop'
if ($Repository -cne 'SkyBotsDeveloper/YouTube-ReForge') {
    throw 'This helper is locked to the public YouTube ReForge source repository.'
}
$gh = Get-Command gh -ErrorAction Stop

$login = (& $gh.Source api user --jq .login 2>$null | Out-String).Trim()
if ($LASTEXITCODE -ne 0 -or $login -cne 'SkyBotsDeveloper') {
    throw 'Authenticate gh as SkyBotsDeveloper before changing repository security settings.'
}
$repoInfo = (& $gh.Source api "repos/$Repository" --jq '{full_name,visibility,permissions}' 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $repoInfo.full_name -cne $Repository -or
        $repoInfo.visibility -cne 'public' -or -not $repoInfo.permissions.admin) {
    throw 'The source repository identity, visibility, or administrator access did not verify.'
}

# Minimize workflow token permissions and prevent Actions from approving PRs.
$workflowPayload = @{ default_workflow_permissions = 'read'; can_approve_pull_request_reviews = $false } |
    ConvertTo-Json -Compress
$workflowPayload | & $gh.Source api --method PUT "repos/$Repository/actions/permissions/workflow" --input - --silent
if ($LASTEXITCODE -ne 0) { throw 'Could not set repository workflow token permissions.' }

# Restrict actions to GitHub-owned actions plus this repository's pinned Sigstore verifier.
$actionsPayload = @{ enabled = $true; allowed_actions = 'selected' } | ConvertTo-Json -Compress
$actionsPayload | & $gh.Source api --method PUT "repos/$Repository/actions/permissions" --input - --silent
if ($LASTEXITCODE -ne 0) { throw 'Could not restrict repository Actions usage to an explicit allowlist.' }
$selectedPayload = @{
    github_owned_allowed = $true
    verified_allowed = $false
    patterns_allowed = @('sigstore/cosign-installer@*')
} | ConvertTo-Json -Depth 4 -Compress
$selectedPayload | & $gh.Source api --method PUT "repos/$Repository/actions/permissions/selected-actions" --input - --silent
if ($LASTEXITCODE -ne 0) { throw 'Could not set the reviewed GitHub/Sigstore Actions allowlist.' }

# Create an active main-only ruleset. Refuse to overwrite a same-name ruleset that
# already exists with different terms; an owner can inspect it before retrying.
$rulesetName = 'reforge-main-pr-guard'
$existing = (& $gh.Source api "repos/$Repository/rulesets?includes_parents=false" 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0) { throw 'Could not inspect current repository rulesets; no ruleset was changed.' }
$sameName = @($existing | Where-Object { $_.name -ceq $rulesetName })
if ($sameName.Count -gt 0) {
    throw "Ruleset $rulesetName already exists. It was not changed; inspect its rules and branch conditions before retrying."
}
$ruleset = @{
    name = $rulesetName
    target = 'branch'
    enforcement = 'active'
    bypass_actors = @()
    conditions = @{ ref_name = @{ include = @('refs/heads/main'); exclude = @() } }
    rules = @(
        @{ type = 'pull_request'; parameters = @{
            required_approving_review_count = $RequiredApprovingReviews
            dismiss_stale_reviews_on_push = $true
            require_code_owner_review = $false
            require_last_push_approval = $false
            required_review_thread_resolution = $true
        } },
        @{ type = 'required_status_checks'; parameters = @{
            strict_required_status_checks_policy = $true
            do_not_enforce_on_create = $false
            required_status_checks = @(@{ context = $RequiredStatusCheck })
        } },
        @{ type = 'non_fast_forward' },
        @{ type = 'deletion' }
    )
}
$rulesetPayload = $ruleset | ConvertTo-Json -Depth 10 -Compress
$created = $rulesetPayload | & $gh.Source api --method POST "repos/$Repository/rulesets" --input - 2>$null
if ($LASTEXITCODE -ne 0) { throw 'GitHub rejected ruleset creation; no existing rule was overwritten.' }
$createdRule = $created | ConvertFrom-Json
if (-not $createdRule.id -or $createdRule.name -cne $rulesetName -or $createdRule.enforcement -cne 'active') {
    throw 'Created ruleset did not return the expected active identity.'
}

# Read back all three settings so partial API failures cannot be reported as success.
$actualWorkflow = (& $gh.Source api "repos/$Repository/actions/permissions/workflow" 2>$null | Out-String | ConvertFrom-Json)
$actualActions = (& $gh.Source api "repos/$Repository/actions/permissions" 2>$null | Out-String | ConvertFrom-Json)
$actualSelected = (& $gh.Source api "repos/$Repository/actions/permissions/selected-actions" 2>$null | Out-String | ConvertFrom-Json)
$actualRuleset = (& $gh.Source api "repos/$Repository/rulesets/$($createdRule.id)" 2>$null | Out-String | ConvertFrom-Json)
if ($LASTEXITCODE -ne 0 -or $actualWorkflow.default_workflow_permissions -cne 'read' -or
        $actualWorkflow.can_approve_pull_request_reviews -ne $false -or
        $actualActions.allowed_actions -cne 'selected' -or
        $actualSelected.github_owned_allowed -ne $true -or
        $actualSelected.verified_allowed -ne $false -or
        @($actualSelected.patterns_allowed) -cnotcontains 'sigstore/cosign-installer@*' -or
        $actualRuleset.enforcement -cne 'active') {
    throw 'GitHub read-back did not match the requested least-privilege settings.'
}
Write-Output 'Actions is limited to read-only workflow tokens, no PR approval, GitHub-owned actions, and the pinned Sigstore action.'
Write-Output "The active main-only ruleset requires $RequiredApprovingReviews PR approval(s), the requested CI check, conversation resolution, and blocks force-push/delete."
Write-Output 'Review the owner approval gate before configuring signing Environment secrets.'

