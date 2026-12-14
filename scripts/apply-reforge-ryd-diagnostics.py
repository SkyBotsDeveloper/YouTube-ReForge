#!/usr/bin/env python3
"""Apply a privacy-limited RYD diagnostic overlay to a pinned source checkout.

This is an isolated diagnostic candidate, not part of normal ReForge builds.
It writes aggregate counters, hook-presence booleans, and layout-match booleans
under the dedicated Android log tag ``ReForgeRydDiag``. It never logs video IDs,
URLs, labels, response bodies, account data, or exception text.
"""

from __future__ import annotations

import argparse
import hashlib
import json
import re
import sys
from pathlib import Path
from typing import Callable

PINNED_COMMIT = "015fe10a23ea5b919a3fda6e7da2c176517ae75d"
PINNED_VERSION = "6.1.0"
TAG = "ReForgeRydDiag"
API_REL = Path(
    "extensions/youtube/src/main/java/app/revanced/extension/youtube/"
    "returnyoutubedislike/requests/ReturnYouTubeDislikeAPI.java"
)
HOOK_REL = Path(
    "extensions/youtube/src/main/java/app/revanced/extension/youtube/"
    "patches/ReturnYouTubeDislikePatch.java"
)


class OverlayError(ValueError):
    pass


def _replace_once(text: str, old: str, new: str, label: str) -> str:
    count = text.count(old)
    if count != 1:
        raise OverlayError(f"Expected exactly one {label} anchor; found {count}.")
    return text.replace(old, new, 1)


def _add_log_import(text: str) -> str:
    imported = "import android.util.Log;\n"
    if imported.rstrip() in text:
        return text
    match = re.search(r"(?m)^package [^\n]+;\n", text)
    if match is None:
        raise OverlayError("Java package declaration is missing.")
    return text[: match.end()] + "\n" + imported + text[match.end() :]


def _add_import(text: str, import_line: str) -> str:
    imported = import_line + "\n"
    if imported.rstrip() in text:
        return text
    match = re.search(r"(?m)^package [^\n]+;\n", text)
    if match is None:
        raise OverlayError("Java package declaration is missing.")
    return text[: match.end()] + "\n" + imported + text[match.end() :]


