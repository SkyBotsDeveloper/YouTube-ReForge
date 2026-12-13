# Build report

**Updated:** 2026-12-13 (Asia/Kolkata)  
**Status (2026-12-13):** RC 1 and RC 2 are preserved; RC 2 remains a signed, structurally verified local candidate. The main source repository is public at head `94f9a4fc7873601e1138c1a335dd312b311d7d03`. Its public-history audit found owner name/email metadata in the 103 reachable commits; no signing key, token, DPAPI secret, password, recovery phrase, or APK binary was found in the reachable text blobs or available logs. RC 2 still embeds the now-public source-repository updater endpoint and is not operational. Local source now targets a dedicated private release repository and tightens its asset policy, but this revised updater is unbuilt. Environment-scoped signing-secret helpers and a private-release publisher are also local and unexecuted. The website repository's current source still links its owner download button to Releases in the public source repo; corrected local site files are not deployed. No RC 3 or phone test was generated.

## Release Candidate 2 (latest; private local candidate)

- **Path:** `output/youtube-reforge-rc2.apk`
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

- **Path:** `output/youtube-reforge.apk`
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

The owner-accepted encrypted cloud-mounted backup was read back and AES-256-GCM decryption/integrity verified (12,013 bytes). The script cannot confirm provider-side synchronization. A physical offline copy is still absent and can be added later.

The GitHub API connection confirms that `SkyBotsDeveloper/YouTube-ReForge` is public and exposes a single unprotected `main` branch. The laptop's local `gh` DNS lookup for `api.github.com` still fails; the connected GitHub API worked independently. The secret-scanning endpoint is not available through that connector, so the custom history/log pattern scan is not an absolute guarantee. The original APK stayed on the laptop for RC 2; the rights-gated CI source-transfer flag was false and the patch-and-sign jobs were skipped.

## Updater status

The pure-Java metadata verifier/downloader and GitHub App Device Flow client remain separate source components. The core self-check covers source-repository token exclusion, repository-scoped Device Flow, expiry, signature and metadata rejection checks. The corrected Android UI requests download consent, supports optional Wi-Fi-only mode, progress and cancellation. The private release locator now requires the three exact asset names in uploaded state and pins the current REST API version. Release-metadata generation rejects APKs whose actual manifest minimum is below API 28. The Android adapter compiled against Android API 34 in source PR CI run `49095614328`; it has not yet been integrated into a rebuilt APK. GitHub's current documentation supports Device Flow repository scoping and GitHub App user-token access to Release assets with Contents read; this is not a live token test, because no App is registered and the private repository has no release assets.

The private-release CLI publisher now requires explicit `-AuthorizePrivateApkTransfer`, a device record tied to the exact APK hash, a private owner-controlled repository, a strictly newer signed app identity, and an immutable prior release tag. It opens a draft, stores exactly three assets, locally signs release metadata with the existing v2 identity, verifies the asset set, and only then publishes. The APK is hard-linked into temporary staging so no second 173 MiB local copy is created. This script and environment-secret migration helpers passed source review only; they were not run against GitHub, did not read signing keys, and did not upload APK bytes.

RC 2's custom RVP now passed both Cosign verification and official CLI signature/provenance verification in [run 49053682646](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49053682646), after the owner authorized the required public Sigstore record. A preceding run `49053112449` built the RVP but exited on a trailing carriage-return shell-script error; that artifact was unsigned and was not trusted or used. A keep-rule overlay retains the reflection-instantiated updater class through R8. The new trusted bundle was applied locally and signed without uploading the proprietary source APK or release key. No GitHub App is registered/configured, no production update metadata/signature or private Release assets exist, and no updater flow or playback/login has been exercised on a device. The extension contains no client secret, PAT, user token, or signing key. The owner must configure `REFORGE_GITHUB_APP_CLIENT_ID` before the app's Device Flow can operate; details are in `UPDATER.md`.

## Device readiness and project website

`DEVICE_TEST_PLAN.md` now gives the owner a compact Android 9+ smoke checklist with privacy-safe evidence guidance. `scripts/diagnose-device-log.py` filters crash evidence offline and redacts common tokens, bearer values, JWTs, email addresses, and private-key blocks. Its synthetic extraction/redaction self-check passes. This is diagnostic support only; no ADB executable or attached device was available, so runtime installation, playback, login, and vendor behavior remain untested.

Pages run `49095909862` deployed the latest metadata correction; it confirms the private repository exists while keeping release download unavailable. No APK is hosted on Pages.

## Environment and storage

The original APK was patched locally; it was not uploaded to GitHub. Java 17 and the pinned official CLI were reused. Only the required Android Build Tools binaries/JAR were extracted under ignored `.work`; Android Studio, a full SDK, emulator, Docker, and WSL were not installed. The 58.7 MB official Build Tools archive was verified against Google's SDK repository metadata before use. The broken Android SDK junction was not modified.

The public source repository is `SkyBotsDeveloper/YouTube-ReForge`; the private delivery repository `SkyBotsDeveloper/YouTube-ReForge-Private-Releases` is verified private (ID `1494841928`) and currently has documentation only. RC 1, RC 2, and release sidecars remain local and are not committed or publicly uploaded. The verified 8.7 MB signed RVP archive remains at `inputs/revanced-patches-49053682646-signed.zip`; temporary extracted copies and the 173 MiB RC 2 patch-stage APK were removed after signing. The 4 MiB Build Tools components remain under `.work`; the earlier storage report recorded about 183.59 GiB free on D:.

## Revalidation in this continuation

