# Security and signing

## Current state

- The selected official Patches source is available at the developer-designated GitLab project and is pinned in `UPSTREAM_PINS.json`.
- The CI job builds patch source without signing secrets and does not run a YouTube APK through the CLI.
- The ReVanced CLI requires a valid PGP signature plus a valid build attestation/repository identity for each RVP. The project has not yet configured either trust artifact for its locally built bundle.
- Persistent local v2 keys now exist: PGP signer B90DCF91EB8F1B0C46952F58D92D60A005F68783, Android RSA-3072 PKCS#12 release signer (certificate SHA-256 812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780), and encrypted ECDSA P-256 update-metadata signer. Their passphrases are CurrentUser DPAPI-protected; the .secrets ACL grants only the current Windows user and SYSTEM. No offline backup exists.
- An earlier set of local key files remains preserved but its DPAPI passphrase blobs do not decrypt in the current account context; do not use that set. The v2 OpenPGP private export was imported into a clean home and passed a passphrase-file sign/verify check. Its GitHub Actions variable and secrets remain unconfigured.
- Local `gh auth status` reports invalid cached credentials. The connected GitHub API can read and update the private repository but cannot write Actions secrets. The versioned provisioning script refuses to overwrite existing secret names.
- `scripts/backup-signing-identities.ps1` creates an authenticated AES-256-GCM encrypted offline backup using PBKDF2-HMAC-SHA512 (600,000 iterations), then decrypts and hashes the result in memory before publishing the file. `scripts/restore-signing-backup.ps1` authenticates before extracting into a new directory restricted to the current user and SYSTEM. Syntax, a disposable cryptographic round trip, and ciphertext tamper rejection passed. No removable drive was available to back up or restore the actual identities, so they remain unbacked-up.
- The CLI verification bypass option is prohibited by project policy and is not used.

## Release and updater implementation added

- `config/release-profile.json` pins official stable Patches `6.1.0`, source commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, YouTube `20.40.45`, intended package `app.youtube.reforge`, app name `YouTube ReForge`, and the explicit GmsCore/custom-branding/package-name patches. It explicitly disables every safety-sensitive exclusion listed in the feature matrix; other patches retain upstream defaults.
- `scripts/patch-youtube.sh` verifies the pinned CLI digest, PGP signer fingerprint, signed bundle checksums, official CLI PGP+Sigstore verification, source APK Google certificate supplied from an independent Play verification, package/version/manifest, and preservation of native libraries. It rejects split APK input instead of silently dropping components. It outputs a temporary-signed patch stage without access to release keys. `scripts/sign-youtube-apk.sh` separately verifies stage provenance and signs with the existing v2 keystore through `apksigner`'s environment-passphrase interface. The two-job private workflow follows the same separation. No source APK, trusted signed RVP, or release output currently exists, so the pipeline has not run end-to-end.
- `updater/core` now contains strict canonical metadata parsing, P-256/SHA-256 verification, package/certificate/version/SDK/ABI/HTTPS-host checks, no-redirect metadata fetching, and bounded hash-verified APK downloads. The checked-in public key is the public half of the existing v2 key and is pinned by its recorded SHA-256. `scripts/sign-update-metadata.ps1` uses the DPAPI-protected existing key and verifies the resulting signature; it neither exports nor replaces private material.
- `updater/android` contains an API 28+ package/signature/ABI verification and `PackageInstaller` handoff adapter that checks the OS install-source permission and explicitly requires user action on Android 12+. Its manifest fragment declares the permission and a non-exported status receiver. It compiled against Android API 34 in GitHub Actions but is not integrated into an app module. No update hostname, APK, signing backup, Android release secret, or user-facing updater integration exists.

## Required release controls

1. Accept only a genuine, unmodified YouTube APK acquired through an authorized route. Verify the expected package, Google publisher certificate, hash, manifest, and architectures before patching.
2. Review pinned upstream source changes before building. Preserve exact source commits, licensing, build patches, checksums, and build logs.
3. Back up the persistent PGP and Android keys offline by running `pwsh -NoProfile -File D:\YouTube-ReForge\scripts/backup-signing-identities.ps1 -Destination X:\reforge-signing-backup.ytrbackup` with a removable drive substituted for `X:`; retain its recovery phrase separately. Configure the v2 PGP fingerprint variable and protected GitHub secrets using `scripts/configure-github-rvp-signing-secrets.ps1` after reauthenticating the local GitHub CLI. The existing job creates GitHub OIDC Sigstore attestation and requires official CLI verification. Do not place signing secrets in the upstream compilation job.
4. Keep the Android APK signing key and offline backup outside Git and outside the app. Use a separate release job that consumes only a previously reviewed build artifact and exposes no signing key to the upstream Gradle build.
5. Sign APK releases with the same stable project key, then verify package, version, manifest, ABI, and APK certificate.
6. Sign updater metadata with a separate offline-controlled key. The client must verify metadata, APK hash, package, certificate, version/anti-downgrade, Android SDK, and architecture before handing a file to Android's package installer.
7. Restrict workflow permissions; actions are pinned to immutable revisions. Keep build artifacts private and short-lived. Never embed GitHub credentials in an APK.

These controls are incomplete. A checksum from the workflow is an integrity hint, not a publisher signature. Until the independent trust requirements are configured and verified, no locally built RVP or APK is suitable for patching or installation. No private key or passphrase is in Git.

