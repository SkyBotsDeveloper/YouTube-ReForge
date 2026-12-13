#!/usr/bin/env python3
"""Ensure persistent signing secrets are referenced only by their gated jobs."""

from __future__ import annotations

import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXPECTED = {
    ".github/workflows/build-patches.yml": {
        "sign_and_verify": (
            "reforge-patch-signing",
            {"REFORGE_RVP_PGP_PRIVATE_KEY", "REFORGE_RVP_PGP_PASSPHRASE"},
        ),
    },
    ".github/workflows/sign-existing-patches.yml": {
        "sign": (
            "reforge-patch-signing",
            {"REFORGE_RVP_PGP_PRIVATE_KEY", "REFORGE_RVP_PGP_PASSPHRASE"},
        ),
    },
    ".github/workflows/patch-and-sign-youtube.yml": {
        "sign_release": (
            "reforge-release-signing",
            {"REFORGE_ANDROID_KEYSTORE_BASE64", "REFORGE_ANDROID_KEYSTORE_PASSWORD"},
        ),
    },
}
SIGNING_SECRETS = {
    "REFORGE_RVP_PGP_PRIVATE_KEY",
    "REFORGE_RVP_PGP_PASSPHRASE",
    "REFORGE_ANDROID_KEYSTORE_BASE64",
    "REFORGE_ANDROID_KEYSTORE_PASSWORD",
}

JOB_START = re.compile(r"^  ([A-Za-z0-9_-]+):\s*$")
SECRET_REF = re.compile(r"\$\{\{\s*secrets\.([A-Z0-9_]+)\s*\}\}")


def main() -> int:
    errors: list[str] = []
    seen: dict[str, dict[str, set[str]]] = {}

    workflow_directory = ROOT / ".github/workflows"
    workflow_paths = sorted({*workflow_directory.glob("*.yml"), *workflow_directory.glob("*.yaml")})
    for path in workflow_paths:
        references = set(SECRET_REF.findall(path.read_text(encoding="utf-8"))) & SIGNING_SECRETS
        if references and path.relative_to(ROOT).as_posix() not in EXPECTED:
            errors.append(
                f"{path.relative_to(ROOT).as_posix()} references signing secrets outside the expected gated workflows."
            )

    for relative_path, jobs in EXPECTED.items():
        path = ROOT / relative_path
        if not path.is_file():
            errors.append(f"Missing signing workflow: {relative_path}")
            continue
        lines = path.read_text(encoding="utf-8").splitlines()
        current_job: str | None = None
        job_lines: dict[str, list[str]] = {}
        refs: dict[str, set[str]] = {}
        for line in lines:
            start = JOB_START.fullmatch(line)
            if start:
                current_job = start.group(1)
                job_lines[current_job] = []
            if current_job is None:
                continue
            job_lines[current_job].append(line)
            refs_for_line = SECRET_REF.findall(line)
            if refs_for_line:
                refs.setdefault(current_job, set()).update(refs_for_line)

        seen[relative_path] = refs
        for job_name, (environment, expected_names) in jobs.items():
            actual_names = refs.get(job_name, set())
            if actual_names != expected_names:
                errors.append(
                    f"{relative_path}:{job_name} has unexpected signing-secret references "
                    f"({sorted(actual_names)})."
                )
            body = "\n".join(job_lines.get(job_name, []))
            if f"environment: {environment}" not in body:
                errors.append(f"{relative_path}:{job_name} is not attached to {environment}.")
            if relative_path == ".github/workflows/sign-existing-patches.yml" and job_name == "sign":
                inspect_body = "\n".join(job_lines.get("inspect_source", []))
                if "needs: inspect_source" not in body or not re.search(
                    r"if:.*github\.ref\s*==\s*'refs/heads/main'", inspect_body
                ):
                    errors.append(
                        "sign-existing-patches.yml:sign must depend on the main-only inspect_source job."
                    )
            elif not re.search(r"if:.*github\.ref\s*==\s*'refs/heads/main'", body):
                errors.append(f"{relative_path}:{job_name} is not restricted to the main branch.")
        unexpected_jobs = set(refs) - set(jobs)
        if unexpected_jobs:
            errors.append(
                f"{relative_path} references signing secrets outside the expected jobs: "
                f"{sorted(unexpected_jobs)}."
            )

    if errors:
        raise SystemExit("\n".join(errors))
    print("Signing secrets are confined to the expected reviewer-gated Environments.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())

