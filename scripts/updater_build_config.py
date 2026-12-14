#!/usr/bin/env python3
"""Validate and inject public, non-secret updater build settings."""

from __future__ import annotations

import re
import sys

EXPECTED_REPOSITORY_ID = "1494841928"
CLIENT_ID_PATTERN = re.compile(r"(?:Iv1\.[A-Za-z0-9]{8,128}|Iv23[A-Za-z0-9]{8,128})")
CLIENT_PLACEHOLDER = 'public static final String GITHUB_APP_CLIENT_ID = "";'
REPOSITORY_PATTERN = re.compile(r"public static final long PRIVATE_REPOSITORY_ID = ([0-9]+)L;")


def render_updater_config(config: str, client_id: str = "", repository_id: str = EXPECTED_REPOSITORY_ID) -> str:
    """Return config pinned to the verified private repo, allowing only its empty or exact pin."""
    client_id = client_id.strip()
    repository_id = repository_id.strip()
    if client_id and not CLIENT_ID_PATTERN.fullmatch(client_id):
        raise ValueError("Client ID must be a public GitHub App OAuth ID, not a token or secret.")
    if repository_id != EXPECTED_REPOSITORY_ID:
        raise ValueError("Repository ID does not match the API-verified private delivery repository.")

    if config.count(CLIENT_PLACEHOLDER) != 1:
        raise ValueError("Updater client ID placeholder is missing or duplicated in the extension source.")
    result = config.replace(
        CLIENT_PLACEHOLDER,
        'public static final String GITHUB_APP_CLIENT_ID = "' + client_id + '";',
        1,
    )

    matches = list(REPOSITORY_PATTERN.finditer(result))
    if len(matches) != 1:
        raise ValueError("Updater private repository ID is missing or duplicated in the extension source.")
    configured_id = matches[0].group(1)
    if configured_id not in ("0", repository_id):
        raise ValueError("Updater source is pinned to a different private delivery repository ID.")
    return REPOSITORY_PATTERN.sub(
        "public static final long PRIVATE_REPOSITORY_ID = " + repository_id + "L;",
        result,
        count=1,
    )


def self_test() -> None:
    template = (
        'public static final String GITHUB_APP_CLIENT_ID = "";\n'
        'public static final long PRIVATE_REPOSITORY_ID = 1494841928L;\n'
    )
    assert render_updater_config(template) == template
    placeholder = template.replace("1494841928L", "0L")
    assert render_updater_config(placeholder).endswith(
        "public static final long PRIVATE_REPOSITORY_ID = 1494841928L;\n"
    )
    for client_id in ("Iv1.Abcdef1234567890", "Iv23Abcdef12345678"):
        configured = render_updater_config(template, client_id)
        assert f'GITHUB_APP_CLIENT_ID = "{client_id}";' in configured

    for source, client, repository in (
        (template, "ghu_not_a_client_id", EXPECTED_REPOSITORY_ID),
        (template, "ghr_not_a_client_id", EXPECTED_REPOSITORY_ID),
        (template, "Iv23short", EXPECTED_REPOSITORY_ID),
        (template, "Iv23Bad-Client-Id", EXPECTED_REPOSITORY_ID),
        (template, "", "1494841929"),
        (template.replace("1494841928L", "123L"), "", EXPECTED_REPOSITORY_ID),
        (template + "public static final long PRIVATE_REPOSITORY_ID = 1494841928L;\n", "", EXPECTED_REPOSITORY_ID),
        (template.replace(CLIENT_PLACEHOLDER, ""), "", EXPECTED_REPOSITORY_ID),
    ):
        try:
            render_updater_config(source, client, repository)
        except ValueError:
            continue
        raise AssertionError("Unsafe updater build configuration was accepted.")


if __name__ == "__main__":
    if sys.argv[1:] != ["--self-test"]:
        raise SystemExit("Usage: python updater_build_config.py --self-test")
    self_test()
    print("Updater build configuration checks passed.")

