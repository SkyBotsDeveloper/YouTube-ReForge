# YouTube ReForge

YouTube ReForge is an unofficial Android build project that preserves the familiar YouTube application and applies compatible, verified ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced.

The project publishes source and documentation. Modified YouTube APKs are not published publicly.

Project website: [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/)

## Current build status

Release Candidate 2 is a locally held, signed build candidate. Its SHA-256 is `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`. The artifact identifies as `app.youtube.reforge` / **YouTube ReForge**, uses YouTube `20.40.45`, declares Android API 28 as its minimum, and includes ARM64, ARM32, x86, and x86_64 native libraries. APK Signature Scheme v3 verification passed.

RC 2 applies 64 compatible upstream patches plus the ReForge updater extension. It includes ReForge branding and package identity, GmsCore compatibility support, SponsorBlock, Return YouTube Dislike, and compatible playback, Shorts, layout, and privacy options. The exact upstream selection is recorded in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

RC 2 has not been tested on a physical device. Its updater configuration predates the current private-delivery integration and is not operational. Source for the updated private-release flow is under review; it has not been built into a new APK. There is no public APK download.

## Project documents

- [Build report](BUILD_REPORT.md)
- [Feature matrix](FEATURE_MATRIX.md)
- [Compatibility](COMPATIBILITY.md)
- [Updater design and status](UPDATER.md)
- [Security policy](SECURITY.md)
- [Upstream source and licensing audit](UPSTREAM_AUDIT.md)
- [Source notices](SOURCE_NOTICES.md)
- [Device smoke-test checklist](DEVICE_TEST_PLAN.md)
- [Installation and GmsCore notes](INSTALLATION.md)
- [Immutable upstream pins](UPSTREAM_PINS.json)

The source repository contains no release APK. Do not upload an original or modified YouTube APK to public hosting.

