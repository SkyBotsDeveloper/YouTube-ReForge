#!/usr/bin/env python3
"""Trusted workflow_run reporter for the protected signing-environment audit.

This helper is intended only for a workflow loaded from the default branch. It
never checks out PR code or downloads PR artifacts. Its short-lived GITHUB_TOKEN
is used only to read environment policy, find PRs for a GitHub-provided commit,
and publish the corresponding required commit status.
"""

from __future__ import annotations

import argparse
import json
import os
import re
import subprocess
import sys
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path
from typing import Any, Callable

REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge"
REPOSITORY_ID = 1492548672
VALIDATION_WORKFLOW_ID = 450731288
DEFAULT_BRANCH = "main"
STATUS_CONTEXT = "reforge-environment-policy"
API_ROOT = f"https://api.github.com/repos/{REPOSITORY}"
SHA_PATTERN = re.compile(r"^[0-9a-f]{40}$")


class ReportError(RuntimeError):
    pass


def _api_json(
    url: str,
    token: str,
    opener: Callable[..., Any] = urllib.request.urlopen,
) -> Any:
    request = urllib.request.Request(
        url,
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {token}",
            "User-Agent": "YouTube-ReForge-trusted-environment-status",
            "X-GitHub-Api-Version": "2026-03-10",
        },
    )
    try:
        with opener(request, timeout=15) as response:
            data = response.read(1_048_577)
            if len(data) > 1_048_576:
                raise ReportError("GitHub response exceeded its safety limit.")
            return json.loads(data)
    except (urllib.error.URLError, TimeoutError, json.JSONDecodeError) as exc:
        raise ReportError("Required GitHub API metadata was unavailable.") from exc


def resolve_pull_requests(event: dict[str, Any], token: str, api_json: Callable[..., Any] = _api_json) -> tuple[str, list[int]]:
    repository = event.get("repository") or {}
    workflow = event.get("workflow_run") or {}
    if repository.get("full_name") != REPOSITORY or repository.get("id") != REPOSITORY_ID:
        raise ReportError("Workflow event repository identity did not match the project.")
    if workflow.get("workflow_id") != VALIDATION_WORKFLOW_ID or workflow.get("event") != "pull_request":
        raise ReportError("Workflow event was not a pull-request validation run.")
    sha = str(workflow.get("head_sha", "")).lower()
    if not SHA_PATTERN.fullmatch(sha):
        raise ReportError("Workflow event did not contain a valid commit identity.")

    url = f"{API_ROOT}/commits/{urllib.parse.quote(sha, safe='')}/pulls?per_page=100"
    pull_requests = api_json(url, token)
    if not isinstance(pull_requests, list) or not pull_requests:
        raise ReportError("No associated pull request was returned for the validated commit.")
    matched: list[int] = []
    for pull_request in pull_requests:
        base = pull_request.get("base") or {}
        base_repository = base.get("repo") or {}
        head = pull_request.get("head") or {}
        if (
            pull_request.get("state") == "open"
            and base.get("ref") == DEFAULT_BRANCH
            and base_repository.get("full_name") == REPOSITORY
            and base_repository.get("id") == REPOSITORY_ID
            and str(head.get("sha", "")).lower() == sha
        ):
            number = pull_request.get("number")
            if isinstance(number, int) and number > 0:
                matched.append(number)
    if not matched:
        raise ReportError("No open main-branch pull request matched the validated commit.")
    return sha, sorted(set(matched))


def post_status(
    sha: str,
    state: str,
    description: str,
    run_id: str,
    token: str,
    opener: Callable[..., Any] = urllib.request.urlopen,
) -> None:
    if not SHA_PATTERN.fullmatch(sha) or state not in {"success", "failure", "error"}:
        raise ReportError("Refusing to publish an invalid status.")
    if not run_id.isdigit():
        raise ReportError("Workflow run identity was invalid.")
    body = {
        "state": state,
        "context": STATUS_CONTEXT,
        "description": description[:140],
        "target_url": f"https://github.com/{REPOSITORY}/actions/runs/{run_id}",
    }
    request = urllib.request.Request(
        f"{API_ROOT}/statuses/{sha}",
        data=json.dumps(body, separators=(",", ":")).encode("utf-8"),
        headers={
            "Accept": "application/vnd.github+json",
            "Authorization": f"Bearer {token}",
            "Content-Type": "application/json",
            "User-Agent": "YouTube-ReForge-trusted-environment-status",
            "X-GitHub-Api-Version": "2026-03-10",
        },
        method="POST",
    )
    try:
        with opener(request, timeout=15) as response:
            if response.status not in (200, 201):
                raise ReportError("GitHub did not accept the environment-policy status.")
    except urllib.error.HTTPError as exc:
        raise ReportError("GitHub did not accept the environment-policy status.") from exc
    except (urllib.error.URLError, TimeoutError) as exc:
        raise ReportError("The environment-policy status could not be published.") from exc


