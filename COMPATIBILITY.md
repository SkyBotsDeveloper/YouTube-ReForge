# Compatibility

## Verified upstream limits

The selected official ReVanced Patches stable source is `6.1.0` at commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`. It declares YouTube package `com.google.android.youtube` support through version `20.40.45`. The current newer YouTube app is outside that declared support range. The `dev` branch observed for this audit is prerelease and has the same maximum.

The patches source bundle compiles with the official CLI 6.0.0 / Patcher 22 toolchain. That compatibility is source/tool compatibility; it does not prove that every patch applies to every YouTube APK. The CLI checks the original APK's package, version, and patch fingerprints and must be allowed to reject mismatches.

## Android and device support

No ReForge APK has been built. Android 9 / API 28 and newer remain requested targets, not verified support claims.

| Area | Status |
| --- | --- |
| Android 9 / API 28 | Policy target. The patch script reads the APK's real manifest and never changes `minSdk` to manufacture support. No APK/runtime evidence yet. The updater verifier refuses devices below API 28 and also enforces the artifact's actual `minSdk`. |
| Newer Android releases | Unverified; depends on the official input APK and patch extension behavior. |
| ARM64 | Unverified; inherited from the original APK only if its native libraries and output are preserved. |
| ARM32, x86, x86_64 | Unverified; no source APK or output exists to inspect. |
| Phones/tablets/manufacturers | Unverified. Form-factor patches exist but do not prove device behavior. |
| Google account | The catalog includes GmsCore support. Login, notifications, account switching, history, and Google-service compatibility are untested. |
| ReForge update client | Pure Java metadata/signature/download core compiles on JDK 17; Android API 28+ PackageInstaller adapter and manifest fragment are implemented. A cloud compile check is configured, but the adapter has not yet been compiled or integrated into an app module. |
| Universal device compatibility | Not claimed. Package version, Android APIs, device services, architecture, and vendor background restrictions vary. |

Once an authorized original APK and trusted patch bundle are available, compatibility must be derived from the APK's manifest and native libraries, the official CLI's patch match report, the patched manifest, and the output artifact. A low `minSdkVersion` or one successful build cannot establish universal support.

## Update channels

The current stable upstream pin supports older YouTube versions only. The weekly workflow reports changes to official GitLab `main`; it does not automatically adopt new commits. A future update selector must choose only a verified compatible build for the device and must not silently download or redistribute a proprietary source APK.

