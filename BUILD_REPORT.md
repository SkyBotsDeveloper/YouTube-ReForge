# Build report

**Updated:** 2026-12-13 (Asia/Kolkata)  
**Status:** Release Candidate 2 is a signed, structurally verified private candidate with the updater extension embedded; Release Candidate 1 remains unchanged. Public Sigstore provenance and official ReVanced CLI signature verification passed. The updater's GitHub App client ID is not configured, and no device/runtime test has been performed. The updated public Pages site is live and verified.

## Release Candidate 2 (latest; private local candidate)

- **Path:** `D:\YouTube-ReForge\output\youtube-reforge-rc2.apk`
- **Size:** 181,419,824 bytes (about 173.0 MiB)
- **SHA-256:** `6bca287c6d862c103b786bde50726fe707b4ada715ac380ea4b104bd32da1678`
- **Package / label:** `app.youtube.reforge` / `YouTube ReForge`
- **Version:** YouTube `20.40.45`, Android `versionCode=2000000002` (reserved release sequence 2)
- **Minimum Android:** API 28 (Android 9), verified from the signed manifest
- **Architectures:** `arm64-v8a`, `armeabi-v7a`, `x86`, `x86_64`; 112 native libraries byte-for-byte preserved from the input
- **APK signature:** Android Build Tools 36.0.0 `apksigner verify` passed with APK Signature Scheme v3. The certificate SHA-256 is `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`, matching the existing persistent v2 release-key identity. The key identity's `v2` label is not a claim that APK Signature Scheme v2 is present; v3 is the verified scheme and matches RC 1.
- **Patch count:** 65 succeeded: 64 compatible upstream patches plus the ReForge updater patch. No patch failures; patch log and provenance agree.
- **Updater:** Settings preference, updater classes, `REQUEST_INSTALL_PACKAGES`, and non-exported update receiver are embedded and verified. `REFORGE_GITHUB_APP_CLIENT_ID` was empty at build time, so Device Flow is not configured and the updater is not yet operational. No device test is claimed.

The 173 MiB patch-stage APK, its stage sidecars, extracted bundle copy, and temporary signing workspace were removed after validation. The signed RC 2 APK, patch log, and provenance remain in `output/`.

## Release Candidate 1 (preserved)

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

