# Updater

## Status: not implemented

There is no YouTube ReForge APK and no updater code. The workflow currently builds a patch bundle only; it does not patch, sign, publish, or install an APK.

## Required architecture

The eventual Android updater must run inside the ReForge package and use Android-supported scheduled work, HTTPS, authenticated release metadata, and the package installer. It must verify a detached metadata signature, download length and SHA-256, target package, the stable ReForge APK signing certificate, version and anti-downgrade, minimum Android SDK, architecture, channel, and release notes before preparing installation. It must support manual checks, stable updates, Wi-Fi-only downloads, retry/resume, progress, insufficient storage, and temporary-file cleanup without requesting account credentials or embedding a private GitHub token.

The APK distribution endpoint must permit the installed updater to retrieve updates anonymously or through a user-authorized public endpoint. A private GitHub repository's artifacts are not anonymous hosting. Modified proprietary YouTube APKs will not be published publicly by this project.

## Current blockers

- No source APK or release APK has been produced.
- No persistent Android release signer or offline backup exists.
- No separate update-metadata signing key or public key exists.
- No legally authorized release-hosting endpoint is configured.
- The selected ReVanced stable patches only support YouTube through 20.40.45; no compatible current YouTube APK is available in this workspace.
- PGP and build-attestation verification for the locally built RVP is not configured.

Do not describe update checks or delivery as operational until these pieces are implemented, signed, and validated. Android must remain responsible for the final user-confirmed install when policy requires it.
