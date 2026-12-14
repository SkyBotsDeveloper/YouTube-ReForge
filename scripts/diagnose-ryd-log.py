#!/usr/bin/env python3
"""Summarize selected ReVanced RYD debug events without printing log content.

This tool is offline and read-only. It emits counts and matcher-presence flags
only; it never writes or uploads the input. It intentionally does not report
video IDs, URLs, account data, exception text, or raw conversion contexts.
Latency values must be read from ReVanced Settings' built-in RYD statistics.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Iterable

MAX_INPUT_BYTES = 20 * 1024 * 1024
FETCH_DIAGNOSTIC = re.compile(
    r"\bfetch calls=(\d+) failures=(\d+) rate_limits=(\d+) "
    r"elapsed_ms=(\d+) http_status=(-?\d+) outcome=(response|failure|rate_limit)\b"
)
LAYOUT_DIAGNOSTIC = re.compile(
    r"\blayout rolling=(true|false) regular_action=(true|false) "
    r"video_action_bar=(true|false) shorts_dislike=(true|false) "
    r"reel_dislike=(true|false) data_present=(true|false)\b"
)


def summarize(lines: Iterable[str]) -> dict[str, object]:
    video_id_hook_events = 0
    prefetch_hook_events = 0
    fetch_start_events = 0
    fetch_exception_events = 0
    rate_limit_response_events = 0
    rate_limit_backoff_skip_events = 0
    network_unavailable_skip_events = 0
    conversion_context_events = 0
    conversion_context_match_events = 0
    current_video_hook_events = 0
    instrumented_prefetch_hook_events = 0
    fetch_diagnostic_samples: list[dict[str, int | str]] = []
    layout_events: list[dict[str, bool]] = []

    for line in lines:
        lowered = line.casefold()
        if "reforgeryddiag" in lowered:
            if "hook current_loaded" in lowered:
                current_video_hook_events += 1
            if "hook prefetch_fetch_start" in lowered:
                instrumented_prefetch_hook_events += 1
            fetch_match = FETCH_DIAGNOSTIC.search(line)
            if fetch_match:
                calls, failures, rate_limits, elapsed, status, outcome = fetch_match.groups()
                fetch_diagnostic_samples.append({
                    "fetchCalls": int(calls),
                    "failures": int(failures),
                    "rateLimits": int(rate_limits),
                    "elapsedMs": int(elapsed),
                    "httpStatus": int(status),
                    "outcome": outcome,
                })
            layout_match = LAYOUT_DIAGNOSTIC.search(lowered)
            if layout_match:
                rolling, regular, action_bar, shorts, reel, data = layout_match.groups()
                layout_events.append({
                    "rollingNumber": rolling == "true",
                    "regularActionMatcher": regular == "true",
                    "videoActionBarMatcher": action_bar == "true",
                    "shortsDislikeMatcher": shorts == "true",
                    "reelDislikeMatcher": reel == "true",
                    "videoDataPresent": data == "true",
                })
        if "new video id:" in lowered:
            video_id_hook_events += 1
        if "prefetching ryd for video:" in lowered:
            prefetch_hook_events += 1
        if "fetching votes for:" in lowered:
            fetch_start_events += 1
        if "fetchvotes failure" in lowered:
            fetch_exception_events += 1
        if "api rate limit was hit" in lowered:
            rate_limit_response_events += 1
        if "ignoring api call fetchvotes as rate limit is in effect" in lowered:
            rate_limit_backoff_skip_events += 1
        if ("cannot fetch ryd, network is not connected" in lowered
                or "cannot pre-fetch ryd, network is not connected" in lowered):
            network_unavailable_skip_events += 1
        marker = "ryd conversion context:"
        if marker in lowered:
            conversion_context_events += 1
            context_start = lowered.find(marker) + len(marker)
            if "segmented_like_dislike_button.e" in lowered[context_start:]:
                conversion_context_match_events += 1

    return {
        "schema": "youtube-reforge-ryd-log-summary/v1",
        "videoIdHookEvents": video_id_hook_events,
        "prefetchHookEvents": prefetch_hook_events,
        "fetchStartLogEvents": fetch_start_events,
        "fetchExceptionLogEvents": fetch_exception_events,
        "rateLimitResponseLogEvents": rate_limit_response_events,
        "rateLimitBackoffSkipLogEvents": rate_limit_backoff_skip_events,
        "networkUnavailableSkipEvents": network_unavailable_skip_events,
        "lithoConversionContextLogEvents": conversion_context_events,
        "contextsContainingPinnedRegularActionMatcher": conversion_context_match_events,
        "contextsWithoutPinnedRegularActionMatcher": conversion_context_events - conversion_context_match_events,
        "instrumentedCurrentVideoHookEvents": current_video_hook_events,
        "instrumentedPrefetchHookEvents": instrumented_prefetch_hook_events,
        "instrumentedFetchSampleCount": len(fetch_diagnostic_samples),
        "latestInstrumentedFetchSample": fetch_diagnostic_samples[-1] if fetch_diagnostic_samples else None,
        "instrumentedFetchElapsedMs": {
            "min": min((int(sample["elapsedMs"]) for sample in fetch_diagnostic_samples), default=None),
            "max": max((int(sample["elapsedMs"]) for sample in fetch_diagnostic_samples), default=None),
            "average": (sum(int(sample["elapsedMs"]) for sample in fetch_diagnostic_samples) // len(fetch_diagnostic_samples))
            if fetch_diagnostic_samples else None,
        },
        "instrumentedLayoutEventCount": len(layout_events),
        "instrumentedRegularActionMatcherEvents": sum(event["regularActionMatcher"] for event in layout_events),
        "instrumentedVideoActionBarMatcherEvents": sum(event["videoActionBarMatcher"] for event in layout_events),
        "instrumentedLayoutWithDataEvents": sum(event["videoDataPresent"] for event in layout_events),
        "privacyNote": "Counts only; no IDs, URLs, account data, exception text, or raw log lines are emitted.",
        "interpretationLimit": "Debug logging must be enabled. Zero log events do not prove a hook did not run.",
        "latencyNote": "Use the built-in RYD statistics category for fetch count, failures, rate limits, and response times.",
    }


def self_test() -> None:
    fixture = """D/RYD: New video ID: dQw4w9WgXcQ playerType: regular
