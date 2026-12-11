# Compatibility

## Verified status

No ReForge APK has been built, so this project has **no verified device, Android-version, or ABI support**. Android 9 / API 28 and newer is the requested target, not a validated claim.

| Area | Current status |
| --- | --- |
| Android 9 / API 28 | Requested; unverified |
| Newer Android releases | Requested; unverified |
| ARM64 | Unverified; no APK produced |
| ARM32 | Unverified; depends on genuine source APK and upstream native binaries |
| x86 / x86_64 or other ABIs | Unverified; no evidence these would be supported |
| Phones and tablets | Unverified |
| Manufacturers listed in the project brief | Unverified; no device testing |
| Google account functionality | Unverified; no patched APK or GmsCore integration built |

Compatibility must be derived from the original APK's manifest and native libraries, the exact patch catalog's supported package/version declarations, and the built APK. The declared `minSdkVersion` alone cannot establish compatibility. Each release must record package ID, version code, minimum SDK, ABIs, and signing certificate.

Manufacturer background limits, Android installer confirmation, missing Google services, and Android-version-specific APIs may affect behavior. No claim is made for these until tested.
