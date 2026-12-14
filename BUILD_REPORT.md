# Build report

**Updated:** 2026-12-14 (Asia/Kolkata)

## Current state

Release Candidate 3 is a signed, structurally verified local APK candidate. It has not been installed or tested on a physical Android device, and it has not been uploaded to the private delivery repository or authorized for distribution. Release Candidates 1 and 2 remain unchanged.

At RC3 build time, the public source repository's main branch pointed to commit `2f94992badb8c56baa807a071ef622ba485f84f9`. PR [#1](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/1) merged the updater integration and security hardening; PR [#2](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/2) fixed the patch build script line endings. Main validation run [49235674754](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674754) passed updater core security checks, Android installer adapter compilation, signing-environment policy checks, backup verification-only fixtures, and helper syntax checks.

The protected patch-bundle signing run [49235674762](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49235674762) completed successfully after its owner-approved deployment gate. The PGP-signed and Sigstore-attested bundle was accepted by official ReVanced CLI 6.0.0 with signature and provenance verification enabled and no bypass. Its pinned ReVanced Patches source is version `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, from the developer-designated GitLab repository, under GNU GPL version 3.

## Release candidates

| Candidate | YouTube | Version code | Patches | SHA-256 | Status |
| --- | --- | ---: | ---: | --- | --- |
| RC 3 | 20.40.45 | 2000000029 | 65 | `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445` | Signed local candidate; device test pending |
| RC 2 | 20.40.45 | 2000000002 | 65 | `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678` | Preserved unchanged; device test pending |
| RC 1 | 20.40.45 | 2000000001 | 64 | `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6` | Preserved unchanged; device test pending |

RC 3 package identity is `app.youtube.reforge` / `YouTube ReForge`. Independent checks confirmed APK Signature Scheme v3 and the existing release certificate SHA-256 `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`. The manifest declares Android API 28 (Android 9) as its minimum. The original verified source and output each contain `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`; patched native libraries match the source. These checks do not establish physical-device compatibility.

The APK passed ZIP integrity, package/version/SDK/brand checks, native-library comparison, certificate verification, updater bytecode and manifest checks, and a 65-patch log/provenance consistency check. Its SHA-256 and signing certificate match the website metadata. No source APK or modified APK was transferred to GitHub.

## Updater and delivery

RC 3 embeds the private-delivery updater with its configured public GitHub App client identifier and the API-verified private repository target. The client identifier and repository target were confirmed in the signed build overlay and APK bytecode. Updater code performs authenticated Device Flow, signed metadata verification, package/version/certificate/device policy checks, digest validation, anti-downgrade checks, and Android package-installer handoff.

The updater is **not operationally verified**. Live Device Flow authorization, private release reads, release asset retrieval, and Android installation have not been exercised. The private delivery repository has no APK release asset. No APK has been uploaded or distributed.

The public site is live at [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). Website PR [#4](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/pull/4) updated its candidate status and metadata without adding a binary or download URL. Pages deployment run [49241522282](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/actions/runs/49241522282) completed successfully; the HTTPS release metadata returns HTTP 200 and reports RC 3 as untested, unavailable for download, and not authorized for public distribution.

## Remaining verification

Android 9 / API 28 is the verified manifest minimum only. Runtime installation, playback, Google login, GmsCore behavior, background playback, Shorts, SponsorBlock, Return YouTube Dislike, updater authentication, and update installation remain untested on a real device. Use [DEVICE_TEST_PLAN.md](DEVICE_TEST_PLAN.md) for the short smoke checklist.

Before any release, the owner must perform the physical-device smoke test and separately authorize any transfer of the proprietary APK to the private delivery repository. Until then, the website intentionally provides no APK download.
