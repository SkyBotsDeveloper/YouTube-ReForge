# YouTube ReForge

An intended personal Android build based on official ReVanced sources. This is an unofficial project and is not affiliated with Google or YouTube.

## Current status

**No application source, Android project, updater, release workflow, signing key, or APK has been produced.** The official ReVanced Patches repository currently returns GitHub HTTP 451 with a DMCA access block. That repository is the source needed to enumerate or apply YouTube patches. The local Android SDK path is configured but points to a missing directory, and the local GitHub CLI credentials are invalid. The private GitHub repository was initially empty; this status and requirements documentation has now been committed there.

Because the patch catalog is unavailable, this repository does not claim feature completeness and does not substitute a mirror, fork, unofficial patch bundle, or prepatched APK. See [BUILD_REPORT.md](BUILD_REPORT.md) for the observed evidence and exact remaining actions.

## Project documents

- [AGENTS.md](AGENTS.md): permanent safety, provenance, compatibility, and reporting rules.
- [FEATURE_MATRIX.md](FEATURE_MATRIX.md): current catalog audit status and requested capabilities.
- [COMPATIBILITY.md](COMPATIBILITY.md): verified and unverified Android/device support.
- [SECURITY.md](SECURITY.md): release security design and current gaps.
- [UPDATER.md](UPDATER.md): delivery and updater status.
- [INSTALLATION.md](INSTALLATION.md): installation status and official GmsCore reference.
- [BUILD_REPORT.md](BUILD_REPORT.md): environment inventory, upstream audit, and completion report.

## Official sources checked

- [ReVanced](https://github.com/ReVanced)
- [ReVanced CLI](https://github.com/ReVanced/revanced-cli)
- [ReVanced Patcher](https://github.com/ReVanced/revanced-patcher)
- [ReVanced Patches](https://github.com/ReVanced/revanced-patches) — currently blocked by GitHub's DMCA access response; see the [linked notice](https://github.com/github/dmca/blob/master/2026/03/2026-03-12-morpheapp.md).
- [ReVanced Manager](https://github.com/ReVanced/revanced-manager)
- [ReVanced GmsCore](https://github.com/ReVanced/GmsCore)
