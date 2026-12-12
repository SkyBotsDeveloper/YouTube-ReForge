# YouTube ReForge

YouTube ReForge is a personal, unofficial Android build project intended to preserve the familiar YouTube app while using compatible official ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced.

## Current status

The official ReVanced Patches developers have designated their public GitLab repository as the temporary upstream while the GitHub project is unavailable. That source is reachable, licensed under GPL version 3, and technically compatible with ReVanced CLI 6.0.0 / Patcher 22. It supports YouTube only through **20.40.45**, so it cannot patch the current YouTube release.

This project has a source-derived catalog of 86 named patches, pinned provenance, and a weekly source-drift check. The Linux GitHub Actions workflow successfully compiled the pinned official patch source into an unsigned `.rvp` and corresponding source archive ([latest run 48868595566](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48868595566)). The workflow pins the moving ReVanced protobuf Gradle plugin to an immutable official commit. Repeated builds from the pinned source produced different `.rvp` digests, so each output is checksum-recorded and bit-for-bit reproducibility is not claimed. The Windows build stopped when the sandbox could not launch Google's verified `protoc` binary; the cloud workflow uses an Ubuntu runner for that native step.

**No ReForge APK has been produced.** The owner-supplied APKMirror YouTube 20.40.45 file is present and passed local structural, integrity, and Android v2/v3/v3.1 signature/rotation checks against the supplied legacy signer pin; this does not establish a Google Play source or authorization for CI transfer. It remains local and unmodified. The official Patches RVP is still unsigned/untrusted, the persistent release secrets are not configured in GitHub Actions, and no offline key backup exists. The two-job patch/sign pipeline now requires a rights confirmation before private CI transfer, handles signer rotation, selects the safe optional privacy/back-gesture patches, uses a monotonic versionCode, and verifies actual CLI patch results. The update verifier/installer sources remain unintegrated in an Android app module and have no authorized host. No CLI verification bypass is used.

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
