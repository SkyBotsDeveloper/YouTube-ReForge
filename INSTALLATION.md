# Installation and GmsCore

Release Candidate 2 is a signed local candidate, not a public download. Its SHA-256 is `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`. It identifies as `app.youtube.reforge`, label **YouTube ReForge**, version `20.40.45` / version code `2000000002`, and declares Android API 28 as its minimum. APK Signature Scheme v3 verification passed.

No physical-device installation has been performed. Installer behavior, playback, account login, notifications, and device-specific conflicts remain unverified. A separate package identity is intended to coexist with the official YouTube app; that behavior still needs a device test.

The candidate includes the official ReVanced **GmsCore support** patch, but does not bundle GmsCore. If Google Play Services is unavailable and account integration is needed, use only the [official ReVanced GmsCore releases](https://github.com/ReVanced/GmsCore/releases/latest). Never provide Google credentials to ReForge or bypass Android's normal installation confirmation.

The updated private-release updater source is still under review and has not been built into a candidate. Do not treat RC 2 as having a working updater.

