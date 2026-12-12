#!/usr/bin/env python3
"""Extract privacy-redacted crash clues from a user-provided Android logcat file.

This tool is offline and read-only. It does not invoke ADB, transmit logs, or write
the input anywhere. Review its output before sharing it because redaction cannot
identify every device-specific or personal value.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path

DEFAULT_PACKAGE = "app.youtube.reforge"
MAX_OUTPUT_LINES = 100

REDACTIONS = (
    (re.compile(r"(?i)(\b(?:proxy-)?authorization\s*[:=]\s*bearer\s+)[^\s,;\"']+"), r"\1<redacted>"),
    (re.compile(r"(?i)(\b(?:access_token|refresh_token|id_token|oauth_token|aas_token|token|password|passwd|secret|cookie|set-cookie|android_id)\b\s*[:=]\s*[\"']?)[^\s,;&\"']+"), r"\1<redacted>"),
    (re.compile(r"(?i)([?&](?:access_token|refresh_token|id_token|oauth_token|token|code|email)=)[^&#\s]+"), r"\1<redacted>"),
    (re.compile(r"(?i)\bBearer\s+[A-Za-z0-9._~+/-]{8,}={0,}"), "Bearer <redacted>"),
    (re.compile(r"\beyJ[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\.[A-Za-z0-9_-]{8,}\b"), "<redacted-jwt>"),
    (re.compile(r"\b[A-Z0-9._%+-]+@[A-Z0-9.-]+\.[A-Z]{2,}\b", re.I), "<redacted-email>"),
)
PRIVATE_KEY_BLOCK = re.compile(
    r"-----BEGIN [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----.*?-----END [A-Z0-9 ]*PRIVATE KEY(?: BLOCK)?-----",
    re.IGNORECASE | re.DOTALL,
)
REDACTED_EVIDENCE = re.compile(r"<redacted(?:-[a-z-]+)?>", re.IGNORECASE)

FATAL = re.compile(r"(?i)\bFATAL EXCEPTION\b")
ANR = re.compile(r"(?i)\bANR in\s+([\w.]+)")
NATIVE_FATAL = re.compile(r"(?i)\b(?:Fatal signal|tombstoned|SIGSEGV|SIGABRT)\b")
EXCEPTION = re.compile(r"(?:^|\s)(?:[A-Za-z_$][\w$]*\.)+[A-Za-z_$][\w$]*(?:Exception|Error)(?::|$)")
CAUSE = re.compile(r"(?i)\bCaused by:")
def redact(line: str) -> str:
    for pattern, replacement in REDACTIONS:
        line = pattern.sub(replacement, line)
    return line


def diagnose(text: str, package: str, max_lines: int = 60) -> dict[str, object]:
    input_line_count = len(text.splitlines())
    lines = PRIVATE_KEY_BLOCK.sub("<redacted-private-key>", text).splitlines()
    package_match = re.compile(re.escape(package))
    stack_frame = re.compile(r"\bat\s+" + re.escape(package) + r"(?:\.|\$)")
    selected: dict[int, str] = {}
    fatal_count = 0
    anr_count = 0
    native_count = 0

    for index, line in enumerate(lines):
        fatal = bool(FATAL.search(line))
        anr = bool(ANR.search(line) and package in line)
        native = bool(NATIVE_FATAL.search(line))
        if fatal or anr or native:
            lookahead = lines[index : min(len(lines), index + 22)]
            window = "\n".join(lookahead)
            if package_match.search(window):
                fatal_count += int(fatal)
                anr_count += int(anr)
                native_count += int(native)
                selected[index] = redact(line)
                for offset, candidate in enumerate(lookahead[1:], start=1):
                    sanitized = redact(candidate)
                    if (sanitized != candidate or REDACTED_EVIDENCE.search(candidate)
                            or package_match.search(candidate) or EXCEPTION.search(candidate)
                            or CAUSE.search(candidate) or stack_frame.search(candidate)
                            or NATIVE_FATAL.search(candidate)):
                        selected[index + offset] = sanitized

    if not selected:
        for index, line in enumerate(lines):
            sanitized = redact(line)
            if package_match.search(line) and (
                    FATAL.search(line) or ANR.search(line) or NATIVE_FATAL.search(line)
                    or EXCEPTION.search(line) or CAUSE.search(line) or stack_frame.search(line)):
                selected[index] = sanitized

    ordered = [selected[index] for index in sorted(selected)]
    if len(ordered) > max_lines:
        ordered = ordered[:max_lines]

    return {
        "package": package,
        "inputLineCount": input_line_count,
        "fatalExceptionCount": fatal_count,
        "anrCount": anr_count,
        "nativeCrashMarkerCount": native_count,
        "relevantRedactedLines": ordered,
        "privacyNote": "Offline filtered output; review it for sensitive details before sharing.",
    }


def self_test() -> None:
    fixture = """12-12 12:00:00.000 10 10 E AndroidRuntime: FATAL EXCEPTION: main
12-12 12:00:00.001 10 10 E AndroidRuntime: Process: app.youtube.reforge, PID: 10
12-12 12:00:00.002 10 10 E AndroidRuntime: java.lang.IllegalStateException: account user@example.com token=abc123 Authorization: Bearer abcdefghijklmnop
12-12 12:00:00.003 10 10 E AndroidRuntime: -----BEGIN PRIVATE KEY-----
12-12 12:00:00.003 10 10 E AndroidRuntime: SECRET_PRIVATE_KEY_BODY
12-12 12:00:00.003 10 10 E AndroidRuntime: -----END PRIVATE KEY-----
12-12 12:00:00.004 10 10 E AndroidRuntime:     at app.youtube.reforge.MainActivity.onCreate(MainActivity.java:42)
"""
    report = diagnose(fixture, DEFAULT_PACKAGE)
    rendered = json.dumps(report)
    assert report["fatalExceptionCount"] == 1
    assert "app.youtube.reforge.MainActivity" in rendered
    assert "<redacted-email>" in rendered
    assert "token=<redacted>" in rendered
    assert "Bearer <redacted>" in rendered
    assert "<redacted-private-key>" in rendered
    assert "user@example.com" not in rendered and "abcdefghijklmnop" not in rendered
    assert "SECRET_PRIVATE_KEY_BODY" not in rendered
    print("Device-log diagnostic self-check passed: crash extraction and sensitive-value redaction.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, help="User-provided UTF-8 logcat file; never uploaded")
    parser.add_argument("--package", default=DEFAULT_PACKAGE, help=f"Application package to inspect (default: {DEFAULT_PACKAGE})")
    parser.add_argument("--max-lines", type=int, default=60, help=f"Maximum sanitized evidence lines (1-{MAX_OUTPUT_LINES})")
    parser.add_argument("--self-test", action="store_true", help="Run offline synthetic-input checks")
    args = parser.parse_args()

    if args.self_test:
        self_test()
        return 0
    if args.log is None:
        parser.error("a logcat file is required unless --self-test is used")
    if not re.fullmatch(r"[A-Za-z0-9_.]+", args.package):
        parser.error("package must contain only letters, digits, underscores, and dots")
    if not 1 <= args.max_lines <= MAX_OUTPUT_LINES:
        parser.error(f"--max-lines must be from 1 to {MAX_OUTPUT_LINES}")
    try:
        text = args.log.read_text(encoding="utf-8", errors="replace")
    except OSError as exc:
        parser.error(f"cannot read the supplied log file: {exc}")
    print(json.dumps(diagnose(text, args.package, args.max_lines), indent=2, ensure_ascii=True))
    return 0


if __name__ == "__main__":
    sys.exit(main())
