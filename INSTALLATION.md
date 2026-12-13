# Installation and GmsCore

The latest verified local candidate is `output/youtube-reforge-rc2.apk` (181,419,824 bytes; SHA-256 `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`). It identifies as `app.youtube.reforge`, label **YouTube ReForge**, version `20.40.45` / versionCode `2000000002`, and manifest minimum Android API 28. APK Signature Scheme v3 verifies with the persistent ReForge release certificate. RC 1 remains preserved at `output/youtube-reforge.apk`; the original `inputs/youtube.apk` remains unchanged.

This is a locally built, private personal-use modification of Google's proprietary YouTube application. Do not upload or publicly redistribute it. No installation has been performed on a phone; Android installer behavior, playback, login, and notifications are unverified. The separate package identity is intended to coexist with the official YouTube package; device-specific conflicts are untested.

The selected official Patches 6.1.0 bundle declares YouTube 20.40.45 compatibility. RC 2 applies 64 compatible upstream patches plus the ReForge updater extension, including ReForge branding and package identity, official GmsCore support, and compatible upstream defaults. Exact results are in `output/youtube-reforge-rc2.apk.patch.log` and `.provenance.json`. The updater implementation is embedded, but its GitHub App public client ID is not configured and device behavior is untested.

## Google account support

The APK includes the official upstream **GmsCore support** patch; it does not bundle a GmsCore APK, impersonate Google Play Services, or collect Google credentials. If the device lacks Google Play Services and account integration is needed, use only the [official ReVanced GmsCore releases](https://github.com/ReVanced/GmsCore/releases/latest) and verify their release authenticity. Account login and playback remain untested.

Allow installation from the app used to open the APK only if you choose to sideload it; Android retains its normal package-installer confirmation. Do not disable Android security controls.
