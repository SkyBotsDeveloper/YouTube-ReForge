# YouTube ReForge

YouTube ReForge is a personal, unofficial Android build project that keeps the original YouTube application and adds compatible official ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced. Do not publicly redistribute the modified proprietary YouTube APK.

Project site: [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/) (release candidate details; no public APK download).

## Current release

The first signed APK is available locally at `output/youtube-reforge.apk` (181,378,864 bytes, SHA-256 `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6`). It identifies as `app.youtube.reforge`, version `20.40.45`, versionCode `2000000001`, and declares Android API 28 minimum. It contains 112 native libraries for ARM64, ARM32, x86, and x86_64. The existing persistent v2 Android certificate verified; APK Signature Scheme v3 passed.

The official ReVanced CLI accepted the PGP signature and GitHub/Sigstore provenance for the pinned GPLv3 Patches 6.1.0 bundle, built from the developer-designated GitLab source. The official CLI applied 64 compatible patches, including six explicitly selected ReForge identity, branding, GmsCore, privacy, and Android back-gesture features. Runtime installation, playback, account login, and device behavior have not been tested. See [BUILD_REPORT.md](BUILD_REPORT.md).

The official API reports a newer stable Patches 6.2.1, but its source correspondence, catalog, provenance, and YouTube compatibility remain unverified. This first release uses the trusted 6.1.0 source, which declares YouTube through 20.40.45.

## Project documents

- [AGENTS.md](AGENTS.md): permanent project requirements.
- [FEATURE_MATRIX.md](FEATURE_MATRIX.md): all named patches, helpers, compatibility, dependencies, and profile dispositions for Patches 6.1.0.
- [UPSTREAM_AUDIT.md](UPSTREAM_AUDIT.md): upstream provenance, legal status, alternatives, and CLI trust.
- [UPSTREAM_PINS.json](UPSTREAM_PINS.json): immutable source and build pins.
- [SOURCE_NOTICES.md](SOURCE_NOTICES.md): licenses and documented build-only modifications.
- [COMPATIBILITY.md](COMPATIBILITY.md): verified manifest limits and untested device behavior.
- [SECURITY.md](SECURITY.md): trust, signing, backup, and release controls.
- [UPDATER.md](UPDATER.md): implemented updater core and host/integration blockers.
- [config/release-profile.json](config/release-profile.json): stable patch profile and ReForge identity.
- [updater/core](updater/core): release-metadata verification and bounded APK download source.
- [branding/generate_icon.py](branding/generate_icon.py): original ReForge adaptive-icon generator.
- [INSTALLATION.md](INSTALLATION.md): APK details and official GmsCore reference.
- [DEVICE_TEST_PLAN.md](DEVICE_TEST_PLAN.md): concise real-device smoke checklist; no device runtime is claimed yet.
- [scripts/diagnose-device-log.py](scripts/diagnose-device-log.py): offline crash-log filter with common secret and personal-value redaction.
- [website/](website/): validated public website template and GitHub Pages workflow; it includes no APK download.
- [BUILD_REPORT.md](BUILD_REPORT.md): current verified artifact and remaining actions.

## Workflows

The private repository retains source-build, upstream-drift, update-core validation, signed-RVP, and rights-gated patch-and-sign workflows. The owner-supplied APK stayed on the laptop for this release. The release workflow’s source-transfer input remains false by default; CI never receives the proprietary APK without explicit authorization.
