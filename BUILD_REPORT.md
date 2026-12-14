# Build report

**Updated:** 2026-12-14 (Asia/Kolkata)

## Current state

Release Candidate 3 is a signed, structurally verified local APK candidate. It installed and launched on a Samsung Galaxy A55 (SM-A556E, Android 17 / API 37, arm64-v8a). The owner confirmed normal video and music playback, seeking, Shorts, locked-screen background audio, SponsorBlock promotion skipping, quality and speed selection, fullscreen playback, Google sign-in through official GmsCore, and authenticated playback. No ads appeared in the tested sessions on this device; that is not a guarantee for other videos or devices. Return YouTube Dislike has a known issue: its dislike count did not appear under the final settings despite a successful owner-side API query for valid data. Root cause remains undetermined. Settings persistence, long-duration stability, and updater behavior remain unverified. RC 3 has not been uploaded to the private delivery repository or authorized for distribution. Release Candidates 1 and 2 remain unchanged.

At RC3 build time, the public source repository's main branch pointed to commit `2f94992badb8c56baa807a071ef622ba485f84f9`. PR [#1](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/1) merged the updater integration and security hardening; PR [#2](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/2) fixed the patch build script line endings. Main validation run [49235674754](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674754) passed updater core security checks, Android installer adapter compilation, signing-environment policy checks, backup verification-only fixtures, and helper syntax checks.

The protected patch-bundle signing run [49235674762](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674762) completed successfully after its owner-approved deployment gate. The PGP-signed and Sigstore-attested bundle was accepted by official ReVanced CLI 6.0.0 with signature and provenance verification enabled and no bypass. Its pinned ReVanced Patches source is version `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, from the developer-designated GitLab repository, under GNU GPL version 3.

## RYD and playback investigation

The owner tested an affected public video against the Return YouTube Dislike API and received HTTP 200, a matching video ID, `deleted: false`, and a positive dislike count. This confirms data existed for that query, not that RC3 fetched or rendered it. The exact corresponding-source archive for the trusted RC3 patch bundle was verified against its recorded SHA-256. Its RYD patch depends on the YouTube video-ID patch, injects `newVideoLoaded` and `preloadVideoId` hooks, and the bundled integration uses `segmented_like_dislike_button.e` for the regular action-button context. RC3's DEX contains this same marker and the RYD hook methods. The earlier `.eml` comparison used a different archived integration revision and does not indicate a mismatch.

RC3 includes the official RYD statistics screen when ReVanced debugging is enabled. It reports fetch count, failures, rate limits, and last/average/minimum/maximum response times. The build log confirms both `Enable debugging` and `Return YouTube Dislike` applied. Current on-device values were not available: the read-only ADB probe stalled without a connected-device listing, and local `diagnose-device-log.py` only summarizes crash/ANR evidence. The new offline `scripts/diagnose-ryd-log.py` emits only privacy-safe counts and whether debug conversion contexts match the pinned `.e` marker; it never prints IDs or log lines. No runtime RYD hook was modified.

The root cause remains unresolved because no current device counters or conversion-context observations have been collected. The laptop-side API success does not establish app-side HTTPS success. Earlier RYD display with Spoof app version targeting 20.05.46 is an association, not a fix. The current working state remains Google signed in, Spoof video streams OFF, and Spoof app version OFF; the observed buffering with stream spoofing ON remains unexplained. The official Patches API reports stable v6.2.1 without an RYD-specific change, but its matching source and artifact trust chain are not verified here. RC3 and its signing identity remain unchanged; no rebuild is proposed.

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
