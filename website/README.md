# YouTube ReForge public website

This repository contains only the public project website. It must never contain the original YouTube APK, a modified APK, signing keys, credentials, private reports, or recovery material. The Pages workflow validates the site and deploys only its allowlisted HTML, JSON, CSS, and image assets.

## GitHub Pages

The site is deployed with GitHub Actions and HTTPS. Live URL: [https://skybotsdeveloper.github.io/YouTube-ReForge-Website/](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). The source is in the public `SkyBotsDeveloper/YouTube-ReForge-Website` repository.

## Release and download status

The source repository `SkyBotsDeveloper/YouTube-ReForge` is public. RC 2 is a signed local candidate that has not been installed or tested on a physical device. It is not approved for distribution and has no download link. Its SHA-256 and certificate fingerprint are reference values, not release authorization.

The former design incorrectly pointed the updater at Releases in the public source repository. Public GitHub Releases cannot provide private APK assets. GitHub API verification now confirms `SkyBotsDeveloper/YouTube-ReForge-Private-Releases` exists with ID `1494841928` and private visibility. The repository is empty; it has no release or APK asset. `release.json` records the provisioned repository but contains no release URL.

After the owner configures a dedicated GitHub App with Device Flow and only `Contents: read`, approves the exact release, and completes physical-device tests, the app can use GitHub's authenticated release-assets API. Do not upload a proprietary APK unless the owner explicitly authorizes that specific transfer. Never place APKs on Pages or public Releases.

The corrected updater source verifies signed metadata, package/version/certificate/API/ABI policy, APK length and digest, then delegates installation to Android. RC 2 still embeds the prior public-source endpoint and cannot use private APK delivery. The private-delivery retarget is local source only, unbuilt and untested; runtime behavior is unverified.

## Candidate reference

- YouTube base: `20.40.45`; ReVanced Patches: `6.1.0`.
- Applied patches: 65, including the ReForge updater extension.
- Package: `app.youtube.reforge`; declared minimum: Android 9 / API 28.
- ABIs: `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`.
- APK SHA-256: `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`.
- Signing-certificate SHA-256: `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
- Official ReVanced GmsCore may be required where Google Play Services is unavailable; login is untested.

`release.json` is machine-readable public metadata. It explicitly denies public distribution, confirms the private delivery repository exists, and reports no release asset or download URL.
