# YouTube ReForge

YouTube ReForge is an unofficial Android build project that preserves the familiar YouTube application and applies compatible, verified ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced.

The project publishes source and documentation. Modified YouTube APKs are not published publicly.

Project website: [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/)

## Current build status

Release Candidate 3 is a locally held, signed candidate. Its SHA-256 is `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445`. It identifies as `app.youtube.reforge` / **YouTube ReForge**, uses YouTube `20.40.45`, declares Android API 28 as its minimum, and contains ARM64, ARM32, x86, and x86_64 native libraries. APK Signature Scheme v3 verification passed.

RC 3 applies 64 compatible upstream patches plus the ReForge updater extension. It includes ReForge branding, official GmsCore compatibility support, SponsorBlock, Return YouTube Dislike, and compatible playback, Shorts, layout, and privacy options. The exact upstream selection and exclusions are recorded in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

One Samsung Galaxy A55 running Android 17 passed a partial physical-device test: installation and launch, video/music playback, seeking, Shorts, lock-screen audio, SponsorBlock segment skipping, video quality/speed selection, fullscreen, Google sign-in through official GmsCore, and authenticated playback. No ads appeared in the tested playback sessions on that device; this is not a universal guarantee. Return YouTube Dislike's count did not appear under the final working settings despite a successful owner-side API query for sample data. Its root cause is unresolved. Settings persistence and long-duration stability remain unverified.

The private-delivery updater is embedded and configured in RC 3, but Device Flow, private asset retrieval, and update installation have not been tested. There is no authorized APK download and no public APK release.

Release Candidates 1 and 2 remain preserved. See the [build report](BUILD_REPORT.md) and [device test record](DEVICE_TEST_PLAN.md) for evidence and limits.

## Project documents

- [Build report](BUILD_REPORT.md)
- [Feature matrix](FEATURE_MATRIX.md)
- [Compatibility](COMPATIBILITY.md)
- [Updater design and status](UPDATER.md)
- [Security policy](SECURITY.md)
- [Upstream source and licensing audit](UPSTREAM_AUDIT.md)
- [Source notices](SOURCE_NOTICES.md)
- [Device smoke-test record](DEVICE_TEST_PLAN.md)
- [Installation and GmsCore notes](INSTALLATION.md)
- [Immutable upstream pins](UPSTREAM_PINS.json)

The source repository contains no release APK. Do not upload an original or modified YouTube APK to public hosting.
