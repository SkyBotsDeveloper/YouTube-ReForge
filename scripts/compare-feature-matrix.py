#!/usr/bin/env python3
"""Compare source-derived catalog facts while allowing profile-specific notes."""

from __future__ import annotations

import argparse
import difflib
import re
import sys
from pathlib import Path


CATALOG_SECTIONS = {
    "## YouTube-specific patches",
    "## Applicable shared patches",
    "## Universal patches",
    "## Named raw-resource patches",
    "## Unnamed internal helper constructions",
}
METADATA_PREFIXES = (
    "**Audited source:**",
    "**Pinned commit:**",
    "**Inventory:**",
)


def catalog_projection(text: str) -> str:
    """Keep source facts and patch identities; omit editorial profile prose."""
    output: list[str] = []
    in_catalog = False
    for line in text.replace("\r\n", "\n").splitlines():
        if line.startswith("# Official ReVanced patch inventory") or line.startswith(METADATA_PREFIXES):
            output.append(line)
            continue
        if line.startswith("## "):
            in_catalog = line in CATALOG_SECTIONS
            if in_catalog:
                output.append(line)
            continue
        if not in_catalog or not line.startswith("|"):
            continue
        cells = re.split(r"(?<!\\)\|", line)
        # Catalog tables have six columns. ReForge maintains this last mutable
        # column against release-profile.json; upstream facts are the others.
        if len(cells) == 8 and cells[1].strip() != "---":
            cells[5] = " ReForge profile disposition "
        output.append("|".join(cells))
    return "\n".join(output) + "\n"


def self_test() -> None:
    source = """# Official ReVanced patch inventory

**Audited source:** official
**Pinned commit:** `abc`; source version `1`; CLI `1`
**Inventory:** 1 YouTube + 0 shared + 0 universal = 1

## YouTube-specific patches

| Patch | Description | Version | Dependencies | ReForge disposition | Source |
| --- | --- | --- | --- | --- | --- |
| Example | Source description | 1.0 | none | included by profile | `source.kt` |

## Applicable shared patches

| Patch | Description | Version | Dependencies | ReForge disposition | Source |
| --- | --- | --- | --- | --- | --- |

## Universal patches

| Patch | Description | Version | Dependencies | ReForge disposition | Source |
| --- | --- | --- | --- | --- | --- |

## Named raw-resource patches

| Patch | Description | Version | Dependencies | ReForge disposition | Source |
| --- | --- | --- | --- | --- | --- |
| Hex | Raw patch description | 1.0 | hexPatch | included | `raw.kt` |

## Unnamed internal helper constructions

| Group | Source construct | Source line |
| --- | --- | --- |
| youtube | `bytecodePatch` | 7 |

## Requested capabilities

Profile notes
"""
    profile_change = source.replace("included by profile", "excluded by profile")
    assert catalog_projection(source) == catalog_projection(profile_change)
    source_change = source.replace("Source description", "Changed source description")
    assert catalog_projection(source) != catalog_projection(source_change)
    raw_source_change = source.replace("Raw patch description", "Changed raw patch description")
    assert catalog_projection(source) != catalog_projection(raw_source_change)
    missing_patch = source.replace("| Example | Source description | 1.0 | none | included by profile | `source.kt` |\n", "")
    assert catalog_projection(source) != catalog_projection(missing_patch)
    missing_raw_patch = source.replace("| Hex | Raw patch description | 1.0 | hexPatch | included | `raw.kt` |\n", "")
    assert catalog_projection(source) != catalog_projection(missing_raw_patch)
    print("Feature-matrix projection checks passed.")


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("committed", nargs="?", type=Path)
    parser.add_argument("generated", nargs="?", type=Path)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if args.committed is None or args.generated is None:
        parser.error("committed and generated matrices are required unless --self-test is used")
    committed = catalog_projection(args.committed.read_text(encoding="utf-8"))
    generated = catalog_projection(args.generated.read_text(encoding="utf-8"))
    if committed != generated:
        sys.stderr.writelines(difflib.unified_diff(
            committed.splitlines(keepends=True), generated.splitlines(keepends=True),
            fromfile=str(args.committed) + " (catalog projection)",
            tofile=str(args.generated) + " (catalog projection)",
        ))
        return 1
    print("Named patch catalog and source-derived helper inventory match.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
