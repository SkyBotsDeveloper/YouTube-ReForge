# YouTube ReForge

YouTube ReForge is a personal, unofficial Android build project intended to preserve the familiar YouTube app while using compatible official ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced.

## Current status

The official ReVanced Patches developers designated their public GitLab repository as temporary upstream while GitHub access is unavailable. That source is GPLv3 and the pinned 6.1.0 build matches ReVanced CLI 6.0.0 / Patcher 22; it declares YouTube through **20.40.45**. The official ReVanced API now reports stable Patches **6.2.1**, newer than this source snapshot. Its release binary, source correspondence, trust material, catalog, and YouTube compatibility have not been verified here, so the project does not claim 6.1.0 is current stable or 6.2.1 is ready to patch.

This project has a source-derived catalog of 86 named patches for the pinned 6.1.0 source only, pinned provenance, and a weekly drift check that now compares the official API stable version as well as GitLab `main`. The Linux GitHub Actions workflow compiled the pinned official patch source into an unsigned `.rvp` and corresponding source archive ([latest source build 48868595566](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48868595566)). Repeated builds produced different `.rvp` digests, so each output is checksum-recorded and bit-for-bit reproducibility is not claimed.

**No ReForge APK has been produced.** The owner-supplied YouTube 20.40.45 APK is present as `inputs/youtube.apk`; it passed local structural, integrity, and Android v2/v3/v3.1 signature/rotation checks, and ReVanced's official FAQ lists APKMirror as a full-APK source. The original bytes remain unmodified. The official Patches RVP is still unsigned/untrusted, the persistent release secrets are not configured in GitHub Actions, and no offline key backup exists. The two-job patch/sign pipeline requires rights confirmation before private CI transfer, handles signer rotation, selects the safe optional privacy/back-gesture patches, uses a monotonic versionCode, and verifies actual CLI patch results. The update verifier/installer sources remain unintegrated in an Android app module and have no authorized host. No CLI verification bypass is used.

## Project documents

- [AGENTS.md](AGENTS.md): permanent project requirements.
- [FEATURE_MATRIX.md](FEATURE_MATRIX.md): all named patch declarations, helpers, compatibility, dependencies, and profile exclusions from the selected source pin.
- [UPSTREAM_AUDIT.md](UPSTREAM_AUDIT.md): upstream availability, provenance, legal and licensing notes, alternatives, and CLI compatibility.
- [UPSTREAM_PINS.json](UPSTREAM_PINS.json): immutable source and build pins.
- [SOURCE_NOTICES.md](SOURCE_NOTICES.md): licenses and documented build-only modifications.
- [COMPATIBILITY.md](COMPATIBILITY.md): supported versions and unverified device behavior.
- [SECURITY.md](SECURITY.md): signing, provenance, input, and updater security status.
- [UPDATER.md](UPDATER.md): update design and current blockers.
- [config/release-profile.json](config/release-profile.json): pinned stable patch profile and ReForge identity.
- [updater/core](updater/core): release metadata verification and bounded APK download source.
- [branding/generate_icon.py](branding/generate_icon.py): deterministic original launcher artwork source.
- [INSTALLATION.md](INSTALLATION.md): installation requirements and official GmsCore reference.
- [BUILD_REPORT.md](BUILD_REPORT.md): environment, build, and artifact status.

## Workflows

- **Build official patch source:** manually through GitHub Actions or when build inputs change. Artifacts are retained for 90 days and include the `.rvp`, source archive, checksums, catalog, and provenance record. The bundle is not considered trusted by the CLI until both an approved PGP signature and a GitHub build attestation can be verified.
- **Check upstream drift:** weekly against the developer-designated GitLab `main` branch. It reports changes for review; it never executes or automatically promotes new upstream code.

## Official references

- [ReVanced repository status announcement](https://github.com/ReVanced/where-is-revanced-patches)
- [Official temporary ReVanced Patches repository](https://gitlab.com/revanced/revanced-patches)
- [GitHub DMCA notice](https://github.com/github/dmca/blob/master/2026/03/2026-03-12-morpheapp.md)
- [ReVanced CLI](https://github.com/ReVanced/revanced-cli)
- [ReVanced Patcher](https://github.com/ReVanced/revanced-patcher)
- [ReVanced Manager](https://github.com/ReVanced/revanced-manager)
- [ReVanced GmsCore](https://github.com/ReVanced/GmsCore)

