#!/usr/bin/env python3
"""Create a source-derived ReVanced patch inventory from an upstream checkout."""

from __future__ import annotations

import argparse
import json
import re
from pathlib import Path


CALL_RE = re.compile(r"\b(bytecodePatch|resourcePatch|filePatch)\s*\(")
RAW_RESOURCE_CALL_RE = re.compile(r"\b(rawResourcePatch)\s*\(")
STRING_RE = re.compile(r'"(?:\\.|[^"\\])*"')
VERSION_RE = re.compile(r"\b\d{2,3}\.\d{1,3}\.\d{1,3}\b")
PATCH_ROOT = Path("patches/src/main/kotlin/app/revanced/patches")


def matching_pair(source: str, open_index: int, opening: str, closing: str) -> int | None:
    depth = 0
    mode = "code"
    escaped = False
    i = open_index
    while i < len(source):
        char = source[i]
        next_char = source[i + 1] if i + 1 < len(source) else ""
        if mode == "line-comment":
            if char == "\n":
                mode = "code"
        elif mode == "block-comment":
            if char == "*" and next_char == "/":
                mode = "code"
                i += 1
        elif mode == "string":
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                mode = "code"
        elif mode == "char":
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == "'":
                mode = "code"
        elif char == "/" and next_char == "/":
            mode = "line-comment"
            i += 1
        elif char == "/" and next_char == "*":
            mode = "block-comment"
            i += 1
        elif char == '"':
            mode = "string"
        elif char == "'":
            mode = "char"
        elif char == opening:
            depth += 1
        elif char == closing:
            depth -= 1
            if depth == 0:
                return i
        i += 1
    return None


def matching_paren(source: str, open_index: int) -> int | None:
    return matching_pair(source, open_index, "(", ")")


def kotlin_strings(expression: str) -> list[str]:
    values: list[str] = []
    for match in STRING_RE.finditer(expression):
        raw = match.group(0)
        try:
            values.append(json.loads(raw))
        except json.JSONDecodeError:
            values.append(raw[1:-1])
    return values


def named_argument_expression(source: str, start: int) -> str:
    """Read one Kotlin named-argument expression through its next top-level comma."""
    mode = "code"
    escaped = False
    parens = braces = brackets = 0
    i = start
    while i < len(source):
        char = source[i]
        next_char = source[i + 1] if i + 1 < len(source) else ""
        if mode == "line-comment":
            if char == "\n":
                mode = "code"
        elif mode == "block-comment":
            if char == "*" and next_char == "/":
                mode = "code"
                i += 1
        elif mode == "string":
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == '"':
                mode = "code"
        elif mode == "char":
            if escaped:
                escaped = False
            elif char == "\\":
                escaped = True
            elif char == "'":
                mode = "code"
        elif char == "/" and next_char == "/":
            mode = "line-comment"
            i += 1
        elif char == "/" and next_char == "*":
            mode = "block-comment"
            i += 1
        elif char == '"':
            mode = "string"
        elif char == "'":
            mode = "char"
        elif char == "(":
            parens += 1
        elif char == ")":
            parens -= 1
        elif char == "{":
            braces += 1
        elif char == "}":
            braces -= 1
        elif char == "[":
            brackets += 1
        elif char == "]":
            brackets -= 1
        elif char == "," and parens == braces == brackets == 0:
            return source[start:i]
        i += 1
    return source[start:]


def patch_disposition(group: str, name: str, upstream_disabled: bool) -> str:
    excluded = {
        "Custom network security": "excluded: adds custom trust roots; not required for this product",
        "Disable Play Integrity": "excluded: disables an app integrity/security control",
        "Enable Android debugging": "excluded: increases the production attack surface",
        "Enable ROM signature spoofing": "excluded: weakens package-signature trust",
        "Export all activities": "excluded: expands externally reachable components",
        "Export internal data documents provider": "excluded: exposes private app data",
        "Override certificate pinning": "excluded: weakens HTTPS server authentication",
        "Remove screen capture restriction": "excluded: overrides protected-content capture restrictions",
        "Spoof Play Age Signals": "excluded: falsifies age-verification signals",
        "Spoof SIM provider": "excluded: falsifies device/network identity; unrelated to required features",
        "Spoof Wi-Fi connection": "excluded: falsifies network state; unrelated to required features",
        "Spoof build info": "excluded: falsifies device build identity",
        "Spoof keystore security level": "excluded: falsifies hardware-backed security claims",
        "Spoof root of trust": "excluded: falsifies device integrity state",
        "Set target SDK version 34": "excluded: forces an obsolete target SDK and harms current Android behavior",
        "Disable Pairip license check": "excluded: bypasses a license/security check",
    }
    if name in excluded:
        return excluded[name]
    if name == "Change package name":
        return "included; explicitly enable and set a stable ReForge package ID during patching (upstream default is off)"
    if upstream_disabled:
        return "available in bundle but excluded from the default profile by upstream (use=false)"
    if group == "youtube":
        return "included in the ReForge patch bundle; apply only when the official CLI reports a match"
    if name == "GmsCore support":
        return "included; required for non-root Google account support where upstream requires GmsCore"
    if group == "shared":
        return "included in the ReForge patch bundle; dependency/applicability is resolved by the official patcher"
    return "available in bundle; optional universal behavior, enable only after app-specific review"