def transform_api(text: str) -> str:
    text = _add_log_import(text)
    text = _replace_once(
        text,
        "private static void updateRateLimitAndStats(long timeNetworkCallStarted, boolean connectionError, boolean rateLimitHit) {",
        "private static void updateRateLimitAndStats(long timeNetworkCallStarted, boolean connectionError, boolean rateLimitHit, int httpStatus) {",
        "statistics method signature",
    )
    text = _replace_once(
        text,
        "        } else {\n            fetchCallResponseTimeLast = responseTimeOfFetchCall;\n            lastApiCallFailed = false;\n        }\n    }",
        "        } else {\n            fetchCallResponseTimeLast = responseTimeOfFetchCall;\n            lastApiCallFailed = false;\n        }\n"
        f'        Log.i("{TAG}", "fetch calls=" + fetchCallCount\n'
        '                + " failures=" + fetchCallNumberOfFailures\n'
        '                + " rate_limits=" + numberOfRateLimitRequestsEncountered\n'
        '                + " elapsed_ms=" + responseTimeOfFetchCall\n'
        '                + " http_status=" + httpStatus\n'
        '                + " outcome=" + (rateLimitHit ? "rate_limit" : connectionError ? "failure" : "response"));\n'
        "    }",
        "statistics completion block",
    )
    method_start_marker = "public static RYDVoteData fetchVotes(String videoId) {"
    next_method_marker = "\n    }\n\n    /**\n     * @return The newly created and registered user ID."
    start = text.find(method_start_marker)
    if start < 0 or text.find(method_start_marker, start + 1) >= 0:
        raise OverlayError("Expected exactly one pinned fetchVotes method.")
    end = text.find(next_method_marker, start)
    if end < 0:
        raise OverlayError("Pinned fetchVotes method terminator was not found.")
    method_end = end + len("\n    }")
    method = text[start:method_end]
    method = _replace_once(
        method,
        "        final long timeNetworkCallStarted = System.currentTimeMillis();\n\n        try {",
        "        final long timeNetworkCallStarted = System.currentTimeMillis();\n"
        "        int responseCodeForDiagnostics = -1;\n\n        try {",
        "fetch timer initialization",
    )
    method = _replace_once(
        method,
        "            final int responseCode = connection.getResponseCode();",
        "            final int responseCode = connection.getResponseCode();\n"
        "            responseCodeForDiagnostics = responseCode;",
        "HTTP response status capture",
    )
    for old, new, label in (
        (
            "updateRateLimitAndStats(timeNetworkCallStarted, false, true);",
            "updateRateLimitAndStats(timeNetworkCallStarted, false, true, responseCodeForDiagnostics);",
            "rate-limit statistics call",
        ),
        (
            "updateRateLimitAndStats(timeNetworkCallStarted, false, false);",
            "updateRateLimitAndStats(timeNetworkCallStarted, false, false, responseCodeForDiagnostics);",
            "successful-response statistics call",
        ),
        (
            "updateRateLimitAndStats(timeNetworkCallStarted, true, false);",
            "updateRateLimitAndStats(timeNetworkCallStarted, true, false, responseCodeForDiagnostics);",
            "failed-response statistics call",
        ),
    ):
        method = _replace_once(method, old, new, label)
    method = _replace_once(
        method,
        '        Logger.printDebug(() -> "Fetching votes for: " + videoId);',
        f'        Log.i("{TAG}", "fetch start");',
        "identifier-bearing fetch log",
    )
    method = _replace_once(
        method,
        '                    Logger.printDebug(() -> "Voting data fetched: " + votingData);',
        f'                    Log.i("{TAG}", "response parse=success");',
        "identifier-bearing parsed-data log",
    )
    method = _replace_once(
        method,
        '                    Logger.printException(() -> "Failed to parse video: " + videoId + " JSON: " + json, ex);',
        f'                    Log.i("{TAG}", "response parse=failure");',
        "identifier-bearing JSON error log",
    )
    method = _replace_once(
        method,
        '            Logger.printException(() -> "fetchVotes failure", ex);',
        f'            Log.i("{TAG}", "fetch exception");',
        "fetch exception log",
    )
    return text[:start] + method + text[method_end:]


def transform_hooks(text: str) -> str:
    text = _add_log_import(text)
    text = _add_import(text, "import java.util.HashSet;")
    text = _add_import(text, "import java.util.Set;")
    text = _replace_once(
        text,
        "public class ReturnYouTubeDislikePatch {",
        "public class ReturnYouTubeDislikePatch {\n"
        "    private static final Set<String> reforgeDiagnosticLayoutSamples = new HashSet<>();\n"
        "\n"
        "    private static void logReforgeDiagnosticLayout(boolean rolling, String context) {\n"
        "        boolean regularAction = context.contains(\"segmented_like_dislike_button.e\");\n"
        "        boolean videoActionBar = context.contains(\"video_action_bar.e\");\n"
        "        boolean shortsDislike = context.contains(\"shorts_dislike_button.e\");\n"
        "        boolean reelDislike = context.contains(\"reel_dislike_button.e\");\n"
        "        boolean dataPresent = currentVideoData != null;\n"
        "        String sample = \"layout rolling=\" + rolling\n"
        "                + \" regular_action=\" + regularAction\n"
        "                + \" video_action_bar=\" + videoActionBar\n"
        "                + \" shorts_dislike=\" + shortsDislike\n"
        "                + \" reel_dislike=\" + reelDislike\n"
        "                + \" data_present=\" + dataPresent;\n"
        "        synchronized (reforgeDiagnosticLayoutSamples) {\n"
        "            if (reforgeDiagnosticLayoutSamples.size() < 64\n"
        "                    && reforgeDiagnosticLayoutSamples.add(sample)) {\n"
        f'                Log.i("{TAG}", sample);\n'
        "            }\n"
        "        }\n"
        "    }",
        "diagnostic class insertion point",
    )
    text = _replace_once(
        text,
        '            if (Settings.RYD_ENABLED.get()) { // FIXME: Remove this.\n'
        '                Logger.printDebug(() -> "RYD conversion context: " + conversionContext);\n'
        "            }",
        '            if (conversionContextString.contains("like") || conversionContextString.contains("action_bar")) {\n'
        "                logReforgeDiagnosticLayout(isRollingNumber, conversionContextString);\n"
        '            }',
        "raw conversion-context log",
    )
    text = _replace_once(
        text,
        '            Logger.printDebug(() -> "Prefetching RYD for video: " + videoId);',
        f'            Log.i("{TAG}", "hook prefetch_fetch_start id_present=" + (videoId != null && !videoId.isEmpty()));',
        "identifier-bearing prefetch log",
    )
    text = _replace_once(
        text,
        '                Logger.printDebug(() -> "Waiting for prefetch to complete: " + videoId);',
        f'                Log.i("{TAG}", "hook prefetch_wait");',
        "identifier-bearing prefetch wait log",
    )
    text = _replace_once(
        text,
        '            Logger.printDebug(() -> "New video ID: " + videoId + " playerType: " + currentPlayerType);',
        f'            Log.i("{TAG}", "hook current_loaded id_present=" + (videoId != null && !videoId.isEmpty())\n'
        '                    + " player_type=" + currentPlayerType);',
        "identifier-bearing current-video log",
    )
    return text


