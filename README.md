# YouTube ReForge

YouTube ReForge is an unofficial Android build project that keeps the original YouTube application and adds compatible official ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced. The main source repository is public for transparency. Do not publicly redistribute the modified proprietary YouTube APK.

The public repository contains source, documentation, and pinned workflows only. It must not contain the original YouTube APK, modified APKs, signing identities, credentials, recovery material, or confidential diagnostics. RC 2 remains an untested local candidate with no authorized download.

Project site: [YouTube ReForge](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/) (release candidate details; no public APK download).

## Current release

Release Candidate 2 is available locally at `output/youtube-reforge-rc2.apk` (181,419,824 bytes, SHA-256 `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`). It identifies as `app.youtube.reforge`, version `20.40.45`, versionCode `2000000002`, and declares Android API 28 minimum. It contains 112 native libraries for ARM64, ARM32, x86, and x86_64. The persistent v2 release-key identity verified; APK Signature Scheme v3 passed. RC 1 remains preserved at `output/youtube-reforge.apk`.

The official ReVanced CLI 6.0.0 accepted the PGP signature and public Sigstore provenance for the pinned GPLv3 Patches 6.1.0 bundle from the developer-designated GitLab source, without verification bypasses. RC 2 applies 64 compatible upstream patches plus the ReForge updater extension. Its updater bytecode, manifest, package, ABI, APK integrity, and persistent release certificate pass local automated checks. The GitHub App client ID is not configured; installation, updater operation, playback, account login, and device behavior have not been tested. See [BUILD_REPORT.md](BUILD_REPORT.md).

The official API reports a newer stable Patches 6.2.1, but its source correspondence, catalog, provenance, and YouTube compatibility remain unverified. RC 2 uses the trusted 6.1.0 source, which declares YouTube through 20.40.45.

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

The public repository retains source-build, upstream-drift, update-core validation, signed-RVP, and rights-gated patch-and-sign workflows. The owner-supplied APK stayed on the laptop for this release. The release workflow’s source-transfer input remains false by default; CI never receives the proprietary APK without explicit authorization. The remote signing workflows still lack required Environment gates. Local workflow and setup-script changes prepare reviewer-gated Environment-scoped signing, but they need safe publication and owner configuration before signing runs.

The public source repository cannot store private APK release assets. GitHub API verification confirms the separate `SkyBotsDeveloper/YouTube-ReForge-Private-Releases` repository exists, has ID `1494841928`, and is private; it is empty and has no release assets. The updater source now pins that repository ID and fails closed until the owner registers/configures the public GitHub App client ID. RC 2 still embeds the old public-source release route, and no RC 3 has been built. See [UPDATER.md](UPDATER.md).

The website remains metadata-only and exposes no APK asset. The updated metadata showing the private delivery repository exists but has no assets was deployed successfully by Pages run `49095909862`. The source repository's `main` branch is currently unprotected and has no rulesets. Local workflow and setup-script changes prepare reviewer-gated Environment-scoped signing, but the owner must configure the Environments and branch rules before any signing workflow is allowed to consume secrets. Public history is preserved as requested; new commits must use the verified GitHub noreply address. See [SECURITY.md](SECURITY.md).

After real-device validation, a separately approved owner can use `scripts/publish-private-release.ps1` to create a signed private Release. It requires the explicit `-AuthorizePrivateApkTransfer` switch and a test record matching that exact APK hash. It never uploads to the public source repository or Pages and stores the APK under its expected asset name through a local hard link to avoid another 173 MiB copy. No APK transfer is authorized by preparing the private repository.
