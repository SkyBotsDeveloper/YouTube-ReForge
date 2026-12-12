# Build report

**Date:** 2026-12-12 (client-local date)  
**Status:** Partial implementation; the pinned official ReVanced patch bundle compiled successfully in GitHub Actions. Persistent release identities now exist locally, but the CI signer is not configured and no trusted `.rvp` or installable APK has been produced.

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
| Local project size | About 0.21 MiB across 63 files, including ignored local signing material; no APK is present. |
| Java | Temurin OpenJDK 17.0.20, reused. |
| Gradle | Pinned 9.3.1 was staged under ignored `.work` for diagnosis, SHA-256 verified, then removed. |
| Android SDK junction | `C:\Users\strad\AppData\Local\Android\Sdk` points to missing `D:\CDriveRelocated\AndroidSDK`. It was inspected and not modified. |
| Gradle cache junction | `C:\Users\strad\.gradle\caches` points to missing `D:\CDriveRelocated\GradleCache`. It was inspected and not modified. |
| Temporary SDK used for diagnosis | Android command-line tools, platform 34, Build Tools 34.0.0 and 36.0.0 were staged under ignored `.work`, not installed into the broken junction, and removed after CI succeeded. |
| Full SDK requirement | Not needed by the official CLI to patch an APK. Platform 34 and Build Tools 36 are required to compile the official patch bundle. The cloud script installs only those packages on an ephemeral runner. |
| Local GitHub and GitLab DNS | `nslookup` showed the configured resolver at `127.0.0.1` returned no response; local `git ls-remote` and HTTPS HEAD probes failed to resolve both `github.com` and `gitlab.com`. Authorized GitHub/GitLab API and web connectors remain reachable. No DNS or security settings were changed. This is a local terminal resolver restriction, not evidence of upstream shutdown. |
| Authenticated GitHub access | The connected GitHub API successfully read and updated private repository `SkyBotsDeveloper/YouTube-ReForge` with owner permissions. The laptop's local `gh auth status` was rechecked on 2026-12-12 and reports invalid cached credentials for all listed accounts; no `GH_TOKEN`/`GITHUB_TOKEN` environment credential is present. A noninteractive Git Credential Manager lookup with browser prompts disabled returned no cached credential. The connector does not expose Actions-secret writes. A local provisioning script is ready for `gh` after reauthentication. |
| Broken Android SDK link | Target checked; missing target confirmed. Junction and unrelated files were left untouched. |

The 3.63 GiB `.work` footprint was removed after the cloud build. Current project files use 0.20 MiB, including the ignored local signing files, and D: has 174.85 GiB free. The CI build is configured to avoid retaining a second SDK, Gradle cache, or upstream checkout on the PC.

## Build implementation