def _within(root: Path, relative: Path) -> Path:
    path = root / relative
    if path.is_symlink():
        raise OverlayError(f"Refusing to modify a symlink: {relative.as_posix()}")
    try:
        path.resolve().relative_to(root.resolve())
    except ValueError as exc:
        raise OverlayError(f"Source path escapes the checkout: {relative.as_posix()}") from exc
    if not path.is_file():
        raise OverlayError(f"Pinned source file is missing: {relative.as_posix()}")
    return path


def apply_overlay(source_root: Path, source_commit: str) -> dict[str, object]:
    if source_commit.lower() != PINNED_COMMIT:
        raise OverlayError("Diagnostic overlay is pinned to the verified 6.1.0 source commit only.")
    root = source_root.resolve(strict=True)
    if not root.is_dir():
        raise OverlayError("Source root must be a directory.")
    updates: list[dict[str, str]] = []
    for relative, transform in ((API_REL, transform_api), (HOOK_REL, transform_hooks)):
        path = _within(root, relative)
        before = path.read_bytes()
        try:
            source = before.decode("utf-8")
        except UnicodeDecodeError as exc:
            raise OverlayError(f"Pinned Java source is not UTF-8: {relative.as_posix()}") from exc
        after = transform(source).encode("utf-8")
        if before == after:
            raise OverlayError(f"Diagnostic overlay made no change to {relative.as_posix()}.")
        path.write_bytes(after)
        updates.append({
            "path": relative.as_posix(),
            "beforeSha256": hashlib.sha256(before).hexdigest(),
            "afterSha256": hashlib.sha256(after).hexdigest(),
        })
    return {
        "schema": "youtube-reforge-ryd-diagnostic-overlay/v1",
        "candidateOnly": True,
        "upstream": {
            "repository": "https://gitlab.com/ReVanced/revanced-patches",
            "version": PINNED_VERSION,
            "commit": PINNED_COMMIT,
        },
        "logTag": TAG,
        "dataPolicy": "Counts, timing, HTTP status, event names and layout-presence booleans only; no IDs, URLs, labels, response bodies, account data, or exception text.",
        "files": updates,
    }