D/RYD: Prefetching RYD for video: dQw4w9WgXcQ
D/RYD: Fetching votes for: dQw4w9WgXcQ
I/RYD: fetchVotes failure token=secret-fixture user@example.invalid
D/RYD: API rate limit was hit. Stopping API calls for the next 600 seconds
D/RYD: Ignoring api call fetchVotes as rate limit is in effect
D/RYD: RYD conversion context: |video_action_bar.e|segmented_like_dislike_button.e
D/RYD: RYD conversion context: |unrelated_component.e
D/RYD: Authorization: Bearer fixture-secret-value
I/ReForgeRydDiag: hook current_loaded id_present=true player_type=REGULAR
I/ReForgeRydDiag: hook prefetch_fetch_start id_present=true
I/ReForgeRydDiag: fetch calls=4 failures=1 rate_limits=0 elapsed_ms=37 http_status=200 outcome=response
I/ReForgeRydDiag: fetch calls=5 failures=2 rate_limits=1 elapsed_ms=12 http_status=429 outcome=rate_limit
I/ReForgeRydDiag: layout rolling=true regular_action=true video_action_bar=true shorts_dislike=false reel_dislike=false data_present=true
"""
    report = summarize(fixture.splitlines())
    rendered = json.dumps(report, sort_keys=True)
    assert report["videoIdHookEvents"] == 1
    assert report["prefetchHookEvents"] == 1
    assert report["fetchStartLogEvents"] == 1
    assert report["fetchExceptionLogEvents"] == 1
    assert report["rateLimitResponseLogEvents"] == 1
    assert report["rateLimitBackoffSkipLogEvents"] == 1
    assert report["lithoConversionContextLogEvents"] == 2
    assert report["contextsContainingPinnedRegularActionMatcher"] == 1
    assert report["instrumentedCurrentVideoHookEvents"] == 1
    assert report["instrumentedPrefetchHookEvents"] == 1
    assert report["instrumentedFetchSampleCount"] == 2
    assert report["latestInstrumentedFetchSample"] == {
        "fetchCalls": 5, "failures": 2, "rateLimits": 1, "elapsedMs": 12,
        "httpStatus": 429, "outcome": "rate_limit",
    }
    assert report["instrumentedFetchElapsedMs"] == {"min": 12, "max": 37, "average": 24}
    assert report["instrumentedRegularActionMatcherEvents"] == 1
    assert report["instrumentedLayoutWithDataEvents"] == 1
    for secret in ("dQw4w9WgXcQ", "secret-fixture", "user@example.invalid", "fixture-secret-value"):
        assert secret not in rendered
    print("RYD log summary self-check passed: event counts and privacy-safe output.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, help="Locally exported UTF-8 ReVanced debug log")
    parser.add_argument("--self-test", action="store_true", help="Run offline synthetic-input checks")
    parser.add_argument("--stdin", action="store_true", help="Read a bounded sanitized-tag stream from standard input")
    args = parser.parse_args()

    if args.self_test:
        self_test()
        return 0
    if args.stdin and args.log is not None:
        parser.error("use either a log file or --stdin, not both")
    if args.stdin:
        text = sys.stdin.read(MAX_INPUT_BYTES + 1)
        if len(text.encode("utf-8", errors="replace")) > MAX_INPUT_BYTES:
            parser.error("diagnostic input exceeds the 20 MiB safety limit")
        print(json.dumps(summarize(text.splitlines()), indent=2, sort_keys=True, ensure_ascii=True))
        return 0
    if args.log is None:
        parser.error("a log file is required unless --self-test or --stdin is used")
    try:
        if args.log.stat().st_size > MAX_INPUT_BYTES:
            parser.error("diagnostic input exceeds the 20 MiB safety limit")
        with args.log.open("r", encoding="utf-8", errors="replace") as source:
            print(json.dumps(summarize(source), indent=2, sort_keys=True, ensure_ascii=True))
    except OSError:
        parser.error("diagnostic input could not be read")
    return 0


if __name__ == "__main__":
    sys.exit(main())
