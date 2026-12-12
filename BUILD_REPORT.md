# Build report

**Updated:** 2026-12-12 (Asia/Kolkata)  
**Status:** First signed, installable YouTube ReForge APK generated and independently checked. Runtime installation, playback, account login, and device behavior remain untested. The APK is a private personal-use build; do not publicly redistribute it.

## Release artifact

- **Path:** `D:\YouTube-ReForge\output\youtube-reforge.apk`
- **Size:** 181,378,864 bytes (173.0 MiB)
- **SHA-256:** `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6`
- **Package / label:** `app.youtube.reforge` / `YouTube ReForge`
- **Version:** YouTube `20.40.45`, Android `versionCode=2000000001` (release workflow run number 1)
- **Minimum Android:** API 28 (Android 9), as declared by the verified manifest
- **Architectures:** `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`; 112 native libraries, byte-for-byte preserved from the input
- **APK signature:** Android Build Tools 36.0.0 `apksigner verify` passed; APK Signature Scheme v3 is valid. The certificate SHA-256 is `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`, matching the existing persistent v2 release identity.
- **Patch count:** 64 patches succeeded and match the saved patch log. This includes six explicitly selected patches and 58 upstream-default enabled patches. The exact names are in `output/youtube-reforge.apk.patch.log` and `output/youtube-reforge.apk.provenance.json`.

Automated validation checked ZIP CRCs, manifest package/label/version/minSdk, signature and certificate, patch-result/provenance agreement, no-bypass verification records, and equality of all 112 native-library hashes against the original. The temporary patch-stage APK was removed after the signed release passed validation. The owner input remains unchanged at `inputs/youtube.apk` (SHA-256 `B7659DA492A1EBD8BD7CEA2909BE4EE1F58E00A2586D65A1C91B2E1E5EC6ACD1`).

## Trusted patch source and features