def _fixture_api() -> str:
    return '''package sample;
import app.revanced.extension.shared.Logger;
class ReturnYouTubeDislikeAPI {
    private static int fetchCallCount, fetchCallNumberOfFailures, numberOfRateLimitRequestsEncountered;
    private static void updateRateLimitAndStats(long timeNetworkCallStarted, boolean connectionError, boolean rateLimitHit) {
        long responseTimeOfFetchCall = 10;
        if (connectionError) {
            fetchCallNumberOfFailures++;
        } else if (rateLimitHit) {
            numberOfRateLimitRequestsEncountered++;
        } else {
            fetchCallResponseTimeLast = responseTimeOfFetchCall;
            lastApiCallFailed = false;
        }
    }
    private static long fetchCallResponseTimeLast; private static boolean lastApiCallFailed;
    public static RYDVoteData fetchVotes(String videoId) {
        Logger.printDebug(() -> "Fetching votes for: " + videoId);
        final long timeNetworkCallStarted = System.currentTimeMillis();

        try {
            final int responseCode = connection.getResponseCode();
            if (checkIfRateLimitWasHit(responseCode)) {
                updateRateLimitAndStats(timeNetworkCallStarted, false, true);
                return null;
            }
            if (responseCode == HTTP_STATUS_CODE_SUCCESS) {
                try {
                    RYDVoteData votingData = new RYDVoteData(json);
                    updateRateLimitAndStats(timeNetworkCallStarted, false, false);
                    Logger.printDebug(() -> "Voting data fetched: " + votingData);
                    return votingData;
                } catch (JSONException ex) {
                    Logger.printException(() -> "Failed to parse video: " + videoId + " JSON: " + json, ex);
                }
            }
        } catch (Exception ex) {
            Logger.printException(() -> "fetchVotes failure", ex);
        }
        updateRateLimitAndStats(timeNetworkCallStarted, true, false);
    }

    /**
     * @return The newly created and registered user ID.
     */
}'''


def _fixture_hooks() -> str:
    return '''package sample;
import app.revanced.extension.shared.Logger;
public class ReturnYouTubeDislikePatch {
    void onLitho(Object conversionContext, CharSequence original, boolean isRollingNumber) {
            String conversionContextString = conversionContext.toString();
            if (Settings.RYD_ENABLED.get()) { // FIXME: Remove this.
                Logger.printDebug(() -> "RYD conversion context: " + conversionContext);
            }
    }
    void preloadVideoId(String videoId) {
            Logger.printDebug(() -> "Prefetching RYD for video: " + videoId);
                Logger.printDebug(() -> "Waiting for prefetch to complete: " + videoId);
    }
    void newVideoLoaded(String videoId) {
            Logger.printDebug(() -> "New video ID: " + videoId + " playerType: " + currentPlayerType);
    }
}'''


def self_test() -> None:
    api = transform_api(_fixture_api())
    hooks = transform_hooks(_fixture_hooks())
    for output in (api, hooks):
        assert f'"{TAG}"' in output
        assert "videoId);" not in output
        assert "RYD conversion context: " not in output
    assert "http_status=" in api and "rate_limits=" in api and "elapsed_ms=" in api
    assert "regular_action=" in hooks and "video_action_bar=" in hooks
    assert "id_present=" in hooks
    assert "reforgeDiagnosticLayoutSamples.add(sample)" in hooks
    assert "reforgeDiagnosticLayoutSamples.size() < 64" in hooks
    assert "conversionContext.toString()" in hooks
    assert "Log.i(\"ReForgeRydDiag\", sample)" in hooks
    assert "Log.i(\"ReForgeRydDiag\", conversionContext" not in hooks
    try:
        _replace_once("anchor anchor", "anchor", "replacement", "duplicate test")
    except OverlayError:
        pass
    else:
        raise AssertionError("Duplicate source anchor was not rejected.")
    try:
        apply_overlay(Path.cwd(), "0" * 40)
    except OverlayError:
        pass
    else:
        raise AssertionError("Unexpected source commit was not rejected.")
    print("RYD diagnostic overlay self-test passed: strict anchors, version pin, PII-free templates, and deduplicated layout samples.")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, help="Root of the extracted official revanced-patches source")
    parser.add_argument("--source-commit", default=PINNED_COMMIT, help=argparse.SUPPRESS)
    parser.add_argument("--manifest", type=Path, help="Optional JSON record of the modified source files")
    parser.add_argument("--self-test", action="store_true", help="Run harmless fixture regression tests")
    args = parser.parse_args()
    if args.self_test:
        self_test()
        return 0
    if args.source_root is None:
        parser.error("--source-root is required unless --self-test is used")
    try:
        manifest = apply_overlay(args.source_root, args.source_commit)
        rendered = json.dumps(manifest, indent=2, sort_keys=True) + "\n"
        if args.manifest:
            args.manifest.parent.mkdir(parents=True, exist_ok=True)
            args.manifest.write_text(rendered, encoding="utf-8")
        print(rendered, end="")
    except (OSError, OverlayError) as exc:
        print(f"RYD diagnostic overlay rejected: {exc}", file=sys.stderr)
        return 2
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
