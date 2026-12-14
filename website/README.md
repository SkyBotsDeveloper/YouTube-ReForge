# YouTube ReForge public website

This repository contains only the public project website. It must never contain the original YouTube APK, a modified APK, signing keys, credentials, private reports, or recovery material. The Pages workflow validates the site and deploys only its allowlisted HTML, JSON, CSS, and image assets.

## GitHub Pages

The site is deployed with GitHub Actions and HTTPS. Live URL: [https://skybotsdeveloper.github.io/YouTube-ReForge-Website/](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). The source is in the public `SkyBotsDeveloper/YouTube-ReForge-Website` repository.

## Release, download, and device-test status

RC 3 is a signed local release candidate. It was installed and partially smoke-tested on one Samsung Galaxy A55 running Android 17 / API 37. Owner-confirmed checks passed for launch, normal video and music playback, seeking, Shorts, locked-screen background audio, SponsorBlock promotion skipping, quality and speed selection, fullscreen playback, Google sign-in through official ReVanced GmsCore, and authenticated playback with Spoof video streams disabled. No ads appeared in the tested sessions on that device; this is an observation, not a guarantee.

The Return YouTube Dislike count was missing in an affected video despite a successful owner-side API query for that video. The cause is unresolved. Settings persistence, long-duration stability, and updater behavior have not been verified. The Android manifest minimum is API 28, but physical-device evidence is limited to the single Android 17 device above.

RC 3 is not approved for distribution and has no download link. Its SHA-256 and signing-certificate fingerprint are reference values, not release authorization. No APK is hosted by Pages or a public release.

## Private updater

The updater is integrated and configured for the separate owner-controlled private delivery repository. It has not passed live Device Flow, private asset retrieval, or Android update-installation testing. The private delivery repository has no APK release asset. Do not transfer a proprietary APK unless the owner separately authorizes that specific transfer.

The updater verifies signed metadata, package/version/certificate/API/ABI policy, APK length and digest, then delegates installation to Android. It never requests a GitHub password, embeds a static private credential, or installs silently.

## Candidate reference

- YouTube base: `20.40.45`; ReVanced Patches: `6.1.0`.
- Applied patches: 65, including the ReForge updater extension.
- Package: `app.youtube.reforge`; declared minimum: Android 9 / API 28.
- ABIs: `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`.
- APK SHA-256: `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445`.
- Signing-certificate SHA-256: `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
- Official ReVanced GmsCore was used for the tested Google sign-in. It may be required on devices without Google Play Services.

`release.json` is machine-readable public metadata. It records the partial device test, updater limitations, lack of distribution authorization, and absence of a download URL.
