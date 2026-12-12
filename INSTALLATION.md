# Installation and GmsCore

The verified personal-use APK is at `output/youtube-reforge.apk` (181,378,864 bytes; SHA-256 `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6`). It installs as `app.youtube.reforge`, label **YouTube ReForge**, version `20.40.45` / versionCode `2000000001`, with manifest minimum Android API 28. It is signed with the existing persistent ReForge release certificate. The original `inputs/youtube.apk` remains unchanged.

This is a locally built, private personal-use modification of Google's proprietary YouTube application. Do not upload or publicly redistribute it. No installation has been performed on a phone; Android installer behavior, playback, login, and notifications are unverified. The separate package identity is intended to coexist with the official YouTube package; device-specific conflicts are untested.

The selected official Patches 6.1.0 bundle declares YouTube 20.40.45 compatibility. ReVanced CLI applied 64 patches, including ReForge branding and package identity, official GmsCore support, and compatible upstream defaults. The exact application results are in `output/youtube-reforge.apk.patch.log` and `.provenance.json`.

## Google account support

The APK includes the official upstream **GmsCore support** patch; it does not bundle a GmsCore APK, impersonate Google Play Services, or collect Google credentials. If the device lacks Google Play Services and account integration is needed, use only the [official ReVanced GmsCore releases](https://github.com/ReVanced/GmsCore/releases/latest) and verify their release authenticity. Account login and playback remain untested.

Allow installation from the app used to open the APK only if you choose to sideload it; Android retains its normal package-installer confirmation. Do not disable Android security controls.