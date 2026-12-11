# Security and signing

## Current state

- The selected official Patches source is available at the developer-designated GitLab project and is pinned in `UPSTREAM_PINS.json`.
- The CI job builds patch source without signing secrets and does not run a YouTube APK through the CLI.
- The ReVanced CLI requires a valid PGP signature plus a valid build attestation/repository identity for each RVP. The project has not yet configured either trust artifact for its locally built bundle.
- No production APK signing key, update-metadata key, GitHub secret, or APK exists. No key was generated or committed.
- The CLI verification bypass option is prohibited by project policy and is not used.

## Required release controls

1. Accept only a genuine, unmodified YouTube APK acquired through an authorized route. Verify the expected package, Google publisher certificate, hash, manifest, and architectures before patching.
2. Review pinned upstream source changes before building. Preserve exact source commits, licensing, build patches, checksums, and build logs.
3. Configure a persistent PGP key for project-built RVPs, verify its public-key fingerprint out of band, and configure a GitHub Sigstore attestation if the private repository's plan supports it. The official CLI must verify both. Do not place signing secrets in the upstream compilation job.
4. Keep the Android APK signing key and offline backup outside Git and outside the app. Use a separate release job that consumes only a previously reviewed build artifact and exposes no signing key to the upstream Gradle build.
5. Sign APK releases with the same stable project key, then verify package, version, manifest, ABI, and APK certificate.
6. Sign updater metadata with a separate offline-controlled key. The client must verify metadata, APK hash, package, certificate, version/anti-downgrade, Android SDK, and architecture before handing a file to Android's package installer.
7. Restrict workflow permissions; actions are pinned to immutable revisions. Keep build artifacts private and short-lived. Never embed GitHub credentials in an APK.

These controls are not completed. A checksum from the workflow is an integrity hint, not a publisher signature. Until the independent trust requirements are configured and verified, no locally built RVP or APK is suitable for patching or installation.
