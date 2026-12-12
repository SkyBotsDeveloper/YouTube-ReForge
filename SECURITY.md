# Security and signing

## Verified release

- The project uses the developer-designated official ReVanced GitLab source, Patches 6.1.0 at commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, GPLv3. The source archive, build checksums, and provenance accompany the RVP.
- The signed RVP was checked by the pinned official ReVanced CLI 6.0.0 with its PGP public key, detached signature, Sigstore SLSA provenance bundle, and GitHub repository identity. No bypass flags were used. The PGP key is the existing ReForge project identity, not an upstream ReVanced key.
- The final local APK passed ZIP integrity, package/version/minSdk, ABI/library-hash, patch-log/provenance, `apksigner verify`, and certificate-pin checks. It is signed with the persistent v2 Android release identity. The artifact is private personal-use output and is not uploaded to GitHub.
- The official API reports stable 6.2.1, newer than the used source pin. Its source correspondence, full catalog, signature, and provenance remain unverified; it is not silently substituted.

## Persistent identities and backup

The existing PGP, Android release, and ECDSA update-metadata identities were reused without regeneration or replacement. Private keys are excluded from Git and the APK. The Android signing passphrase was unprotected from its existing CurrentUser DPAPI blob only in process memory for the local release step. GitHub Actions secret values are not recorded here.

The owner-authorized AES-256-GCM encrypted cloud-mounted backup was read back and decrypted for authentication/integrity verification at `G:\YouTube-ReForge-Backup\signing-identities-v2-20261212-133951.ytrbackup`. Provider-side synchronization is not independently confirmed; no physical offline copy exists yet. The owner accepted encrypted cloud backup as the current prerequisite and may add offline media later.

## Build and update controls

- The patcher verifies the PGP signature and Sigstore build provenance with official CLI flags; no verification bypass is used.
- The signing workflow validates source provenance before secret access and signs in a separate job. The proprietary input APK was not uploaded for this release; CI transfer stays explicitly rights-gated.
- Release signing uses the existing persistent Android v2 identity. The PGP, Android, and update-metadata keys remain separate. Secret names are configured in the private repository, but values are not stored in project files.
- The update core verifies canonical signed metadata, HTTPS host allowlists, package/version/certificate/SDK/ABI, anti-downgrade policy, file length, and APK SHA-256; redirects are rejected. The Android adapter uses `PackageInstaller` and Android user confirmation.
- No production update metadata, hostname, updater UI, or hosting service is configured. No GitHub token or other private repository credential is embedded in the APK.

See `UPDATER.md` for current hosting choices. A private host requires owner authorization before setup. Never publicly distribute the proprietary modified YouTube APK. Real-device installation and runtime behavior remain untested.