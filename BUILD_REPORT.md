# Build report

**Updated:** 2026-12-13 (Asia/Kolkata)

## Current state

Release Candidate 2 remains preserved as a signed, structurally checked local candidate. It has not been tested on a physical Android device and is not available for public download. RC 1 remains unchanged. No RC 3 has been built.

The latest source branch is PR [#1](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/1), now ready for owner review. CI runs [49126122166](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49126122166) and [49126622508](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49126622508) passed; the latter validated source commit `78988d272a62cce70b9e96e42e991af136bde25b` with updater-core security checks, updater build-configuration regression checks, website validation, and Android adapter compilation against API 34. These checks do not constitute device runtime testing.

## Release Candidate 2

- **SHA-256:** `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`
- **Package / label:** `app.youtube.reforge` / `YouTube ReForge`
- **YouTube version:** `20.40.45`
- **Version code:** `2000000002`
- **Minimum Android:** API 28 (Android 9), as declared by the verified manifest
- **Native ABIs:** `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`
- **Signature:** Android APK Signature Scheme v3 verification passed with the project's existing release certificate
- **Patch count:** 64 compatible ReVanced patches plus the ReForge updater extension

The preserved input APK, patch log, and provenance checks matched the release record. The official ReVanced CLI verified the pinned Patches bundle signature and provenance without verification bypasses.

## Patch source and included behavior

The selected upstream source is the developer-designated ReVanced Patches GitLab repository, version `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, licensed under GPLv3. That source declares support through YouTube `20.40.45`. The release keeps the original YouTube interface and applies compatible upstream defaults plus the reviewed ReForge identity, branding, GmsCore support, and updater extension.

The official ReVanced API reports a newer stable patch version, but its matching source catalog, trust chain, and base-APK compatibility were not verified for this candidate. No newer or experimental patch set was substituted. See [FEATURE_MATRIX.md](FEATURE_MATRIX.md) and [UPSTREAM_AUDIT.md](UPSTREAM_AUDIT.md).

## Updater and release delivery

RC 2 contains an updater extension but predates the current private-delivery source changes. The private GitHub App has been registered by the owner; source integration is still under review. Device Flow access, private release retrieval, signed update metadata, and Android installation have not been exercised live or on a device. The updater is not operational in RC 2.

The public website exposes release information only and has no APK download. No APK has been transferred to the private delivery repository. A future candidate requires the reviewed source and build configuration, passing CI and signature checks, and real-device smoke testing before being treated as a release.

Website PR [#3](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/pull/3) merged, and Pages deployment run [49126473858](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/actions/runs/49126473858) completed successfully at [the public site](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). Its release metadata keeps downloads unavailable and records RC 2 as untested with a non-operational updater.

## Compatibility and tests

Automated checks verified the APK archive, manifest identity, minimum API, four ABI set, patch/provenance records, and APK v3 signature. These checks do not prove installation, playback, Google login, background playback, or OEM compatibility. Use [DEVICE_TEST_PLAN.md](DEVICE_TEST_PLAN.md) for the short physical-device checklist.

Android 9 / API 28 is the artifact's declared minimum only. Device support, manufacturer behavior, network services, and account integration remain unverified. Official ReVanced GmsCore is separate and may be required on devices without Google Play Services.

