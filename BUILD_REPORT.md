# Build report

**Date:** 2026-12-11 (client-local date)  
**Status:** Partial implementation; patch-bundle cloud build is configured. No APK has been produced.

## Upstream decision

The official ReVanced status announcement names its temporary GitLab project, which is reachable and licensed under GPL version 3. The stable pin is Patches `6.1.0` / commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`. It declares YouTube compatibility through `20.40.45`; `dev` is a prerelease and offers no newer target. The source is technically compatible with official CLI `6.0.0` / Patcher `22.0.0`.

An official source inventory is recorded in `FEATURE_MATRIX.md`: 51 named YouTube patches, 11 named shared patches, 24 named universal patches, and 27 unnamed helper constructions. The report enumerates dependencies and source compatibility declarations and excludes universal security weakening, data exposure, age-signal falsification, and integrity/license bypass patches from the planned profile.

Morphe, Anddea/RVX, LibreTube, and NewPipe were investigated. Morphe covers newer YouTube releases and preserves the original client but uses its own manager/bundle chain and has additional NOTICE/branding conditions. Anddea is a separate GPL fork with a different ReSeam toolchain. LibreTube and NewPipe are different frontends without standard Google account sign-in or official ReVanced patch compatibility. The selected official GitLab source remains primary.

## Environment and storage

| Item | Observation |
| --- | --- |
| Local workspace Git metadata | No writable `.git` directory; project updates are synchronized through the authorized connected GitHub API. |
| Private GitHub repository | `SkyBotsDeveloper/YouTube-ReForge`, default branch `main`; repository remains private. |
| Initial D: free space | 174.85 GB reported during the original inspection. |
| Current D: free space | 171.18 GB; temporary `.work` tool/source files use about 3.63 GiB. |
| Java | Temurin OpenJDK 17.0.20, reused. |
| Gradle | Pinned 9.3.1 staged under ignored `.work`; SHA-256 verified. |
| Android SDK junction | `C:\Users\strad\AppData\Local\Android\Sdk` points to missing `D:\CDriveRelocated\AndroidSDK`. It was inspected and not modified. |
| Gradle cache junction | `C:\Users\strad\.gradle\caches` points to missing `D:\CDriveRelocated\GradleCache`. It was inspected and not modified. |
| Temporary SDK used for diagnosis | Android command-line tools, platform 34, Build Tools 34.0.0 and 36.0.0 under ignored `.work`; not installed into the broken junction. |
| Full SDK requirement | Not needed by the official CLI to patch an APK. Platform 34 and Build Tools 36 are required to compile the official patch bundle. The cloud script installs only those packages on an ephemeral runner. |
| Local GitHub and GitLab DNS | Default sandbox `Resolve-DnsName` returned access denied for GitHub, API GitHub, and GitLab; local `git ls-remote` also could not resolve GitLab. Prior authorized elevated network diagnostics resolved public GitHub and GitLab independently, and GitLab `main`/`dev` heads matched the inspected commits. This is consistent with sandbox networking, not evidence of upstream shutdown. |
| Broken Android SDK link | Target checked; missing target confirmed. Junction and unrelated files were left untouched. |

The current local `.work` footprint is about 3.63 GiB. It is diagnostic-only and ignored by Git. The CI build is configured to avoid retaining a second SDK, Gradle cache, or upstream checkout on the PC.

## Build implementation

- Added `scripts/audit-patches.py` to derive the stable source matrix, direct dependencies, explicit compatibility lists, default-off flags, and helper inventory.
- Added pinned `scripts/build-revanced-patches.sh`. It clones exact official source commits, verifies CLI/Gradle digests, installs minimal SDK build packages, applies documented build-only dependency-resolution patches, compiles `.rvp`, archives corresponding GPL source, and writes checksums/provenance.
- The local Windows build reached `:patches:generateProto` and failed when sandbox process creation of checksum-verified `protoc-4.34.0-windows-x86_64.exe` returned Windows error 623 (illegal system DLL relocation). No security control was changed to work around it.
- Added a Linux GitHub Actions build workflow using pinned actions, `contents: read`, no secrets, and three-day artifacts. It should be triggered by the project commit or can be manually dispatched. Its first run has not completed yet at report time.
- Added a weekly GitLab `main` drift workflow. It reports changes for human review and does not execute/promote unreviewed upstream code.

## Deliverables and checks

| Deliverable | Status |
| --- | --- |
| Source audit and complete named catalog snapshot | Implemented; 86 named declarations + 27 helper constructions; not yet reconciled against a signed built `.rvp`. |
| Reproducible official `.rvp` build workflow | Implemented; CI run pending. |
| Corresponding GPL source archive / source notices | Implemented in the build script; not yet generated by a successful CI run. |
| Signed/trusted RVP | Blocked. Official CLI requires PGP signature/public key and Sigstore build provenance. No ReForge RVP signer or supported private-repository attestation is configured. Bypass is prohibited. |
| Genuine original YouTube APK | Blocked; none supplied or acquired through an authorized verified route. The selected source supports only 20.40.45. |
| Signed installable YouTube ReForge APK | Not produced. |
| ReForge Android app branding/extension | Not implemented. |
| Built-in automatic updater | Not implemented; no app, stable signer, metadata key, or authorized delivery endpoint exists. |
| Cloud APK release/maintenance | Partially implemented: source drift and patch-bundle builds only. No APK publication, secrets, or release-signing job exists. |
| APK signature, manifest, package, SDK, ABI checks | Not run; no APK exists. |
| CLI signature and attestation rejection | Source code and CLI help were inspected; no unauthorized/untrusted bundle was run through CLI to bypass or test patching. |
| Runtime playback/account/device testing | Not run. |

## Next required owner actions

The project can continue after these secure inputs are supplied through authorized channels:

1. Provide a genuine unmodified YouTube APK from an authorized source (or a trusted acquisition path) and a reliable Google publisher-certificate reference. It must be version 20.40.45 or earlier and pass the official patcher fingerprints.
2. Establish a stable RVP signing trust root and enable GitHub artifact attestations for the private repository if the plan supports them. The official CLI requires both PGP signature and provenance attestation.
3. Securely configure a persistent Android release key and offline backup, plus a separate update-metadata signing key and authorized update hosting.

Until those are configured, the safe completed result is the pinned source inventory and build pipeline, not an installable app. The workflow and local temporary files do not contain credentials or signing material.
