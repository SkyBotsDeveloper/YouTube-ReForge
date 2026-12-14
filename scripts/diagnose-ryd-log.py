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
import sys
from pathlib import Path
from typing import Iterable

MAX_INPUT_BYTES = 20 * 1024 * 1024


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

    for line in lines:
        lowered = line.casefold()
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
    for secret in ("dQw4w9WgXcQ", "secret-fixture", "user@example.invalid", "fixture-secret-value"):
        assert secret not in rendered
    print("RYD log summary self-check passed: event counts and privacy-safe output.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", nargs="?", type=Path, help="Locally exported UTF-8 ReVanced debug log")
    parser.add_argument("--self-test", action="store_true", help="Run offline synthetic-input checks")
    args = parser.parse_args()

    if args.self_test:
        self_test()
        return 0
    if args.log is None:
        parser.error("a log file is required unless --self-test is used")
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
