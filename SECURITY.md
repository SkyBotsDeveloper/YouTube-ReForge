# Security and signing

## Current state

- There is no ReForge application, release signing identity, CI secret configuration, updater metadata key, or APK.
- No production secret or signing key was generated or committed.
- The updater has not been implemented; there is no cryptographic update verification to claim.
- The current official ReVanced Patches catalog could not be fetched because GitHub blocks that repository with HTTP 451 / DMCA.

## Required release controls

1. Validate an authorized, genuine, unmodified YouTube input APK: package name, publisher certificate, integrity hash, and source provenance.
2. Pin and record official source release tags, commit IDs, dependency versions, and artifact hashes. Review source changes before exposing signing credentials to CI.
3. Keep a persistent project signing key out of Git, build logs, application resources, and untrusted build jobs. Back it up offline and configure CI secrets only after the key and backup are verified.
4. Sign production APKs with that stable key. Verify package, version, manifest, ABIs, and certificate on the final artifact.
5. Sign update metadata with a separate offline-controlled key. The client must reject altered metadata, wrong package/certificate, incompatible builds, and downgrades before invoking Android's package installer.
6. Use least-privilege workflow permissions, immutable action revisions, bounded release retention, and private delivery. Never embed a GitHub PAT or private repo credential in an APK.

These are requirements, not completed controls. Until implemented and validated, no output should be installed or described as a secure release.
