# Compatibility

## Verified artifact and upstream limits

The installed artifact was patched from owner-supplied YouTube `20.40.45` using official ReVanced Patches `6.1.0` at commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`. That pinned source declares compatibility through `20.40.45` and is licensed under GPLv3. The official API reports stable `6.2.1`, but its source correspondence, catalog, trust chain, and YouTube target have not been verified. Newer YouTube versions are not claimed compatible.

RC 2's manifest reports package `app.youtube.reforge`, versionName `20.40.45`, versionCode `2000000002`, and minSdk `28`. Its 112 native libraries cover `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`, matching the source APK. The official CLI applied 64 upstream patches plus the ReForge updater extension (65 total); the exact list is in `output/youtube-reforge-rc2.apk.patch.log` and `.provenance.json`. APK Signature Scheme v3 and the persistent release certificate verify.

## Device status

| Area | Evidence | Limit |
| --- | --- | --- |
| Android 9 / API 28 minimum | APK manifest declares minSdk 28; APK is v3-signed and signature verification passed. | No Android device installation or runtime test has been performed. |
| Newer Android versions | Manifest and four-ABI package structure are valid. | Playback, account, package-installer, and vendor behavior are untested. |
| ARM64, ARM32, x86, x86_64 | All four ABIs and 112 native libraries are preserved from the verified source APK. | No real device of each architecture was tested. |
| Original YouTube interface | The APK is patched from the official YouTube client; ReForge changes package identity and launcher branding and applies ReVanced UI settings. | Runtime appearance and feature behavior remain unverified. |
| Google account | Official ReVanced GmsCore support patch succeeded. | Login, notifications, history, account switching, and Google-service behavior were not tested. |
| Update installer | RC 2 embeds the updater UI, private GitHub Release checks, signed metadata verifier, bounded APK fetch, and Android `PackageInstaller` adapter; updater bytecode and manifest checks passed. | GitHub App client ID is unconfigured; no production metadata or private Release assets exist; device flow and installation remain untested. |
| Universal device support | Not claimed. | OEM background restrictions, APIs, Google services, and individual features vary. |

A declared minSdk and preserved ABI set do not prove runtime compatibility. Do not claim playback, login, or device support without real-device evidence.