The source is the ReVanced-developer-designated GitLab repository, Patches `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, GPLv3, and declares YouTube support through `20.40.45`. RC 2 used bundle build commit `1753714d06f88bc7cac17315d5a13f80dd5c81d8`, from successful workflow run [`49053682646`](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49053682646). The RVP SHA-256 is `cdf9adda4a2ed45ccc3ddae6be8f78142f5006032311d294f4c690dc28d59f4a`; the signed artifact archive digest is `93341ca2cd28b0bce2ca4d13062078296126f2807bc65a1820d5d4407192e9f3` (artifact ID `16650673258`, expires 2027-03-13). The archive is preserved locally at `inputs/revanced-patches-49053682646-signed.zip`. Cosign published the authorized SLSA provenance to the public Sigstore transparency log (entry index `4372775261`) and self-verified it; official ReVanced CLI 6.0.0 (SHA-256 `c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958`) accepted the PGP signature, Sigstore provenance, repository identity, and patch catalog without bypasses. The predicate records the workflow/ref, build commit, bundle digest, pinned public upstream dependency commits, and hosted-runner identity; no source contents or user name/email were published. The PGP signer is the project's ReForge identity, not an upstream ReVanced signing key.

After the documentation sync, maintenance workflow run [`49056542434`](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49056542434) rebuilt the pinned bundle and again passed Cosign and official CLI verification. Its artifact digest is `81def48ebaaea7bf70b2914fb932f0febdee4367e9632948ff4fd532d027f0b9` (artifact ID `16651987844`, 90-day Actions retention). This later bundle was not used to patch RC 2; it is left in GitHub Actions rather than copied locally to avoid duplicating the preserved release input.

ReVanced's official API currently reports stable patch release `6.2.1`, and GitLab exposes `6.1.1-dev.4`, but the matching 6.2.1 source commit, complete catalog, YouTube fingerprint support, and trusted CLI provenance were not verified. RC 2 therefore remains on the verified stable source build 6.1.0; no newer binary or development snapshot was substituted.

The release profile explicitly enabled package rename, ReForge name and adaptive icon, official GmsCore support, monotonic version code, Sentry telemetry disablement, and predictive back. Compatible upstream defaults also applied, including Hide ads, SponsorBlock, Return YouTube Dislike, playback controls, Shorts and layout options. The 16 documented security-sensitive patches remain disabled; see `config/release-profile.json` and `FEATURE_MATRIX.md`.

The upstream API reports a newer stable Patches `6.2.1`; its source correspondence, complete catalog, signature trust chain, CLI provenance, and YouTube compatibility remain unverified. This first release therefore uses the verified 6.1.0 source and its declared target, not an unverified newer bundle.

## Signing, backup, and cloud workflows

The existing PGP, Android release, and update-metadata identities were reused. No private key was regenerated, replaced, committed, or printed. The Android keystore passphrase was decrypted from its existing CurrentUser DPAPI file only in process memory for local signing.

The owner-accepted encrypted cloud-mounted backup was read back and AES-256-GCM decryption/integrity verified at `G:\YouTube-ReForge-Backup\signing-identities-v2-20261212-133951.ytrbackup` (12,013 bytes). The script cannot confirm provider-side synchronization. A physical offline copy is still absent and can be added later.

The GitHub API connector authenticates as `SkyBotsDeveloper` and currently confirms admin access to the private repository. The local `gh` CLI cache now reports invalid cached tokens and cannot connect to `api.github.com`; no account was logged out or reauthenticated. The existing protected secret names and signing fingerprint variable were configured earlier; values are not recorded here. Run `48952077649` completed all source validation, PGP/Sigstore signing, and official CLI verification jobs. A separate `patch-and-sign-youtube.yml` dispatch reserved release run number 1 with `source_apk_privately_uploaded_with_permission=false`; both jobs were skipped and no source APK was transferred. Local patching produced the APK without an upload.

## Updater status

The pure-Java metadata verifier/downloader, GitHub private Release asset policy, user-authorized GitHub App device-flow client, and API 28+ `PackageInstaller` adapter are implemented as separate source components. Device-flow tests use a fake transport and verify repo scoping, polling delays, expiry, and no token use outside the pinned asset API route. Metadata and signature fetches support only GitHub's single documented API-to-release-CDN redirect, with no bearer forwarding. The updater core compiles with `javac -Xlint:all -Werror`; local security self-checks pass. GitHub Actions validation run [48958203236](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48958203236) passed on commit `278c847b60b30d3cef4f9773a014e98f170af27b`, and extended checks [48961812410](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48961812410) passed on `9bde4de16f64bfb73afa41ae9d428644c9fe62dd`. The new device-flow/metadata redirect tests and all release-helper checks passed in [run 48965611662](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/48965611662) on commit `fa5136e53becf802a8d7789f2a6e47fa6597ac4d`; Android installer adapter compilation against API 34 passed again. The metadata generator recognizes current Build Tools 36 signer output; its probe against the real signed APK used a reserved `.invalid` hostname and was neither signed nor published.

RC 2's custom RVP now passed both Cosign verification and official CLI signature/provenance verification in [run 49053682646](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49053682646), after the owner authorized the required public Sigstore record. A preceding run `49053112449` built the RVP but exited on a trailing carriage-return shell-script error; that artifact was unsigned and was not trusted or used. A keep-rule overlay retains the reflection-instantiated updater class through R8. The new trusted bundle was applied locally and signed without uploading the proprietary source APK or release key. No GitHub App is registered/configured, no production update metadata/signature or private Release assets exist, and no updater flow or playback/login has been exercised on a device. The extension contains no client secret, PAT, user token, or signing key. The owner must configure `REFORGE_GITHUB_APP_CLIENT_ID` before the app's Device Flow can operate; details are in `UPDATER.md`.

## Device readiness and project website

`DEVICE_TEST_PLAN.md` now gives the owner a compact Android 9+ smoke checklist with privacy-safe evidence guidance. `scripts/diagnose-device-log.py` filters crash evidence offline and redacts common tokens, bearer values, JWTs, email addresses, and private-key blocks. Its synthetic extraction/redaction self-check passes. This is diagnostic support only; no ADB executable or attached device was available, so runtime installation, playback, login, and vendor behavior remain untested.

The dependency-free static site in `website/` presents the project without an APK link, external scripts, analytics, or remote assets. It reports RC 2's hash, certificate, 65 patches, embedded updater state, no configured client ID, no device test, and no authorized download. Local validation and the Pages workflow's validation/deployment both passed. Website-only commit `e9fadaa3fb7b2c5749dfc086ed29624038dddcb1` deployed in [run 49055445956](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/actions/runs/49055445956); the workflow reported [https://skybotsdeveloper.github.io/YouTube-ReForge-Website/](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/), and direct HTTPS fetches returned `200 OK` with RC 2 metadata and no APK download. The public repository tree contains only site files, assets, validator, and Pages workflow; no APK or signing material is included.

## Environment and storage

The original APK was patched locally; it was not uploaded to GitHub. Java 17 and the pinned official CLI were reused. Only the required Android Build Tools binaries/JAR were extracted under ignored `.work`; Android Studio, a full SDK, emulator, Docker, and WSL were not installed. The 58.7 MB official Build Tools archive was verified against Google's SDK repository metadata before use. The broken Android SDK junction was not modified.

The private GitHub repository remains `SkyBotsDeveloper/YouTube-ReForge`. RC 1, RC 2, and release sidecars remain local and are not committed or publicly uploaded. The verified 8.7 MB signed RVP artifact archive is preserved at `inputs/revanced-patches-49053682646-signed.zip`; its temporary extracted copy and the 173 MiB RC 2 patch-stage APK were removed after signing. The 4 MiB Build Tools components remain under `.work`; D: has 197,131,284,480 bytes free (about 183.59 GiB).

## Untested behavior and owner actions

- Android 9+ compatibility is supported by the APK manifest and upstream target, but only real-device tests can verify installation, playback, notifications, Google account behavior, and vendor-specific behavior.
- If the device lacks Google Play Services, the separately installed official ReVanced GmsCore may be required; it is not bundled.
- Real-device verification is a single short owner-run smoke pass in `DEVICE_TEST_PLAN.md`; ADB/device runtime checks are unverified.
- The public website is deployed and verified at [https://skybotsdeveloper.github.io/YouTube-ReForge-Website/](https://skybotsdeveloper.github.io/YouTube-ReForge-Website/). The RC 2 page and metadata return HTTP 200 and expose no APK asset.
- RC 2 embeds the updater and passes bytecode/manifest and updater security checks, but Device Flow cannot start until the owner registers a GitHub App, enables Device Flow, installs it for the private repo with only `Contents: read`, and adds its public client ID as the Actions variable `REFORGE_GITHUB_APP_CLIENT_ID`. The owner must then rebuild with that public ID and perform the short real-device checklist; private release metadata/assets remain unpublished. See `UPDATER.md`.
- Provider-side cloud synchronization and a physical offline signing-key backup remain unverified/not present, respectively.
