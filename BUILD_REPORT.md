# Build report

**Updated:** 2026-12-16 (Asia/Kolkata)

## Current state

Release Candidate 3 is a signed, structurally verified local APK candidate. It installed and launched on a Samsung Galaxy A55 (SM-A556E, Android 17 / API 37, arm64-v8a). The owner confirmed normal video and music playback, seeking, Shorts, locked-screen background audio, SponsorBlock promotion skipping, quality and speed selection, fullscreen playback, Google sign-in through official GmsCore, and authenticated playback. No ads appeared in the tested sessions on this device; that is not a guarantee for other videos or devices. Return YouTube Dislike has a known issue: its dislike count did not appear under the final settings despite a successful owner-side API query for valid data. Root cause remains undetermined. Settings persistence, long-duration stability, and updater behavior remain unverified. RC 3 has not been uploaded to the private delivery repository or authorized for distribution. Release Candidates 1 and 2 remain unchanged.

At RC3 build time, the public source repository's main branch pointed to commit `2f94992badb8c56baa807a071ef622ba485f84f9`. PR [#1](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/1) merged the updater integration and security hardening; PR [#2](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/2) fixed the patch build script line endings. Main validation run [49235674754](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674754) passed updater core security checks, Android installer adapter compilation, signing-environment policy checks, backup verification-only fixtures, and helper syntax checks.

