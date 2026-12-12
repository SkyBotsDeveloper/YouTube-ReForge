# Installation and GmsCore

No YouTube ReForge APK has been produced. The owner-supplied APKMirror input was inspected, but it is not a verified Google Play source and has not been authorized for cloud transfer. The patch profile and signer pipeline have not run.

The selected stable official patch source supports YouTube 20.40.45. The owner-supplied APKMirror file matches package/version/minSdk/ABI expectations, but its source route and independent Google trust reference have not been established. Obtain an authorized complete APK before running the fail-closed patcher. The current terminal has no local apksigner or aapt. See BUILD_REPORT.md for exact owner actions.

The profile selects upstream-default-enabled compatible patches, Change package name, Custom branding, official GmsCore support, Change version code, Disable Sentry telemetry, and Predictive back gesture. It excludes the safety-sensitive features listed in FEATURE_MATRIX.md. The intended package is app.youtube.reforge, display name YouTube ReForge, and original UI is preserved; the icon source is branding/generate_icon.py. These profile settings are configured but have not been applied to an APK.

## Official ReVanced GmsCore

The profile explicitly enables the official upstream **GmsCore support** patch, whose declared dependencies include the package-name and extension patches. It does not copy or bundle a GmsCore APK, impersonate Google Play Services, or collect Google credentials. If non-root Google account integration is used, install only the official [ReVanced GmsCore release](https://github.com/ReVanced/GmsCore/releases/latest) and verify its release signature/metadata. Playback, notifications, login, history, and device compatibility are untested.

The patch bundle and source are subject to their upstream GPLv3 license and attribution notices. YouTube remains Google's proprietary application; this personal project does not publish modified YouTube APKs.
