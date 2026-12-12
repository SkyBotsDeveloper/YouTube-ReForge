# YouTube ReForge

YouTube ReForge is a personal, unofficial Android build project intended to preserve the familiar YouTube app while using compatible official ReVanced patches. It is not affiliated with Google, YouTube, or ReVanced.

## Current status

The official ReVanced Patches developers have designated their public GitLab repository as the temporary upstream while the GitHub project is unavailable. That source is reachable, licensed under GPL version 3, and technically compatible with ReVanced CLI 6.0.0 / Patcher 22. It supports YouTube only through **20.40.45**, so it cannot patch the current YouTube release.

This project now has a source-derived catalog of 86 named patches, pinned provenance, and a weekly source-drift check. The Linux GitHub Actions workflow successfully compiled the pinned official patch source into an unsigned `.rvp` and corresponding source archive ([latest run 48868595566](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48868595566)). The workflow pins the moving ReVanced protobuf Gradle plugin to an immutable official commit. Repeated builds from the pinned source produced different `.rvp` digests, so each output is checksum-recorded and bit-for-bit reproducibility is not claimed. The Windows build stopped when the sandbox could not launch Google's verified `protoc` binary; the cloud workflow uses an Ubuntu runner for that native step.

**No YouTube APK has been produced.** There is no authorized verified input APK or trusted RVP signature plus build attestation. Persistent PGP, APK-release, and update-metadata signing identities have been created locally and validated; the RVP signer is not yet configured in GitHub Actions, and the Android keys have no offline backup. An encrypted offline backup script is ready but has not run because no removable drive is available. No ReForge app/updater integration or private update host exists. The cloud build currently produces the official patch bundle and corresponding GPL source archive. It will not publicly distribute a modified YouTube APK. No CLI verification bypass is used.

## Project documents

- [AGENTS.md](AGENTS.md): permanent project requirements.
- [FEATURE_MATRIX.md](FEATURE_MATRIX.md): all named patch declarations, helpers, compatibility, dependencies, and profile exclusions from the selected source pin.
- [UPSTREAM_AUDIT.md](UPSTREAM_AUDIT.md): upstream availability, provenance, legal and licensing notes, alternatives, and CLI compatibility.
- [UPSTREAM_PINS.json](UPSTREAM_PINS.json): immutable source and build pins.
- [SOURCE_NOTICES.md](SOURCE_NOTICES.md): licenses and documented build-only modifications.
- [COMPATIBILITY.md](COMPATIBILITY.md): supported versions and unverified device behavior.
- [SECURITY.md](SECURITY.md): signing, provenance, input, and updater security status.
- [UPDATER.md](UPDATER.md): update design and current blockers.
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
