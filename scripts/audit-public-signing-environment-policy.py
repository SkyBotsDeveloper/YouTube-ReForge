#!/usr/bin/env python3
"""Read-only audit of public signing-environment protection metadata."""

from __future__ import annotations

import json
import math
import os
import time
from email.utils import parsedate_to_datetime
import urllib.error
import urllib.parse
import urllib.request
from typing import Any, Callable

REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge"
ENVIRONMENTS = ("reforge-patch-signing", "reforge-release-signing")
API_ROOT = f"https://api.github.com/repos/{REPOSITORY}/environments"
MAX_RATE_LIMIT_RETRY_SECONDS = 120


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


def _rate_limit_delay(error: urllib.error.HTTPError, now: Callable[[], float]) -> int | None:
    retry_after = error.headers.get("Retry-After") if error.headers else None
    if retry_after is not None:
        try:
            return max(0, math.ceil(float(retry_after)))
        except ValueError:
            try:
                return max(0, math.ceil(parsedate_to_datetime(retry_after).timestamp() - now()))
            except (TypeError, ValueError, OverflowError):
                return None
    reset = error.headers.get("X-RateLimit-Reset") if error.headers else None
    if reset is None:
        return None
    try:
        return max(0, math.ceil(float(reset) - now()) + 1)
    except ValueError:
        return None


def fetch_json(
    url: str,
    *,
    token: str | None = None,
    opener: Callable[..., Any] | None = None,
    sleeper: Callable[[float], None] | None = None,
    now: Callable[[], float] | None = None,
) -> dict[str, Any]:
    opener = opener or urllib.request.urlopen
    sleeper = sleeper or time.sleep
    now = now or time.time
    headers = {
            "Accept": "application/vnd.github+json",
            "User-Agent": "YouTube-ReForge-read-only-environment-audit",
            "X-GitHub-Api-Version": "2026-03-10",
    }
    if token:
        if not token.isascii() or any(character.isspace() for character in token):
            raise RuntimeError("GitHub environment audit token had an invalid format.")
        headers["Authorization"] = f"Bearer {token}"
    request = urllib.request.Request(url, headers=headers)
    for attempt in range(2):
        try:
            with opener(request, timeout=15) as response:
                if response.status != 200:
                    raise RuntimeError("GitHub environment audit endpoint returned a non-success status.")
                data = response.read(1_048_577)
                if len(data) > 1_048_576:
                    raise RuntimeError("GitHub environment audit response exceeded its size limit.")
                parsed = json.loads(data)
                if not isinstance(parsed, dict):
                    raise RuntimeError("GitHub environment audit response was not an object.")
                return parsed
        except urllib.error.HTTPError as exc:
            if exc.code not in (403, 429):
                raise RuntimeError("GitHub environment settings could not be read.") from exc
            delay = _rate_limit_delay(exc, now)
            if attempt != 0 or delay is None or delay > MAX_RATE_LIMIT_RETRY_SECONDS:
                if delay is None:
                    retry_detail = "the response did not provide a usable reset time"
                elif delay > MAX_RATE_LIMIT_RETRY_SECONDS:
                    retry_detail = f"the server asks to wait {delay} seconds"
                else:
                    retry_detail = "the single bounded retry was also rate-limited"
                raise RuntimeError(
                    "GitHub environment audit was rate-limited; the required policy check remains unverified. "
                    f"{retry_detail}; retry only after the server-provided reset time."
                ) from exc
            sleeper(delay)
        except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
            raise RuntimeError("GitHub environment settings could not be read.") from exc
    raise RuntimeError("GitHub environment policy check did not complete.")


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

    class FakeResponse:
        status = 200

        def __enter__(self) -> "FakeResponse":
            return self

        def __exit__(self, *_: object) -> None:
            return None

        def read(self, _limit: int) -> bytes:
            return b'{"ok":true}'

    calls = 0
    delays: list[float] = []

    def rate_limit_then_success(_request: urllib.request.Request, timeout: int) -> FakeResponse:
        nonlocal calls
        assert timeout == 15
        calls += 1
        if calls == 1:
            raise urllib.error.HTTPError(
                "https://api.github.com/test", 403, "rate limit", {"X-RateLimit-Reset": "1030"}, None
            )
        return FakeResponse()

    assert fetch_json(
        "https://api.github.com/test", opener=rate_limit_then_success,
        sleeper=delays.append, now=lambda: 1000.0,
    ) == {"ok": True}
    assert calls == 2 and delays == [31]

    captured_authorization: list[str | None] = []

    def authenticated_success(request: urllib.request.Request, timeout: int) -> FakeResponse:
        assert timeout == 15
        captured_authorization.append(request.get_header("Authorization"))
        return FakeResponse()

    assert fetch_json("https://api.github.com/test", token="fixture-token", opener=authenticated_success) == {"ok": True}
    assert captured_authorization == ["Bearer fixture-token"]

    def rate_limit_too_long(_request: urllib.request.Request, timeout: int) -> FakeResponse:
        assert timeout == 15
        raise urllib.error.HTTPError(
            "https://api.github.com/test", 429, "rate limit", {"Retry-After": "121"}, None
        )

    try:
        fetch_json("https://api.github.com/test", opener=rate_limit_too_long, sleeper=delays.append)
    except RuntimeError as exc:
        assert "rate-limited" in str(exc) and "unverified" in str(exc) and "121 seconds" in str(exc)
    else:
        raise AssertionError("long server-provided reset must fail closed")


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
        token = os.environ.get("GITHUB_TOKEN")
        environment = fetch_json(f"{API_ROOT}/{encoded}", token=token)
        policies = fetch_json(f"{API_ROOT}/{encoded}/deployment-branch-policies?per_page=100", token=token)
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
