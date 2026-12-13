# Compatibility

## Verified artifact limits

Release Candidate 2 was patched from YouTube `20.40.45` using the pinned official ReVanced Patches `6.1.0` source, which declares support through that version. The signed manifest reports package `app.youtube.reforge`, version code `2000000002`, and `minSdkVersion` 28. It includes native libraries for `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`. APK Signature Scheme v3 verification passed.

The patch set applied 64 compatible upstream patches plus the ReForge updater extension. The exact catalog and exclusions are in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

## Device status

| Area | Verified | Not established |
| --- | --- | --- |
| Android 9 / API 28 floor | Manifest declares API 28 minimum. | Physical installation and runtime behavior. |
| Four ABIs | The candidate contains ARM64, ARM32, x86, and x86_64 native libraries. | Operation on every device or processor implementation. |
| Original YouTube interface | The candidate is derived from the original YouTube app and carries ReForge branding. | Exact appearance and feature behavior on-device. |
| Google account support | Official ReVanced GmsCore support patch is included. | Login, notifications, history, and account switching. |
| Updater | Source contains metadata validation, private-release lookup, and Android installer integration. | RC 2 has the earlier endpoint; updated source is not yet built or device-tested. |

Android 9 is the declared minimum for this artifact, not a claim of verified compatibility across devices. OEM restrictions, Google services, network access, and upstream service availability can affect behavior. Official ReVanced GmsCore is a separate installation where required.

