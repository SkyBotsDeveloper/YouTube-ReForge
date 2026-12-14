#!/usr/bin/env python3
"""Read only ReForge's aggregate RYD log tag over ADB; never save raw logcat.

The tool requires exactly one authorized ADB device. It keeps the serial and
the bounded filtered log lines in memory, emits only the safe JSON summary,
and does not read screenshots, account state, identifiers, or app preferences.
"""

from __future__ import annotations

import argparse
import importlib.util
import json
import re
import shutil
import subprocess
import sys
from pathlib import Path
from typing import Callable

_SUMMARY_PATH = Path(__file__).with_name("diagnose-ryd-log.py")
_SUMMARY_SPEC = importlib.util.spec_from_file_location("diagnose_ryd_log", _SUMMARY_PATH)
if _SUMMARY_SPEC is None or _SUMMARY_SPEC.loader is None:
    raise RuntimeError("Privacy-safe RYD summary helper could not be loaded.")
_SUMMARY_MODULE = importlib.util.module_from_spec(_SUMMARY_SPEC)
_SUMMARY_SPEC.loader.exec_module(_SUMMARY_MODULE)
summarize = _SUMMARY_MODULE.summarize

ADB_DEVICE = re.compile(r"^(\S+)\s+device(?:\s|$)")
ADB_UNAUTHORIZED = re.compile(r"^\S+\s+unauthorized(?:\s|$)")
ADB_OFFLINE = re.compile(r"^\S+\s+offline(?:\s|$)")


class CollectionError(RuntimeError):
    pass


def resolve_device(devices_output: str) -> str:
    devices = [match.group(1) for line in devices_output.splitlines() if (match := ADB_DEVICE.match(line))]
    if len(devices) != 1:
        unauthorized = sum(bool(ADB_UNAUTHORIZED.match(line)) for line in devices_output.splitlines())
        offline = sum(bool(ADB_OFFLINE.match(line)) for line in devices_output.splitlines())
        if unauthorized or offline:
            raise CollectionError("ADB has no single authorized device (authorization pending or device offline).")
        raise CollectionError("ADB must expose exactly one authorized device; none or multiple were listed.")
    return devices[0]


def collect(adb_path: str, run: Callable[..., subprocess.CompletedProcess[str]] = subprocess.run) -> dict[str, object]:
    devices = run([adb_path, "devices", "-l"], capture_output=True, text=True, timeout=8, check=False)
    if devices.returncode != 0:
        raise CollectionError("ADB device discovery failed or timed out; no log data was collected.")
    serial = resolve_device(devices.stdout)
    result = run(
        [adb_path, "-s", serial, "logcat", "-d", "-t", "2000", "-s", "ReForgeRydDiag:I", "*:S"],
        capture_output=True,
        text=True,
        timeout=12,
        check=False,
    )
    if result.returncode != 0:
        raise CollectionError("Filtered RYD diagnostic retrieval failed; no raw log output was retained.")
    return summarize(result.stdout.splitlines())


def default_adb_path() -> Path | None:
    repo_root = Path(__file__).resolve().parents[1]
    bundled = repo_root / ".work" / "adb-tools" / "platform-tools" / "adb.exe"
    if bundled.is_file():
        return bundled
    found = shutil.which("adb")
    return Path(found) if found else None


def self_test() -> None:
    fixture = """List of devices attached
SERIAL-MUST-NOT-LEAK device product:fixture model:fixture transport_id:7
"""
    calls: list[list[str]] = []

    def fake_run(args: list[str], **kwargs: object) -> subprocess.CompletedProcess[str]:
        calls.append(args)
        if args[1] == "devices":
            return subprocess.CompletedProcess(args, 0, fixture, "")
        return subprocess.CompletedProcess(
            args,
            0,
            "I/ReForgeRydDiag: fetch calls=3 failures=1 rate_limits=0 elapsed_ms=42 http_status=200 outcome=response\n",
            "",
        )

    summary = collect("fake-adb", fake_run)
    rendered = json.dumps(summary, sort_keys=True)
    assert len(calls) == 2
    assert calls[1][calls[1].index("-s") + 1] == "SERIAL-MUST-NOT-LEAK"
    assert "SERIAL-MUST-NOT-LEAK" not in rendered
    assert summary["instrumentedFetchSampleCount"] == 1
    assert summary["latestInstrumentedFetchSample"] == {
        "fetchCalls": 3, "failures": 1, "rateLimits": 0, "elapsedMs": 42,
        "httpStatus": 200, "outcome": "response",
    }
    for fixture_state in (
        "List of devices attached\nSERIAL-MUST-NOT-LEAK unauthorized\n",
        "List of devices attached\nSERIAL-1 device\nSERIAL-2 device\n",
    ):
        try:
            resolve_device(fixture_state)
        except CollectionError:
            pass
        else:
            raise AssertionError("Collector accepted unauthorized or ambiguous device state.")
    print("ADB RYD collector self-test passed: one-device policy, bounded filtered retrieval, no serial leakage.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--adb", type=Path, help="Override auto-discovery of the existing adb executable")
    parser.add_argument("--self-test", action="store_true", help="Run mocked offline collector checks")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    adb_path = args.adb or default_adb_path()
    if adb_path is None or not adb_path.is_file():
        parser.error("No existing adb executable was found; provide --adb to its path.")
    try:
        print(json.dumps(collect(str(adb_path.resolve())), indent=2, sort_keys=True, ensure_ascii=True))
    except (CollectionError, OSError, subprocess.TimeoutExpired):
        print("ADB diagnostic collection unavailable; no raw logs or device identifiers were emitted.", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