- Added `scripts/audit-patches.py` to derive the stable source matrix, direct dependencies, explicit compatibility lists, default-off flags, and helper inventory.
- Added pinned `scripts/build-revanced-patches.sh`. It clones exact official source commits, verifies CLI/Gradle digests, installs minimal SDK build packages, applies documented build-only dependency-resolution patches, compiles `.rvp`, archives corresponding GPL source, and writes checksums/provenance.
- The local Windows build reached `:patches:generateProto` and failed when sandbox process creation of checksum-verified `protoc-4.34.0-windows-x86_64.exe` returned Windows error 623 (illegal system DLL relocation). No security control was changed to work around it.
- Added a Linux GitHub Actions build workflow using pinned actions and least-privilege permissions. Two pre-pin runs completed compilation but produced different `.rvp` hashes (`f69cc695...` and `efcdcc95...`); review found the upstream's moving protobuf plugin coordinate. The pipeline now pins ReVanced's protobuf Gradle plugin to official fork commit `4d2ccc9d92a7571264ede97f02376c5040bb7894`, records its BSD 3-Clause license, and includes its source in the archive. Repeated builds with that immutable dependency pin also succeeded but yielded different `.rvp` hashes (`fb2e7893...`, `ea033401...`, and `96196e7b...`), so the current build is source-pinned but not byte-for-byte reproducible. The latest source build [48833710656](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48833710656) completed successfully; its unsigned audit artifact is 8,660,918 bytes and expires on 2027-03-11. The bundle was not signed because the ReForge PGP fingerprint and protected secrets have not been configured.
- Before the previous artifact expired, the new workflow downloaded artifact `16530711134`, checked its exact SHA-256 `bef12513de17367616bfaa3667f7d6a916880a2c94279d50dcc3b812d5b9f4fb`, and stored the original ZIP bytes inside private artifact `16548056861` (`revanced-patches-original-run-48801169825`). The preservation job succeeded. The outer preservation artifact is 8,663,500 bytes with SHA-256 `042df2e3a60c67af5e34fbc27bcbc8627f2723b8000ecc5424391d7ce09acb13`; it expires 2027-03-11 at 22:42 IST. The original archive has not been copied to the local workspace because local terminal DNS cannot resolve the artifact host.
- On 2026-12-12, the connected GitHub API reconfirmed the preserved original archive and latest unsigned build artifacts are still present and unexpired through 2027-03-11. They were not downloaded again, avoiding duplicate local storage.
- The follow-up run [48868595566](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48868595566) also completed successfully from the pinned source and produced unsigned audit artifact `16566788598` (8,657,486 bytes; GitHub archive digest `069212b70d4c22e28e847a2772ab981cfd97555da0733d0c32ba1558a05ab54e`; expires 2027-03-11). Its signing job was skipped because the required repository variable and secrets remain unset. This is a duplicate source build; it was not downloaded locally.
- Updated the workflow at commit `1c29e99212dfae7f33a5a54115a9ec510dcd9b82`: new build artifacts retain for 90 days; the one-time preservation job retains the exact earlier archive; a separate signing job is configured to create a ReForge PGP signature, create and self-verify a GitHub OIDC Sigstore bundle, then call the official CLI with signature/provenance verification enabled. It uses pinned actions and never passes a bypass flag. Run 13's signing job was skipped because `REFORGE_RVP_SIGNING_FINGERPRINT` is not configured. This PGP key would identify the ReForge build, not the ReVanced upstream developers.
- The automated reviewer rejected a proposed replacement that generated a fresh empty-passphrase PGP key per run and treated it as the project signer. That would weaken persistent signer identity. It was not committed or used; the protected persistent-key workflow above remains the only release-signing design.
- The initial local signing files were preserved, but their DPAPI passphrase blobs do not decrypt in the current Windows account context and are not used. A separately named v2 identity set was generated without overwriting them. The persistent RSA-3072 OpenPGP signer fingerprint is `B90DCF91EB8F1B0C46952F58D92D60A005F68783`. Its encrypted private-key export imported into a clean GPG home and passed detached-sign and verification checks. Git-for-Windows GPG preserved the CR from Windows CRLF loopback input as part of the passphrase; the cloud workflow now writes that same trailing CR to its temporary passphrase file. A local passphrase-file sign/verify check passed.
- The v2 Android release key is a persistent RSA-3072 PKCS#12 `PrivateKeyEntry`, alias `youtube-reforge-release-v2`, certificate SHA-256 `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`. The separate metadata key is encrypted ECDSA P-256; public PEM SHA-256 `34541543857F9753C247F447973D965F2324F5174685C29F44CEE1E73C6ACED9`. All three v2 passphrases are raw binary Windows CurrentUser DPAPI blobs and passed a write/read/decrypt equality check. The protected `.secrets` root ACL grants access only to the current Windows user and SYSTEM, and child key files inherit it.
- No removable/offline backup target is available. The v2 keys are not considered backed up. Earlier signer files remain preserved and are not used by the release pipeline.
- Added `scripts/backup-signing-identities.ps1` and `scripts/restore-signing-backup.ps1`. The creator requires a new destination on a ready removable drive, checks the protected `.secrets` ACL, encrypts the v2 private identities and their recovery passphrases with PBKDF2-HMAC-SHA512 (600,000 iterations) and AES-256-GCM, verifies an authenticated decrypt-and-SHA-256 round trip in memory, and refuses to overwrite. The restore script authenticates the archive before extracting to a new directory with current-user+SYSTEM-only ACLs. Both scripts passed PowerShell parsing; disposable cryptographic round-trip and tamper-rejection checks passed. The creator has not been run on the real identities because no removable backup drive is available, so the keys are not backed up.
- Added a weekly GitLab `main` drift workflow. It reports changes for human review and does not execute/promote unreviewed upstream code.

## Deliverables and checks

