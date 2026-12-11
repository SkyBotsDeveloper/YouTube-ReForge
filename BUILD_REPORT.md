# Build report

**Date:** 2026-12-11 (client-local date)  
**Status:** Partial implementation; the pinned official ReVanced patch bundle compiled successfully in GitHub Actions. No trusted `.rvp` or installable APK has been produced.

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
| Current D: free space | 174.85 GB after removing the verified project-generated `.work` directory (3.63 GiB). |
| Local project size | 0.15 MiB across 21 files after cleanup; no APK is present. |
| Java | Temurin OpenJDK 17.0.20, reused. |
| Gradle | Pinned 9.3.1 was staged under ignored `.work` for diagnosis, SHA-256 verified, then removed. |
| Android SDK junction | `C:\Users\strad\AppData\Local\Android\Sdk` points to missing `D:\CDriveRelocated\AndroidSDK`. It was inspected and not modified. |
| Gradle cache junction | `C:\Users\strad\.gradle\caches` points to missing `D:\CDriveRelocated\GradleCache`. It was inspected and not modified. |
| Temporary SDK used for diagnosis | Android command-line tools, platform 34, Build Tools 34.0.0 and 36.0.0 were staged under ignored `.work`, not installed into the broken junction, and removed after CI succeeded. |
| Full SDK requirement | Not needed by the official CLI to patch an APK. Platform 34 and Build Tools 36 are required to compile the official patch bundle. The cloud script installs only those packages on an ephemeral runner. |
| Local GitHub and GitLab DNS | Default sandbox `Resolve-DnsName` returned access denied for GitHub, API GitHub, and GitLab; local `git ls-remote` also could not resolve GitLab. Prior authorized elevated network diagnostics resolved public GitHub and GitLab independently, and GitLab `main`/`dev` heads matched the inspected commits. This is consistent with sandbox networking, not evidence of upstream shutdown. |
| Broken Android SDK link | Target checked; missing target confirmed. Junction and unrelated files were left untouched. |

The 3.63 GiB `.work` footprint was removed after the cloud build. Local project files now use about 0.15 MiB, and D: free space returned to 174.85 GB. The CI build is configured to avoid retaining a second SDK, Gradle cache, or upstream checkout on the PC.

## Build implementation

- Added `scripts/audit-patches.py` to derive the stable source matrix, direct dependencies, explicit compatibility lists, default-off flags, and helper inventory.
- Added pinned `scripts/build-revanced-patches.sh`. It clones exact official source commits, verifies CLI/Gradle digests, installs minimal SDK build packages, applies documented build-only dependency-resolution patches, compiles `.rvp`, archives corresponding GPL source, and writes checksums/provenance.
- The local Windows build reached `:patches:generateProto` and failed when sandbox process creation of checksum-verified `protoc-4.34.0-windows-x86_64.exe` returned Windows error 623 (illegal system DLL relocation). No security control was changed to work around it.
- Added a Linux GitHub Actions build workflow using pinned actions, `contents: read`, no secrets, and three-day artifacts. Two pre-pin runs completed compilation but produced different `.rvp` hashes (`f69cc695...` and `efcdcc95...`); review found the upstream's moving protobuf plugin coordinate. The pipeline now pins ReVanced's protobuf Gradle plugin to official fork commit `4d2ccc9d92a7571264ede97f02376c5040bb7894`, records its BSD 3-Clause license, and includes its source in the archive. Repeated builds with that immutable dependency pin also succeeded but yielded different `.rvp` hashes (`fb2e7893...`, `ea033401...`, and `96196e7b...`), so the current build is source-pinned but not byte-for-byte reproducible. Latest run [48801169825](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48801169825) completed in 5m47s. Its private artifact ZIP is 8,661,192 bytes, SHA-256 `bef12513de17367616bfaa3667f7d6a916880a2c94279d50dcc3b812d5b9f4fb`, and expires on 2026-12-14 at 19:56 IST. Its `.rvp` SHA-256 is `96196e7b0c59e739cb15d7cf071cba216ac5c5c382a89606178c0cfea41f477f`.
- Added a weekly GitLab `main` drift workflow. It reports changes for human review and does not execute/promote unreviewed upstream code.

## Deliverables and checks

| Deliverable | Status |
| --- | --- |
| Source audit and complete named catalog snapshot | Implemented; CI reconciled 86 named declarations + 27 helper constructions against the pinned source. This is not an official CLI listing. |
| Official `.rvp` build workflow | Compiled successfully in Linux CI with Patches, CLI, Gradle, patches plugin, and protobuf plugin source pins recorded; repeated pinned builds produced different binary hashes. |
| Corresponding source archive / notices | Generated in the latest successful run; includes pinned Patches, Gradle plugin, protobuf plugin, and documented build-only patches. |
| Signed/trusted RVP | Blocked. Official CLI requires PGP signature/public key and Sigstore build provenance. No ReForge RVP signer or supported private-repository attestation is configured. Bypass is prohibited. |
| Genuine original YouTube APK | Blocked; none supplied or acquired through an authorized verified route. The selected source supports only 20.40.45. |
| Signed installable YouTube ReForge APK | Not produced. |
| ReForge Android app branding/extension | Not implemented. |
| Built-in automatic updater | Not implemented; no app, stable signer, metadata key, or authorized delivery endpoint exists. |
| Cloud APK release/maintenance | Partially implemented: source drift and patch-bundle builds only. No APK publication, secrets, or release-signing job exists. |
| APK signature, manifest, package, SDK, ABI checks | Not run; no APK exists. |
| CLI signature and attestation rejection | Signature and attestation requirements were inspected; the produced unsigned bundle was not passed to the official CLI. No bypass flag was used. |
| Runtime playback/account/device testing | Not run. |

## Next required owner actions

The project can continue after these secure inputs are supplied through authorized channels:

1. Provide a genuine unmodified YouTube APK from an authorized source (or a trusted acquisition path) and a reliable Google publisher-certificate reference. It must be version 20.40.45 or earlier and pass the official patcher fingerprints.
2. Establish a stable RVP signing trust root and enable GitHub artifact attestations for the private repository if the plan supports them. The official CLI requires both PGP signature and provenance attestation.
3. Securely configure a persistent Android release key and offline backup, plus a separate update-metadata signing key and authorized update hosting.

Until those are configured, the safe completed result is the pinned source inventory and build pipeline, not an installable app. The workflow and local temporary files do not contain credentials or signing material.