The protected patch-bundle signing run [49235674762](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674762) completed successfully after its owner-approved deployment gate. The PGP-signed and Sigstore-attested bundle was accepted by official ReVanced CLI 6.0.0 with signature and provenance verification enabled and no bypass. Its pinned ReVanced Patches source is version `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, from the developer-designated GitLab repository, under GNU GPL version 3.

## RYD and playback investigation

The owner tested an affected public video against the Return YouTube Dislike API and received HTTP 200, a matching video ID, `deleted: false`, and a positive dislike count. This confirms data existed for that query, not that RC3 fetched or rendered it. The exact corresponding-source archive for the trusted RC3 patch bundle was verified against its recorded SHA-256. Its RYD patch depends on the YouTube video-ID patch, injects `newVideoLoaded` and `preloadVideoId` hooks, and the bundled integration uses `segmented_like_dislike_button.e` for the regular action-button context. RC3's DEX contains this same marker and the RYD hook methods. The earlier `.eml` comparison used a different archived integration revision and does not indicate a mismatch.

RC3 includes the official RYD statistics screen when ReVanced debugging is enabled. It reports fetch count, failures, rate limits, and last/average/minimum/maximum response times. The build log confirms both `Enable debugging` and `Return YouTube Dislike` applied. Current on-device values were not available: the read-only ADB probe stalled without a connected-device listing, and local `diagnose-device-log.py` only summarizes crash/ANR evidence. The new offline `scripts/diagnose-ryd-log.py` emits only privacy-safe counts and whether debug conversion contexts match the pinned `.e` marker; it never prints IDs or log lines. No runtime RYD hook was modified.

The root cause remains unresolved because no current device counters or conversion-context observations have been collected. The laptop-side API success does not establish app-side HTTPS success. Earlier RYD display with Spoof app version targeting 20.05.46 is an association, not a fix. The current working state remains Google signed in, Spoof video streams OFF, and Spoof app version OFF; the observed buffering with stream spoofing ON remains unexplained. The official Patches API reports stable v6.2.1 without an RYD-specific change, but its matching source and artifact trust chain are not verified here. RC3 and its signing identity remain unchanged; no rebuild is proposed.

## 2026-12-15 diagnostic candidate and host check

The current execution host has the existing Platform Tools 37.0.3. A bounded `adb devices -l` probe exits normally but lists no device; Windows currently exposes no present Samsung/Android/ADB USB node. The managed command boundary does not retain the ADB daemon between commands, so later probes start a fresh daemon. This host cannot retrieve phone counters or logcat now. No account state, settings, screen, or raw logs were read.

Added an opt-in, isolated source overlay at [scripts/apply-reforge-ryd-diagnostics.py](scripts/apply-reforge-ryd-diagnostics.py), plus [scripts/collect-ryd-diagnostics.py](scripts/collect-ryd-diagnostics.py) and expanded [scripts/diagnose-ryd-log.py](scripts/diagnose-ryd-log.py). The overlay is pinned to the trusted ReVanced Patches `6.1.0` commit and emits only fetch counts, failures, rate limits, elapsed time, HTTP status, hook-presence flags, and allowlisted layout-match booleans under `ReForgeRydDiag`. Layout samples are deduplicated and capped at the 64 possible boolean combinations per process, avoiding per-render log spam. The collector accepts exactly one authorized ADB device, requests only that tag, bounds output and time, keeps serial and raw lines in memory, and emits only the JSON summary. No diagnostic overlay is enabled in normal builds.

An earlier revision of the overlay was applied to the two relevant files extracted from the SHA-256-verified RC3 corresponding-source archive. The current deduplicating revision passed fixture tests and was applied to the freshly fetched pinned source in the unprivileged PR #9 cloud build [49404360329](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49404360329); Gradle reported `BUILD SUCCESSFUL`. The workflow skipped signing and artifact upload for this pull request. This verifies source compilation only: no signed bundle or APK was produced or retained, and the overlay has not run on a device. RC3, its key, settings, and working playback configuration are unchanged. The cloud patch workflow supports an explicit diagnostic-candidate input, compiles relevant PRs without uploading artifacts, and leaves protected main-branch signing unchanged.

Current official metadata still reports ReVanced Patches `v6.2.1`, whose changelog lists a YouTube layout-filter fix and a Spoof video streams Reel-client fix, but no RYD fix. The official GitLab tags page still exposes `v6.1.0` and `v6.1.1-dev.4`, not a matching `v6.2.1` source tag. This host's DNS cannot resolve `api.revanced.app` or `gitlab.com`, so the `6.2.1` bundle, upstream signature, complete catalog, source commit, and CLI compatibility could not be independently verified here. It is not adopted. The trusted `6.1.0` source, bundle, and RC3 remain the verified chain.

Static inspection of RC3's binary manifest found 25 launcher aliases, exactly one enabled. The APK therefore declares one active ReForge launcher entry. GmsCore is a separate companion package and may have its own icon. This does not verify the Samsung launcher display/cache because no device is visible to this host.

## Release candidates

| Candidate | YouTube | Version code | Patches | SHA-256 | Status |
| --- | --- | ---: | ---: | --- | --- |
| RC 3 | 20.40.45 | 2000000029 | 65 | `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445` | Signed local candidate; partial device smoke passed |
| RC 2 | 20.40.45 | 2000000002 | 65 | `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678` | Preserved unchanged; device test pending |
| RC 1 | 20.40.45 | 2000000001 | 64 | `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6` | Preserved unchanged; device test pending |

RC 3 package identity is `app.youtube.reforge` / `YouTube ReForge`. Independent checks confirmed APK Signature Scheme v3 and the existing release certificate SHA-256 `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`. The manifest declares Android API 28 (Android 9) as its minimum. The original verified source and output each contain `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`; patched native libraries match the source. These checks do not establish physical-device compatibility.

The APK passed ZIP integrity, package/version/SDK/brand checks, native-library comparison, certificate verification, updater bytecode and manifest checks, and a 65-patch log/provenance consistency check. Its SHA-256 and signing certificate match the website metadata. No source APK or modified APK was transferred to GitHub.

## Updater and delivery

RC 3 embeds the private-delivery updater with its configured public GitHub App client identifier and the API-verified private repository target. The client identifier and repository target were confirmed in the signed build overlay and APK bytecode. Updater code performs authenticated Device Flow, signed metadata verification, package/version/certificate/device policy checks, digest validation, anti-downgrade checks, and Android package-installer handoff.

The updater is **not operationally verified**. Live Device Flow authorization, private release reads, release asset retrieval, and Android installation have not been exercised. The private delivery repository has no APK release asset. No APK has been uploaded or distributed.

The public site is at [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). Its release metadata describes RC 3 as partially device tested, unavailable for download, and not authorized for public distribution. No APK is hosted there.

## Remaining verification

Android 9 / API 28 remains the verified manifest minimum only; physical device evidence is limited to one Samsung Galaxy A55 on Android 17 / API 37. ADB verified successful installation, package version, app process, and no recorded crash or ANR. The owner also confirmed SponsorBlock promotion skipping, quality/speed selection, fullscreen, Google sign-in with official GmsCore, and authenticated playback using Spoof video streams OFF and Spoof app version OFF. The RYD dislike-count issue is observed but its cause is not established. ReVanced Settings persistence, long-duration stability, live updater authentication, and update installation remain unverified. See [DEVICE_TEST_PLAN.md](DEVICE_TEST_PLAN.md).

Before any release, complete the remaining RYD, settings-persistence, long-duration, and updater checks and separately authorize any transfer of the proprietary APK to the private delivery repository. Until then, the website intentionally provides no APK download.

## Authorized diagnostic R1 ADB attempt — 2026-12-16

The owner authorized an in-place diagnostic install on a Samsung Galaxy A55 (SM-A556E, Android 17 / API 37, arm64-v8a). Before installation, the local APK package, versionCode, SHA-256, v3 signature and persistent release-certificate identity were checked; the candidate declares minSdk 28 and contains the four verified ABIs. The diagnostic APK SHA-256 was `16d4c251f0f0148167df5bb450982d1e3741a72c950d3a579cd65a1a7b613a9e`. `adb install -r` succeeded. The app's first-install time and app ID remained unchanged.

The first generic HTTPS intent resolved to Android's ResolverActivity and was not counted as an in-app video launch. A second attempt used the app's exported YouTube URL alias explicitly; ActivityManager returned `Status: ok`, resolved to the app's MainActivity, and the process remained alive. The privacy-filtered RYD collector returned zero hook, fetch, error, rate-limit, and layout events. This headless launch does not prove playback began. Zero events cannot distinguish an RYD preference gate, a hook not firing, a skipped request, or a render issue. No root cause or code fix is established; no runtime hook was changed. No raw logs, video IDs, URLs, account data, or credentials were retained or emitted.

After the diagnostic run, the same-signer non-diagnostic recovery v34 APK was reverified by SHA-256 and signature and installed with `adb install -r`. Package versionCode remained `2000000034`; first-install time and app ID were preserved. The recovery app then launched successfully, remained alive, and had zero sanitized fatal-crash and ANR counts. RC3 remains byte-for-byte unchanged at SHA-256 `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445`. No APK was published or uploaded.