The source is the ReVanced-developer-designated GitLab repository, Patches `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, GPLv3. It declares YouTube support through `20.40.45`. The signed bundle was built from successful source run [`48868595566`](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48868595566), then signed and verified in [`48952077649`](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48952077649). The official ReVanced CLI 6.0.0 (SHA-256 `c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958`) accepted the PGP signature and GitHub/Sigstore provenance. The local RVP SHA-256 is `1086548d040e5d3d1880a262f375d3b3b31ff9ab576ac22b445f259855266285`; no verification-bypass option was used. The PGP signer is the project's ReForge identity, not an upstream ReVanced signing key. The downloaded verified artifact is `inputs/trusted-rvp-48952077649/`; its GitHub artifact expires 2027-03-12.

ReVanced's official API currently reports stable patch release `6.2.1`, and GitLab exposes `6.1.1-dev.4`, but the matching 6.2.1 source commit, complete catalog, YouTube fingerprint support, and trusted CLI provenance were not verified. RC 1 therefore remains on the verified stable source build 6.1.0; no newer binary or development snapshot was substituted.

The release profile explicitly enabled package rename, ReForge name and adaptive icon, official GmsCore support, monotonic version code, Sentry telemetry disablement, and predictive back. Compatible upstream defaults also applied, including Hide ads, SponsorBlock, Return YouTube Dislike, playback controls, Shorts and layout options. The 16 documented security-sensitive patches remain disabled; see `config/release-profile.json` and `FEATURE_MATRIX.md`.

The upstream API reports a newer stable Patches `6.2.1`; its source correspondence, complete catalog, signature trust chain, CLI provenance, and YouTube compatibility remain unverified. This first release therefore uses the verified 6.1.0 source and its declared target, not an unverified newer bundle.

## Signing, backup, and cloud workflows

The existing PGP, Android release, and update-metadata identities were reused. No private key was regenerated, replaced, committed, or printed. The Android keystore passphrase was decrypted from its existing CurrentUser DPAPI file only in process memory for local signing.

The owner-accepted encrypted cloud-mounted backup was read back and AES-256-GCM decryption/integrity verified at `G:\YouTube-ReForge-Backup\signing-identities-v2-20261212-133951.ytrbackup` (12,013 bytes). The script cannot confirm provider-side synchronization. A physical offline copy is still absent and can be added later.

The GitHub API connector authenticates as `SkyBotsDeveloper` and currently confirms admin access to the private repository. The local `gh` CLI cache now reports invalid cached tokens and cannot connect to `api.github.com`; no account was logged out or reauthenticated. The existing protected secret names and signing fingerprint variable were configured earlier; values are not recorded here. Run `48952077649` completed all source validation, PGP/Sigstore signing, and official CLI verification jobs. A separate `patch-and-sign-youtube.yml` dispatch reserved release run number 1 with `source_apk_privately_uploaded_with_permission=false`; both jobs were skipped and no source APK was transferred. Local patching produced the APK without an upload.

## Updater status

The pure-Java metadata verifier/downloader, GitHub private Release asset policy, user-authorized GitHub App device-flow client, and API 28+ `PackageInstaller` adapter are implemented as separate source components. Device-flow tests use a fake transport and verify repo scoping, polling delays, expiry, and no token use outside the pinned asset API route. Metadata and signature fetches support only GitHub's single documented API-to-release-CDN redirect, with no bearer forwarding. The updater core compiles with `javac -Xlint:all -Werror`; local security self-checks pass. GitHub Actions validation run [48958203236](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48958203236) passed on commit `278c847b60b30d3cef4f9773a014e98f170af27b`, and extended checks [48961812410](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48961812410) passed on `9bde4de16f64bfb73afa41ae9d428644c9fe62dd`. The new device-flow/metadata redirect tests and all release-helper checks passed in [run 48965611662](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48965611662) on commit `fa5136e53becf802a8d7789f2a6e47fa6597ac4d`; Android installer adapter compilation against API 34 passed again. The metadata generator recognizes current Build Tools 36 signer output; its probe against the real signed APK used a reserved `.invalid` hostname and was neither signed nor published.

**Still incomplete:** a ReForge-owned GPL updater patch and Android runtime extension are now present in source, but the cloud patch-bundle compilation, trusted RVP verification, patch application, and signed rebuild have not completed. Release Candidate 1 remains unchanged and contains no updater. No GitHub App is registered/configured, no production update metadata/signature or private Release assets exist, and no in-app flow has been exercised on a device. The extension contains no client secret, PAT, user token, or signing key. Add the App's public client ID as the private repository Actions variable `REFORGE_GITHUB_APP_CLIENT_ID`; details are in `UPDATER.md`.

## Device readiness and project website

`DEVICE_TEST_PLAN.md` now gives the owner a compact Android 9+ smoke checklist with privacy-safe evidence guidance. `scripts/diagnose-device-log.py` filters crash evidence offline and redacts common tokens, bearer values, JWTs, email addresses, and private-key blocks. Its synthetic extraction/redaction self-check passes. This is diagnostic support only; no ADB executable or attached device was available, so runtime installation, playback, login, and vendor behavior remain untested.

The dependency-free static site in `website/` presents the project without a public APK link, external scripts, analytics, or remote assets. Its release metadata explicitly marks distribution unauthorized, device testing incomplete, and updater integration incomplete. The local validator passes its HTML, links/assets, CSP, release-state, and APK/key exclusion checks; the responsive layout has static breakpoint checks but has not been visually rendered. The owner created public website-only repository [`SkyBotsDeveloper/YouTube-ReForge-Website`](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website), and the allowlisted website files and pinned Pages workflow are present. The latest deployment attempt [48965790442](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/actions/runs/48965790442) again failed at initial Pages configuration because GitHub's workflow token cannot create the Pages site through the admin API. **Pages is not live yet.** A repository administrator must run `gh api --method POST repos/SkyBotsDeveloper/YouTube-ReForge-Website/pages -f build_type=workflow`; then rerun the failed Pages workflow. No APK is present in the public repository. The APK must stay out of Pages/public releases.

## Environment and storage

The original APK was patched locally; it was not uploaded to GitHub. Java 17 and the pinned official CLI were reused. Only the required Android Build Tools binaries/JAR were extracted under ignored `.work`; Android Studio, a full SDK, emulator, Docker, and WSL were not installed. The 58.7 MB official Build Tools archive was verified against Google's SDK repository metadata before use. The broken Android SDK junction was not modified.

The private GitHub repository remains `SkyBotsDeveloper/YouTube-ReForge`. Release APK, patch log, and provenance are in the ignored local `output/` directory and must not be committed or publicly uploaded. After removing the disposable 173 MiB patch stage and 58.7 MB Build Tools archive, D: has 187,077,242,880 bytes free (about 174.2 GiB). The installed small Build Tools components and trusted patching inputs remain under ignored `.work`/`inputs`.

## Untested behavior and owner actions

- Android 9+ compatibility is supported by the APK manifest and upstream target, but only real-device tests can verify installation, playback, notifications, Google account behavior, and vendor-specific behavior.
- If the device lacks Google Play Services, the separately installed official ReVanced GmsCore may be required; it is not bundled.
- Real-device verification is a single short owner-run smoke pass in `DEVICE_TEST_PLAN.md`; ADB/device runtime checks are unverified.
- The local website template is mirrored to the public website-only repo but is not live because initial Pages enablement needs repository-admin permission. Run `gh api --method POST repos/SkyBotsDeveloper/YouTube-ReForge-Website/pages -f build_type=workflow`, then rerun the failed Pages deployment.
- Automatic updates are not integrated into RC 1. Source-level UI/patch/extension integration is implemented, but the custom RVP compile/sign/no-bypass CLI verification and updater-enabled rebuild remain pending. The owner must register the GitHub App, enable Device Flow, install it for the private repo with only `Contents: read`, and add its public client ID variable; private release metadata/assets and runtime device checks also remain outstanding. See `UPDATER.md`.
- Provider-side cloud synchronization and a physical offline signing-key backup remain unverified/not present, respectively.
