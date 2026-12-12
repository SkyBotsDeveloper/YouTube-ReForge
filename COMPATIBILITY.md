# Compatibility

## Verified artifact and upstream limits

The installed artifact was patched from owner-supplied YouTube `20.40.45` using official ReVanced Patches `6.1.0` at commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`. That pinned source declares compatibility through `20.40.45` and is licensed under GPLv3. The official API reports stable `6.2.1`, but its source correspondence, catalog, trust chain, and YouTube target have not been verified. Newer YouTube versions are not claimed compatible.

The final APK manifest reports package `app.youtube.reforge`, versionName `20.40.45`, versionCode `2000000001`, and minSdk `28`. Its 112 native libraries cover `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`, matching the source APK. ReVanced CLI reported 64 successfully applied patches; the precise list is preserved beside the APK in its patch log and provenance JSON.

## Device status

| Area | Evidence | Limit |
| --- | --- | --- |
| Android 9 / API 28 minimum | APK manifest declares minSdk 28; APK is v3-signed and signature verification passed. | No Android device installation or runtime test has been performed. |
| Newer Android versions | Manifest and four-ABI package structure are valid. | Playback, account, package-installer, and vendor behavior are untested. |
| ARM64, ARM32, x86, x86_64 | All four ABIs and 112 native libraries are preserved from the verified source APK. | No real device of each architecture was tested. |
| Original YouTube interface | The APK is patched from the official YouTube client; ReForge changes package identity and launcher branding and applies ReVanced UI settings. | Runtime appearance and feature behavior remain unverified. |
| Google account | Official ReVanced GmsCore support patch succeeded. | Login, notifications, history, account switching, and Google-service behavior were not tested. |
| Update installer | Pure-Java verifier/downloader passed security self-checks; Android installer adapter compiled against API 34 in CI. | Not integrated into this APK; no host, UI, or device test exists. |
| Universal device support | Not claimed. | OEM background restrictions, APIs, Google services, and individual features vary. |

A declared minSdk and preserved ABI set do not prove runtime compatibility. Do not claim playback, login, or device support without real-device evidence.