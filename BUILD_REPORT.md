# Build report

**Date:** 2026-12-12 (client-local date)  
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
| Local GitHub and GitLab DNS | `nslookup` showed the configured resolver at `127.0.0.1` returned no response; local `git ls-remote` and HTTPS HEAD probes failed to resolve both `github.com` and `gitlab.com`. Authorized GitHub/GitLab API and web connectors remain reachable. No DNS or security settings were changed. This is a local terminal resolver restriction, not evidence of upstream shutdown. |
| Broken Android SDK link | Target checked; missing target confirmed. Junction and unrelated files were left untouched. |

The 3.63 GiB `.work` footprint was removed after the cloud build. Local project files now use about 0.15 MiB, and D: free space returned to 174.85 GB. The CI build is configured to avoid retaining a second SDK, Gradle cache, or upstream checkout on the PC.

## Build implementation

- Added `scripts/audit-patches.py` to derive the stable source matrix, direct dependencies, explicit compatibility lists, default-off flags, and helper inventory.
- Added pinned `scripts/build-revanced-patches.sh`. It clones exact official source commits, verifies CLI/Gradle digests, installs minimal SDK build packages, applies documented build-only dependency-resolution patches, compiles `.rvp`, archives corresponding GPL source, and writes checksums/provenance.
- The local Windows build reached `:patches:generateProto` and failed when sandbox process creation of checksum-verified `protoc-4.34.0-windows-x86_64.exe` returned Windows error 623 (illegal system DLL relocation). No security control was changed to work around it.
- Added a Linux GitHub Actions build workflow using pinned actions and least-privilege permissions. Two pre-pin runs completed compilation but produced different `.rvp` hashes (`f69cc695...` and `efcdcc95...`); review found the upstream's moving protobuf plugin coordinate. The pipeline now pins ReVanced's protobuf Gradle plugin to official fork commit `4d2ccc9d92a7571264ede97f02376c5040bb7894`, records its BSD 3-Clause license, and includes its source in the archive. Repeated builds with that immutable dependency pin also succeeded but yielded different `.rvp` hashes (`fb2e7893...`, `ea033401...`, and `96196e7b...`), so the current build is source-pinned but not byte-for-byte reproducible. The latest source build [48833710656](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48833710656) completed successfully; its unsigned audit artifact is 8,660,918 bytes and expires on 2027-03-11. The bundle was not signed because the ReForge PGP fingerprint and protected secrets have not been configured.
- Before the previous artifact expired, the new workflow downloaded artifact `16530711134`, checked its exact SHA-256 `bef12513de17367616bfaa3667f7d6a916880a2c94279d50dcc3b812d5b9f4fb`, and stored the original ZIP bytes inside private artifact `16548056861` (`revanced-patches-original-run-48801169825`). The preservation job succeeded. The outer preservation artifact is 8,663,500 bytes with SHA-256 `042df2e3a60c67af5e34fbc27bcbc8627f2723b8000ecc5424391d7ce09acb13`; it expires 2027-03-11 at 22:42 IST. The original archive has not been copied to the local workspace because local terminal DNS cannot resolve the artifact host.
- Updated the workflow at commit `1c29e99212dfae7f33a5a54115a9ec510dcd9b82`: new build artifacts retain for 90 days; the one-time preservation job retains the exact earlier archive; a separate signing job is configured to create a ReForge PGP signature, create and self-verify a GitHub OIDC Sigstore bundle, then call the official CLI with signature/provenance verification enabled. It uses pinned actions and never passes a bypass flag. Run 13's signing job was skipped because `REFORGE_RVP_SIGNING_FINGERPRINT` is not configured. This PGP key would identify the ReForge build, not the ReVanced upstream developers.
- Added a weekly GitLab `main` drift workflow. It reports changes for human review and does not execute/promote unreviewed upstream code.

## Deliverables and checks

| Deliverable | Status |
| --- | --- |
| Source audit and complete named catalog snapshot | Implemented; CI reconciled 86 named declarations + 27 helper constructions against the pinned source. This is not an official CLI listing. |
| Official `.rvp` build workflow | Compiled successfully in Linux CI with Patches, CLI, Gradle, patches plugin, and protobuf plugin source pins recorded. Run 13's `.rvp` SHA-256 is `1406866a8928fdaa8a1960570cc6b21b0d9da0bd104c7afbc87fc098872fbeb0`; the unsigned audit artifact is ID `16551350689`, 8,660,918 bytes, SHA-256 `445eafb72d9e7c0590ea16115123d83b82de79be84d329fd7ac194bd9d5b2e93`, and expires 2027-03-11. Repeated pinned builds produced different binary hashes. |
| Corresponding source archive / notices | Generated in the latest successful run; includes pinned Patches, Gradle plugin, protobuf plugin, and documented build-only patches. |
| Signed/trusted RVP | Not yet produced. A supported PGP + GitHub OIDC Sigstore signing and official CLI verification job is now implemented, but it is gated until the owner configures `REFORGE_RVP_SIGNING_FINGERPRINT` and the protected secrets `REFORGE_RVP_PGP_PRIVATE_KEY` and `REFORGE_RVP_PGP_PASSPHRASE`. The CLI verification bypass remains unused. |
| Genuine original YouTube APK | Blocked; none supplied or acquired through an authorized verified route. The selected source supports only 20.40.45. |
| Signed installable YouTube ReForge APK | Not produced. |
| ReForge Android app branding/extension | Not implemented. |
| Built-in automatic updater | Not implemented; no app, stable signer, metadata key, or authorized delivery endpoint exists. |
| Cloud APK release/maintenance | Partially implemented: source drift, patch-bundle builds, artifact preservation, and a gated trusted-bundle signing job. No Android APK project, APK input, APK release signer, signed APK workflow, updater implementation, or authorized update host exists. |
| APK signature, manifest, package, SDK, ABI checks | Not run; no APK exists. |
| CLI signature and attestation rejection | Signature and attestation requirements were inspected; the produced unsigned bundle was not passed to the official CLI. No bypass flag was used. |
| Runtime playback/account/device testing | Not run. |

## Next required owner actions

The project can continue after these secure inputs are supplied through authorized channels:

1. Place a genuine, unmodified, authorized YouTube APK at `D:\YouTube-ReForge\inputs\youtube.apk`. The selected official patch source supports YouTube through 20.40.45; the input must also pass package, Google certificate, integrity, minimum SDK, ABI, and patcher fingerprint checks.
2. Provision a persistent ReForge PGP signing key with an offline backup, then configure GitHub variable `REFORGE_RVP_SIGNING_FINGERPRINT` and protected secrets `REFORGE_RVP_PGP_PRIVATE_KEY` / `REFORGE_RVP_PGP_PASSPHRASE`. The workflow will then create and verify the official-CLI trust inputs; it will not treat the key as a ReVanced upstream key.
3. Establish the separate Android APK release key with restricted storage and an offline backup. Choose private update hosting and a separate update-metadata signing key before an updater can be integrated.

Until those are configured, the safe completed result is the pinned source inventory and build pipeline, not an installable app. The workflow and local temporary files do not contain credentials or signing material.