| Deliverable | Status |
| --- | --- |
| Source audit and complete named catalog snapshot | Implemented; CI reconciled 86 named declarations + 27 helper constructions against the pinned source. This is not an official CLI listing. |
| Official `.rvp` build workflow | Compiled successfully in Linux CI with Patches, CLI, Gradle, patches plugin, and protobuf plugin source pins recorded. Run 13's `.rvp` SHA-256 is `1406866a8928fdaa8a1960570cc6b21b0d9da0bd104c7afbc87fc098872fbeb0`; the unsigned audit artifact is ID `16551350689`, 8,660,918 bytes, SHA-256 `445eafb72d9e7c0590ea16115123d83b82de79be84d329fd7ac194bd9d5b2e93`, and expires 2027-03-11. Repeated pinned builds produced different binary hashes. |
| Corresponding source archive / notices | Generated in the latest successful run; includes pinned Patches, Gradle plugin, protobuf plugin, and documented build-only patches. |
| Signed/trusted RVP | Not yet produced. The supported PGP + GitHub OIDC Sigstore and official CLI verification job is implemented. The v2 local signer is validated, but the GitHub CLI credentials are stale and the connector has no Actions-secret write endpoint. `scripts/configure-github-rvp-signing-secrets.ps1` is ready to configure the fingerprint variable and protected secrets after `gh auth login`. The CLI verification bypass remains unused. |
| Genuine original YouTube APK | Blocked; `D:\YouTube-ReForge\inputs\youtube.apk` remains absent. Google Play is the authorized acquisition source found, but this environment has no authenticated Play Store device/session, installed YouTube package, or ADB. No standalone Google APK download or authorized cloud Play acquisition route is available here. Third-party APK archives were not used. The selected stable source supports only 20.40.45. |
| APK release signing key | Persistent v2 RSA-3072 PKCS#12 key and certificate generated and verified locally. No offline backup or CI release secret exists yet, so it is not an operational release signer. |
| Signed installable YouTube ReForge APK | Not produced; no verified compatible APK or trusted RVP exists. The expected path `D:\YouTube-ReForge\output\youtube-reforge.apk` does not exist. |
| ReForge Android app branding/extension | Not implemented. |
| Built-in automatic updater | Not implemented; the v2 metadata signing key exists, but no app/patch integration or authorized update endpoint is configured. |
| Cloud APK release/maintenance | Partially implemented: source drift, patch-bundle builds, artifact preservation, and a gated trusted-bundle signing job. No verified APK input, signed APK workflow, updater integration, or update host exists. |
| APK signature, manifest, package, SDK, ABI checks | Not run; no APK exists. |
| CLI signature and attestation rejection | Signature and attestation requirements were inspected; the produced unsigned bundle was not passed to the official CLI. No bypass flag was used. |
| Local signing checks | v2 encrypted PGP key export/import and detached-signature verification passed; PKCS#12 PrivateKeyEntry and encrypted P-256 metadata key checks passed. These checks do not replace official CLI RVP attestation validation or an APK signature check. |
| Runtime playback/account/device testing | Not run. |

## Next required owner actions

The private repository is readable and writable through the connected GitHub integration, but that connector cannot write Actions secrets. The remaining owner actions are:

1. Obtain YouTube through Google Play on an authorized device and provide its unmodified APK at `inputs\youtube.apk`. It must match the stable source's YouTube 20.40.45 target and pass Google certificate, integrity, manifest, architecture, and official patcher fingerprint checks. This PC has no authorized Play Store session/device to automate acquisition.
2. Reauthenticate GitHub CLI once, then run `pwsh -NoProfile -File D:\YouTube-ReForge\scripts\configure-github-rvp-signing-secrets.ps1`. It provisions the local v2 encrypted PGP key/passphrase and public fingerprint; it refuses to overwrite existing settings.
3. Connect an offline removable drive and run `pwsh -NoProfile -File D:\YouTube-ReForge\scripts\backup-signing-identities.ps1 -Destination X:\YouTube-ReForge\reforge-signing-backup.ytrbackup` (replace `X:` with that drive). Retain the encryption recovery phrase separately from the drive. Then choose/authorize private update hosting; a private GitHub release requires an app authorization mechanism and no repository credential may be embedded in the APK.

Until the compatible APK, trusted RVP, CI signing configuration, and offline key backup exist, the completed result remains the pinned source inventory/build pipeline and local signing identities—not an installable app. No private key or passphrase has been committed or included in a public release.

After creating a backup, the owner can restore it with `scripts/restore-signing-backup.ps1` into a new directory. That directory contains plaintext recovery-passphrase files, so its ACL must be retained and the files protected again before restoring them into `.secrets`.

