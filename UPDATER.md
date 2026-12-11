# Updater

## Status: not implemented

There is no YouTube ReForge APK and no updater code. The workflow currently builds a patch bundle only; it does not patch, sign, publish, or install an APK. A separate encrypted P-256 metadata signing identity has been generated locally, but it is not backed up or integrated.

## Required architecture

The eventual Android updater must run inside the ReForge package and use Android-supported scheduled work, HTTPS, authenticated release metadata, and the package installer. It must verify a detached metadata signature, download length and SHA-256, target package, the stable ReForge APK signing certificate, version and anti-downgrade, minimum Android SDK, architecture, channel, and release notes before preparing installation. It must support manual checks, stable updates, Wi-Fi-only downloads, retry/resume, progress, insufficient storage, and temporary-file cleanup without requesting account credentials or embedding a private GitHub token.

The APK distribution endpoint must permit the installed updater to retrieve updates through a user-authorized mechanism. A private GitHub repository's artifacts are not anonymous hosting; using it requires a client authorization flow and must not embed a PAT or other private credential. Modified proprietary YouTube APKs will not be published publicly by this project.

## Current blockers

- No source APK or release APK has been produced.
- A persistent Android RSA-3072 release key and separate encrypted ECDSA P-256 metadata key now exist locally; neither has an offline backup or CI configuration.
- No legally authorized release-hosting endpoint is configured.
- The selected ReVanced stable patches only support YouTube through 20.40.45; no compatible current YouTube APK is available in this workspace.
- PGP and build-attestation verification for the locally built RVP is not configured. The local v2 signer passed key export/import and signature checks, but GitHub Actions secrets await CLI reauthentication.

Do not describe update checks or delivery as operational until these pieces are implemented, signed, and validated. Android must remain responsible for the final user-confirmed install when policy requires it.

