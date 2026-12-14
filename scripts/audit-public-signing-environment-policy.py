#!/usr/bin/env python3
"""Read-only audit of public signing-environment protection metadata."""

from __future__ import annotations

import json
import urllib.error
import urllib.parse
import urllib.request
from typing import Any

REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge"
ENVIRONMENTS = ("reforge-patch-signing", "reforge-release-signing")
API_ROOT = f"https://api.github.com/repos/{REPOSITORY}/environments"


def validate(environment: dict[str, Any], policies: dict[str, Any]) -> tuple[list[str], bool]:
    errors: list[str] = []
    rules = [rule for rule in environment.get("protection_rules", []) if rule.get("type") == "required_reviewers"]
    if len(rules) != 1:
        errors.append("required reviewer rule count")
    else:
        reviewers = rules[0].get("reviewers", [])
        if len(reviewers) != 1:
            errors.append("reviewer count")
        elif reviewers[0].get("type") != "User" or reviewers[0].get("reviewer", {}).get("login") != "SkyBotsDeveloper":
            errors.append("reviewer identity")
        if rules[0].get("prevent_self_review") is not False:
            errors.append("single-owner self-approval setting")

    if environment.get("can_admins_bypass") is not False:
        errors.append("administrator bypass")
    deployment = environment.get("deployment_branch_policy") or {}
    if deployment.get("custom_branch_policies") is not True or deployment.get("protected_branches") is not False:
        errors.append("selected deployment branch policy")

    entries = policies.get("branch_policies", [])
    if policies.get("total_count") != 1 or len(entries) != 1 or entries[0].get("name") != "main":
        errors.append("exactly one main deployment rule")
    type_known = bool(entries and "type" in entries[0])
    if type_known and entries[0].get("type") != "branch":
        errors.append("branch versus tag rule type")
    return errors, type_known


def fetch_json(url: str) -> dict[str, Any]:
    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "User-Agent": "YouTube-ReForge-read-only-environment-audit",
            "X-GitHub-Api-Version": "2026-03-10",
        },
    )
    try:
        with urllib.request.urlopen(request, timeout=15) as response:
            if response.status != 200:
                raise RuntimeError("GitHub environment audit endpoint returned a non-success status.")
            data = response.read(1_048_577)
            if len(data) > 1_048_576:
                raise RuntimeError("GitHub environment audit response exceeded its size limit.")
            parsed = json.loads(data)
            if not isinstance(parsed, dict):
                raise RuntimeError("GitHub environment audit response was not an object.")
            return parsed
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        raise RuntimeError("GitHub environment settings could not be read.") from exc


def self_test() -> None:
    environment = {
        "can_admins_bypass": False,
        "protection_rules": [
            {
                "type": "required_reviewers",
                "prevent_self_review": False,
                "reviewers": [{"type": "User", "reviewer": {"login": "SkyBotsDeveloper"}}],
            }
        ],
        "deployment_branch_policy": {"protected_branches": False, "custom_branch_policies": True},
    }
    policies = {"total_count": 1, "branch_policies": [{"name": "main", "type": "branch"}]}
    errors, type_known = validate(environment, policies)
    assert not errors and type_known
    bad = dict(environment, can_admins_bypass=True)
    errors, _ = validate(bad, policies)
    assert "administrator bypass" in errors
    errors, _ = validate(environment, {"total_count": 2, "branch_policies": [{"name": "main"}, {"name": "release/*"}]})
    assert "exactly one main deployment rule" in errors
    errors, _ = validate(environment, {"total_count": 1, "branch_policies": [{"name": "main", "type": "tag"}]})
    assert "branch versus tag rule type" in errors


def main() -> int:
    import sys

    if len(sys.argv) == 2 and sys.argv[1] == "--self-test":
        self_test()
        print("Environment-policy validator self-test passed.")
        return 0
    errors: list[str] = []
    unknown_types: list[str] = []
    for name in ENVIRONMENTS:
        encoded = urllib.parse.quote(name, safe="")
        environment = fetch_json(f"{API_ROOT}/{encoded}")
        policies = fetch_json(f"{API_ROOT}/{encoded}/deployment-branch-policies?per_page=100")
        problems, type_known = validate(environment, policies)
        if problems:
            errors.append(f"{name}: protection policy check failed ({', '.join(problems)}).")
        if not type_known:
            unknown_types.append(name)
    if unknown_types:
        print("Environment API checks passed; branch-versus-tag type must be verified in Settings UI: " + ", ".join(unknown_types))
    if errors:
        raise SystemExit("\n".join(errors))
    if not unknown_types:
        print("Both signing environments passed the read-only protection policy audit.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