- Recomputed both preserved APK SHA-256 values; RC 1 and RC 2 match the recorded digests. RC 2 passed `apksigner verify` with exactly one signer and APK Signature Scheme v3, and `aapt dump badging` reported `app.youtube.reforge`, version `20.40.45`, versionCode `2000000002`, minimum API 28, and four native ABIs.
- Recompiled the dependency-free Java updater core with `javac -Xlint:all -Werror`; its signature, tamper, identity, replay, ABI, API-floor, host/redirect, GitHub Device Flow scoping, token expiry, and v2 trust-anchor checks passed.
- The Python feature-matrix, diagnostic-redaction, and website-validation self-checks passed. All six local workflow YAML files parsed. Signing helper, environment helper, metadata signer, and private publisher PowerShell AST parsing passed.
- The website validator now rejects the inaccurate implication that RC 2 can use private delivery: its release metadata and copy explicitly state the embedded endpoint still targets the public source repository and that the private-delivery retarget is unbuilt. This corrected website remains local; the latest remote Pages workflow run succeeded on older site content.
- Android adapter compilation and live GitHub App/private-asset tests could not run: no local `android.jar`, private delivery repository, or registered App is available. No RC 3 was built and no device runtime test is claimed.

## Untested behavior and owner actions

- Android 9+ compatibility is supported by the APK manifest and upstream target, but only real-device tests can verify installation, playback, notifications, Google account behavior, and vendor-specific behavior.
- If the device lacks Google Play Services, the separately installed official ReVanced GmsCore may be required; it is not bundled.
- Real-device verification is a single short owner-run smoke pass in `DEVICE_TEST_PLAN.md`; ADB/device runtime checks are unverified.
- The Pages repository is public and its latest deployment workflow run succeeded, but the remote site source still links to the public source repository's Releases page. The site correction remains local and needs safe publication and a Pages run.
- RC 2's embedded endpoint points to public source releases and cannot fetch private assets. The private delivery repository is verified private and documentation-only. Corrected source remains in draft PR #1; CI passed, but no rebuilt APK exists. The source main branch and signing Environments still need owner-admin protection before the PR can be merged or signing secrets used. Register/install the read-only Device Flow GitHub App, run the updater variable helper with its public client ID, then review and merge the source PR. Do not upload an APK until the owner explicitly authorizes that specific private transfer.
- The owner directed that the 103-commit history not be rewritten; all historical commits and references remain preserved. GitHub email privacy is enabled, and GitHub API-created commits in the private delivery repository were verified to use the account noreply address. The source PR commit identity will be verified before its branch ref is exposed. The local checkout has no `.git` metadata and local `gh` cannot resolve/connect to GitHub, so changes were not pushed using a commit identity that could repeat the email exposure.
- Provider-side cloud synchronization and a physical offline signing-key backup remain unverified/not present, respectively.

## Current continuation state (2026-12-13)

The owner-created `SkyBotsDeveloper/YouTube-ReForge-Private-Releases` repository was verified through GitHub API as private, ID `1494841928`. It now has only documentation and owner CODEOWNERS; no APK, release asset, signing secret, or recovery material was uploaded. Its `main` branch is not yet protected. The public source and public Pages repositories remain public.

The pending public source corrections are in draft [PR #1](https://github.com/SkyBotsDeveloper/YouTube-ReForge/pull/1), one ordinary fast-forward commit from the unchanged main head. The commit author and committer were verified as GitHub noreply before exposing the branch. It changes 46 paths; the 47 local candidate text/source files were scanned, including the unchanged feature matrix. The PR contains no APK, keystore, signing key, credentials, recovery phrase, source APK, or secret path. No history was rewritten.

GitHub Actions run [`49095614328`](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49095614328) passed for the draft PR. It compiled and ran the dependency-free updater security suite and compiled the Android adapter against Android API 34 on the hosted runner. This is compile/test evidence only, not a device runtime test. The source PR is intentionally not merged while main remains unprotected and the signing Environments/legacy secret migration are unverified.

The public website correction was merged by [website PR #2](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/pull/2). Pages deployment run [`49095909862`](https://github.com/SkyBotsDeveloper/YouTube-ReForge-Website/actions/runs/49095909862) completed successfully and produced the URL `https://skybotsdeveloper.github.io/YouTube-ReForge-Website/`. Its release metadata states `downloadUrl: null`, download unavailable, public distribution unauthorized, private repository provisioned, and updater operational false. The Pages artifact is 45,068 bytes and was validated from the corrected source. The execution host cannot fetch the public `github.io` URL directly, so HTTP read-back of the served JSON remains unavailable; the authenticated repository content and successful Pages deploy are verified.

GitHub docs state secret scanning is automatically available on public repositories; the GitHub connector cannot read the alert list, so alert state is unverified. Local `gh api user` and DNS for `api.github.com` fail in this execution environment. The connected GitHub API can read/write repository contents and PRs but not administer rulesets, Actions permissions, Environments, or secrets. `scripts/configure-public-github-security.ps1` and `scripts/configure-public-signing-environments.ps1` prepare those settings for the owner CLI. The exact CI check name is `validate`.

No GitHub App is registered and no client ID is configured. The updater remains fail-closed; RC 1 and RC 2 are unchanged, RC 3 was not built, and no real-device installation/login/playback has been tested. The owner must create the Device Flow GitHub App with only repository Contents read, install it only on the private delivery repo, run `scripts/configure-private-updater-vars.ps1` with its public `Iv1.` Client ID, apply the source security/Environment helpers, then review/merge the source PR. A separate explicit authorization is still required before any APK transfer to the private Releases repository.