def parse_patch(source: str, match: re.Match[str], source_path: Path) -> dict[str, str] | None:
    open_index = source.find("(", match.start())
    end = matching_paren(source, open_index)
    if end is None:
        raise ValueError(f"Unclosed {match.group(1)} call in {source_path}")
    args = source[open_index + 1 : end]
    name_match = re.search(r'\bname\s*=\s*("(?:\\.|[^"\\])*")', args)
    if name_match is None:
        return None
    name = kotlin_strings(name_match.group(1))[0]
    desc_match = re.search(r"\bdescription\s*=\s*", args)
    description = ""
    if desc_match:
        expression = named_argument_expression(args, desc_match.end())
        strings = kotlin_strings(expression)
        description = "".join(strings).replace("\n", " ").strip()
    # Kotlin permits a trailing lambda after the metadata argument list.
    # Dependencies and package fingerprints live in that lambda.
    registration = args
    after_call = end + 1
    while after_call < len(source) and source[after_call].isspace():
        after_call += 1
    if after_call < len(source) and source[after_call] == "{":
        lambda_end = matching_pair(source, after_call, "{", "}")
        if lambda_end is not None:
            registration += source[after_call : lambda_end + 1]

    compatibility: list[str] = []
    compat_match = re.search(r"\bcompatibleWith\s*\(", registration)
    if compat_match:
        compat_open = registration.find("(", compat_match.start())
        compat_end = matching_paren(registration, compat_open)
        compat_body = registration[compat_open + 1 : compat_end] if compat_end is not None else ""
        compatibility = list(dict.fromkeys(VERSION_RE.findall(compat_body)))
    dep_match = re.search(r"\bdependsOn\s*\(", registration)
    dependencies: list[str] = []
    if dep_match:
        dep_open = registration.find("(", dep_match.start())
        dep_end = matching_paren(registration, dep_open)
        dep_body = registration[dep_open + 1 : dep_end] if dep_end is not None else ""
        dep_body = re.sub(r"//[^\n]*|/\*.*?\*/", " ", dep_body, flags=re.S)
        dependencies = list(dict.fromkeys(re.findall(r"\b[A-Za-z_]\w*Patch\b", dep_body)))
    return {
        "name": name,
        "description": description,
        "api": match.group(1),
        "path": source_path.as_posix(),
        "compatibility": ", ".join(compatibility) if compatibility else "No explicit version list; patch fingerprints/dependencies decide",
        "default": "upstream use=false" if re.search(r"\buse\s*=\s*false\b", args) else "upstream default",
        "dependencies": ", ".join(dependencies) if dependencies else "none declared in this patch block",
    }


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source", type=Path, required=True, help="Root of the official revanced-patches checkout")
    parser.add_argument("--output", type=Path, required=True)
    parser.add_argument("--commit", required=True, help="Audited upstream git commit")
    parser.add_argument("--patch-version", required=True)
    parser.add_argument("--cli-version", required=True)
    args = parser.parse_args()

    root = args.source.resolve() / PATCH_ROOT
    if not root.is_dir():
        raise SystemExit(f"Patch root not found: {root}")
    rows: list[tuple[str, dict[str, str]]] = []
    unnamed_rows: list[tuple[str, str, int, str]] = []
    calls = 0
    raw_resource_calls = 0
    unnamed = 0
    for group in ("youtube", "shared", "all"):
        for path in sorted((root / group).rglob("*.kt")):
            source = path.read_text(encoding="utf-8")
            rel = path.relative_to(root.parent).as_posix()
            for match in CALL_RE.finditer(source):
                calls += 1
                patch = parse_patch(source, match, Path(rel))
                if patch is None:
                    unnamed += 1
                    unnamed_rows.append((group, rel, source.count("\n", 0, match.start()) + 1, match.group(1)))
                    continue
                patch["disposition"] = patch_disposition(group, patch["name"], patch["default"] == "upstream use=false")
                rows.append((group, patch))
            if group == "all":
                for match in RAW_RESOURCE_CALL_RE.finditer(source):
                    raw_resource_calls += 1
                    patch = parse_patch(source, match, Path(rel))
                    if patch is None:
                        unnamed += 1
                        unnamed_rows.append(("raw-resource", rel, source.count("\n", 0, match.start()) + 1, match.group(1)))
                        continue
                    patch["disposition"] = patch_disposition(group, patch["name"], patch["default"] == "upstream use=false")
                    rows.append(("raw-resource", patch))

    unique = {(group, item["name"]) for group, item in rows}
    if len(rows) != len(unique):
        duplicates = sorted(f"{group}/{name}" for group, name in unique if sum(1 for g, p in rows if g == group and p["name"] == name) > 1)
        raise SystemExit("Duplicate literal patch names: " + ", ".join(duplicates))
    counts = {group: sum(1 for candidate, _ in rows if candidate == group) for group in ("youtube", "shared", "all")}
    raw_resource_count = sum(1 for group, _ in rows if group == "raw-resource")
    raw_resource_word = "patch" if raw_resource_count == 1 else "patches"
    if not counts["youtube"] or not counts["shared"] or not counts["all"]:
        raise SystemExit(f"Unexpected empty patch group: {counts}")

    lines = [
        "# Official ReVanced patch inventory",
        "",
        "**Audited source:** [official ReVanced Patches on GitLab](https://gitlab.com/revanced/revanced-patches), GNU GPL version 3 per the upstream README, stable `main`.",
        f"**Pinned commit:** `{args.commit}`; source version `{args.patch_version}`; compatible toolchain target: official ReVanced CLI `{args.cli_version}` / Patcher 22.",
        f"**Inventory:** {counts['youtube']} YouTube + {counts['shared']} shared + {counts['all']} universal named DSL patch declarations = {counts['youtube'] + counts['shared'] + counts['all']}; plus {raw_resource_count} named raw-resource {raw_resource_word} = {len(rows)} total. The source also contains {unnamed} unnamed helper patch constructions, listed below; they provide internal dependencies and are not standalone catalog entries.",
        "",
        "This is a static source inventory, not an official CLI listing. CI compiles the pinned source and records the `.rvp` digest, while signature/provenance trust and patch applicability to a genuine input APK remain separate checks. The CI artifact is unsigned and unattested until an approved trust root is configured. ReForge does not use the CLI `--bypass-verification` option. The disposition column describes the proposed ReForge profile; `excluded` means the patch is not selected for a future app build. The official patcher enforces package/version fingerprints and declared dependencies against the input APK.",
        "",
        "Stable source declares YouTube 20.40.45 as its highest supported YouTube version. The same maximum appears in the active `dev` branch snapshot, so choosing prerelease `dev` would not solve current-version compatibility. No YouTube binary is bundled or publicly redistributed by this project.",
        "",
        "No explicit conflicts are declared in most patch blocks. Dependencies shown below are direct `dependsOn` references found in each block; transitive ordering and matching are delegated to the official patcher. Per-APK applicability must be read from official CLI results once a genuine, authorized input APK is available.",
        "",
        "## YouTube-specific patches",
        "",
        "| Patch | Description | Source version list | Direct dependencies | ReForge disposition | Source |",
        "| --- | --- | --- | --- | --- | --- |",
    ]
    for group, patch in rows:
        if group != "youtube":
            continue
        lines.append("| " + " | ".join([
            patch["name"].replace("|", "\\|"),
            (patch["description"] or "No literal description").replace("|", "\\|").replace("\r", " "),
            patch["compatibility"].replace("|", "\\|"),
            patch["dependencies"].replace("|", "\\|"),
            patch["disposition"].replace("|", "\\|"),
            f"[`{patch['path']}`](https://gitlab.com/revanced/revanced-patches/-/blob/{args.commit}/{patch['path']})",
        ]) + " |")

    for group, title in (("shared", "Applicable shared patches"), ("all", "Universal patches")):
        lines.extend(["", f"## {title}", "", "| Patch | Description | Source version list | Direct dependencies | ReForge disposition | Source |", "| --- | --- | --- | --- | --- | --- |"])
        for candidate, patch in rows:
            if candidate != group:
                continue
            lines.append("| " + " | ".join([
                patch["name"].replace("|", "\\|"),
                (patch["description"] or "No literal description").replace("|", "\\|").replace("\r", " "),
                patch["compatibility"].replace("|", "\\|"),
                patch["dependencies"].replace("|", "\\|"),
                patch["disposition"].replace("|", "\\|"),
                f"[`{patch['path']}`](https://gitlab.com/revanced/revanced-patches/-/blob/{args.commit}/{patch['path']})",
            ]) + " |")

    lines.extend(["", "## Named raw-resource patches", "", "| Patch | Description | Source version list | Direct dependencies | ReForge profile disposition | Source |", "| --- | --- | --- | --- | --- | --- |"])
    for group, patch in rows:
        if group != "raw-resource":
            continue
        lines.append("| " + " | ".join([
            patch["name"].replace("|", "\\|"),
            (patch["description"] or "No literal description").replace("|", "\\|").replace("\r", " "),
            patch["compatibility"].replace("|", "\\|"),
            patch["dependencies"].replace("|", "\\|"),
            patch["disposition"].replace("|", "\\|"),
            f"[`{patch['path']}`](https://gitlab.com/revanced/revanced-patches/-/blob/{args.commit}/{patch['path']})",
        ]) + " |")

    lines.extend(["", "## Unnamed internal helper constructions", "", "These helper constructions are used by named patches for shared hooks, settings, resource edits, version checks, or reusable behavior. They have no literal catalog name in this source snapshot and are not exposed as standalone entries by the patch DSL.", "", "| Group | Source construct | Source line |", "| --- | --- | --- |"])
    for group, path, line_no, api in unnamed_rows:
        lines.append(f"| {group} | `{api}` in [`{path}`](https://gitlab.com/revanced/revanced-patches/-/blob/{args.commit}/{path}#L{line_no}) | {line_no} |")

    lines.extend([
        "",
        "## Requested capabilities",
        "",
        "| Capability | Catalog entries | Status against this source |",
        "| --- | --- | --- |",
        "| Video/general ads | Video ads; Hide ads | Present in bundle, subject to exact YouTube 20.40.45 matching. |",
        "| Background and picture-in-picture playback | Remove background playback restrictions | Background behavior is patched; picture-in-picture also depends on the input app/Android configuration and is not claimed as independently verified. |",
        "| SponsorBlock / Return YouTube Dislike | SponsorBlock; Return YouTube Dislike | Present; network-backed services and their privacy behavior require review. |",
        "| Shorts | Hide Shorts components; Shorts autoplay; Open Shorts in regular player; Disable resuming Shorts on startup; Video ads | Present, subject to fingerprints. |",
        "| Player, navigation, swipe, playback speed/quality | Catalog rows above | Present, subject to fingerprints and declared dependencies. |",
        "| Theme, layout, feed, fullscreen, seekbar, descriptions | Theme; Hide layout components; Hide Shorts components; player/navigation/seekbar rows above | Present where specifically declared; no separate feed/description feature is implied where absent. |",
        "| External links and privacy | Open links externally; Bypass URL redirects; Sanitize sharing links; Disable Sentry telemetry | Present in bundle. |",
        "| Google account / GmsCore | GmsCore support | Present; official GmsCore is a separate dependency and actual login is untested. |",
        "| ReForge identity | Custom branding; Change package name | Present as patch options, but not yet built into an APK; exact icon/name/package values remain release configuration. |",
        "| Current YouTube versions | Source maximum is 20.40.45 | Unsuitable for current latest YouTube versions; latest compatible original APK is not available in this workspace. |",
        "",
        "### Exclusions and defaults",
        "",
        "The table names each excluded universal patch and gives its reason. Other universal patches are listed as optional because they change generic app behavior rather than a requested YouTube feature. Patches marked `upstream use=false` remain available in the bundle but are not enabled in the default profile. This report does not claim any listed patch has been applied to an APK.",
        "",
        "### Parser limits",
        "",
        "The scanner counts literal `bytecodePatch`, `resourcePatch`, and `filePatch` registrations in the three audited source directories and separately enumerates named `rawResourcePatch` declarations in the universal source directory. It extracts literal name/description strings, visible version strings, direct dependency names, and upstream `use=false` flags. It does not execute Kotlin, resolve generated metadata, enumerate dynamic option values, or infer runtime behavior. CI must compare the count and review newly unnamed declarations on upstream updates.",
        "",
    ])
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text("\n".join(lines), encoding="utf-8")
    print(f"Wrote {args.output}: {counts}, raw-resource={raw_resource_count}, total={len(rows)}, calls={calls}, raw-resource-calls={raw_resource_calls}, unnamed={unnamed}")


if __name__ == "__main__":
    main()
