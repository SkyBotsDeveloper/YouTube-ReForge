# YouTube ReForge public website

This repository contains only the public project website. It must never contain the original YouTube APK, a modified APK, signing keys, credentials, private reports, or recovery material. The Pages workflow validates the site and deploys only its allowlisted HTML, JSON, CSS, and image assets.

## GitHub Pages

The site is deployed with GitHub Actions and HTTPS. Live URL: [https://skybotsdeveloper.github.io/YouTube-ReForge-Website/](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). The source is in the public `SkyBotsDeveloper/YouTube-ReForge-Website` repository.

## Release and download status

The source repository `SkyBotsDeveloper/YouTube-ReForge` is public. RC 2 is a signed local candidate that has not been installed or tested on a physical device. It is not approved for distribution and has no download link. Its SHA-256 and certificate fingerprint are reference values, not release authorization.

The updater uses a separate owner-controlled private delivery channel. It currently has no release or APK asset. `release.json` records this state without publishing a private repository address or release URL.

The owner reports that the GitHub App has been registered and installed. Authentication and private-repository reads still require live verification. Do not upload a proprietary APK unless the owner explicitly authorizes that specific transfer. Never place APKs on Pages or public Releases.

The updater source verifies signed metadata, package/version/certificate/API/ABI policy, APK length and digest, then delegates installation to Android. RC 2 still embeds the prior public-source endpoint and cannot use private APK delivery. Updated source is under review and has not been built into an APK; runtime behavior is unverified.

## Candidate reference

- YouTube base: `20.40.45`; ReVanced Patches: `6.1.0`.
- Applied patches: 65, including the ReForge updater extension.
- Package: `app.youtube.reforge`; declared minimum: Android 9 / API 28.
- ABIs: `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`.
- APK SHA-256: `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`.
- Signing-certificate SHA-256: `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
- Official ReVanced GmsCore may be required where Google Play Services is unavailable; login is untested.

`release.json` is machine-readable public metadata. It explicitly denies public distribution, reports that private delivery is configured but has no assets, and contains no APK URL.

