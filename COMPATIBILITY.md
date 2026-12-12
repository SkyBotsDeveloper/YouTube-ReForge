# Compatibility

## Verified upstream limits

The project source pin is ReVanced Patches `6.1.0` at commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`; it declares package `com.google.android.youtube` support through `20.40.45`. The official [ReVanced Patches API](https://api.revanced.app/v5/patches) now reports stable `6.2.1`, but its source correspondence and target compatibility have not been verified. Therefore `20.40.45` is supported only by the pinned 6.1.0 source evidence, not asserted as the 6.2.1 target. Versions newer than `20.40.45` have no compatibility claim under the pinned source. The `dev` source observation is a prerelease.

The patches source bundle compiles with the official CLI 6.0.0 / Patcher 22 toolchain. That compatibility is source/tool compatibility; it does not prove that every patch applies to every YouTube APK. The CLI checks the original APK's package, version, and patch fingerprints and must be allowed to reject mismatches.

## Android and device support

No ReForge APK has been built. Android 9 / API 28 and newer remain requested targets, not verified support claims.

| Area | Status |
| --- | --- |
| Android 9 / API 28 | The owner-supplied source manifest reports minSdk 28; the file has not been patched or run on Android. The updater verifier refuses devices below API 28 and enforces the artifact's actual minSdk. |
| Newer Android releases | Unverified; depends on the official input APK and patch extension behavior. |
| ARM64 | Present in the verified source APK; patched-output preservation is untested. |
| ARM32, x86, x86_64 | All are present in the verified source APK; patched-output preservation is untested. |
| Phones/tablets/manufacturers | Unverified. Form-factor patches exist but do not prove device behavior. |
| Google account | The catalog includes GmsCore support. Login, notifications, account switching, history, and Google-service compatibility are untested. |
| ReForge update client | Pure Java metadata/signature/download core compiles on JDK 17; Android API 28+ PackageInstaller adapter and manifest fragment passed a `javac` compile against Android API 34 in GitHub Actions. They are not integrated into an app module or runtime-tested. |
| Universal device compatibility | Not claimed. Package version, Android APIs, device services, architecture, and vendor background restrictions vary. |

The owner-supplied APK's manifest and native libraries have been inspected. Final compatibility still must be derived from the official CLI patch match report, the patched manifest, and the signed output artifact. A low `minSdkVersion` or one successful build cannot establish universal support.

## Update channels

The pinned 6.1.0 source supports YouTube through 20.40.45. The verified `inputs/youtube.apk` reports that version and includes all four ABIs. The ReVanced FAQ lists APKMirror as one source of full APKs. Output ABI preservation and device behavior have not yet been tested.

