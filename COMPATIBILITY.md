# Compatibility

## Verified artifact limits

Release Candidate 3 was patched from YouTube `20.40.45` using the pinned official ReVanced Patches `6.1.0` source, which declares support through that version. The signed manifest reports package `app.youtube.reforge`, version code `2000000029`, and `minSdkVersion` 28. It includes native libraries for `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`. APK Signature Scheme v3 verification passed.

The patch set applied 64 compatible upstream patches plus the ReForge updater extension. The exact catalog and exclusions are in [FEATURE_MATRIX.md](FEATURE_MATRIX.md). Release Candidates 1 and 2 are preserved unchanged.

## Device status

| Area | Verified | Not established |
| --- | --- | --- |
| Android 9 / API 28 floor | Manifest declares API 28 minimum. | Physical installation or runtime behavior on Android 9. |
| Four ABIs | The candidate contains ARM64, ARM32, x86, and x86_64 native libraries. | Operation on every device or processor implementation. |
| Original YouTube interface | The candidate was installed and exercised on one Samsung Galaxy A55. | Exact appearance and behavior across other layouts and devices. |
| Playback | Video/music, seeking, Shorts, background audio, quality/speed selection, and fullscreen passed on one device with Spoof video streams and Spoof app version off. | Long-duration operation, every video, and broad device coverage. |
| Google account support | Sign-in and authenticated playback passed with official ReVanced GmsCore on one device. | Notifications, history, account switching, and other devices. |
| SponsorBlock | In-video promotion skipping passed in one test. | Coverage across categories, videos, and long sessions. |
| Return YouTube Dislike | Buttons and native like count appeared; the owner-side API had data for an affected public video. | RYD count rendering under the final settings; the failure point is unresolved. |
| Updater | RC 3 embeds configured private-delivery updater code and its security checks. | Live Device Flow, private release retrieval, update installation, and runtime behavior. |

Android 9 is the declared minimum for this artifact, not a claim of verified compatibility across devices. OEM restrictions, Google services, network access, and upstream service availability can affect behavior. Official ReVanced GmsCore is a separate installation where required.