def _run_audit(audit_script: Path, token: str) -> subprocess.CompletedProcess[str]:
    environment = os.environ.copy()
    environment["GITHUB_TOKEN"] = token
    return subprocess.run(
        [sys.executable, str(audit_script)],
        capture_output=True,
        text=True,
        timeout=180,
        check=False,
        env=environment,
    )


def self_test() -> None:
    sha = "a" * 40
    event = {
        "repository": {"full_name": REPOSITORY, "id": REPOSITORY_ID},
        "workflow_run": {"workflow_id": VALIDATION_WORKFLOW_ID, "event": "pull_request", "head_sha": sha},
    }
    requests: list[str] = []

    def fake_api(url: str, token: str) -> list[dict[str, Any]]:
        assert token == "fixture-token"
        requests.append(url)
        return [{
            "number": 23,
            "state": "open",
            "base": {"ref": "main", "repo": {"full_name": REPOSITORY, "id": REPOSITORY_ID}},
            "head": {"sha": sha},
        }]

    assert resolve_pull_requests(event, "fixture-token", fake_api) == (sha, [23])
    assert requests[0].endswith(f"/commits/{sha}/pulls?per_page=100")

    observed: list[dict[str, Any]] = []

    class Response:
        status = 201

        def __enter__(self) -> "Response":
            return self

        def __exit__(self, *_: object) -> None:
            return None

    def fake_post(request: urllib.request.Request, timeout: int) -> Response:
        assert timeout == 15
        assert request.get_header("Authorization") == "Bearer fixture-token"
        observed.append(json.loads(request.data.decode("utf-8")))
        return Response()

    post_status(sha, "success", "Signing environment policy verified", "49200000000", "fixture-token", fake_post)
    assert observed == [{
        "state": "success",
        "context": STATUS_CONTEXT,
        "description": "Signing environment policy verified",
        "target_url": f"https://github.com/{REPOSITORY}/actions/runs/49200000000",
    }]
    assert "fixture-token" not in json.dumps(observed)

    bad_event = json.loads(json.dumps(event))
    bad_event["workflow_run"]["workflow_id"] += 1
    try:
        resolve_pull_requests(bad_event, "fixture-token", fake_api)
    except ReportError:
        pass
    else:
        raise AssertionError("Untrusted workflow identity was accepted.")
    print("Trusted environment-status reporter self-test passed: workflow/commit binding, API token scoping, and status payload.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--self-test", action="store_true", help="Run offline synthetic workflow-event tests")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0

    token = os.environ.get("GITHUB_TOKEN", "")
    event_path = Path(os.environ.get("GITHUB_EVENT_PATH", ""))
    run_id = os.environ.get("GITHUB_RUN_ID", "")
    if not token or not event_path.is_file():
        print("Trusted environment audit requires the workflow-scoped token and event file.", file=sys.stderr)
        return 2
    try:
        payload = json.loads(event_path.read_text(encoding="utf-8"))
        sha, pull_numbers = resolve_pull_requests(payload, token)
        audit = _run_audit(Path(__file__).with_name("audit-public-signing-environment-policy.py"), token)
        if audit.stdout.strip():
            print(audit.stdout.strip())
        if audit.stderr.strip():
            print(audit.stderr.strip(), file=sys.stderr)
        state = "success" if audit.returncode == 0 else "failure"
        description = (
            "Protected signing Environments verified"
            if state == "success"
            else "Protected signing Environment audit failed closed"
        )
        post_status(sha, state, description, run_id, token)
        print(f"Published {STATUS_CONTEXT}={state} for pull request(s) {', '.join(map(str, pull_numbers))}.")
        if state != "success":
            print("Environment policy remains unverified; merging stays blocked.", file=sys.stderr)
            return 1
    except (OSError, json.JSONDecodeError, ReportError, subprocess.SubprocessError) as exc:
        print(f"Trusted environment audit could not complete: {exc}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
