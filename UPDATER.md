# Update system

## Implemented source

The dependency-free update core is in `updater/core`. It parses a strict canonical ASCII release manifest and verifies its detached P-256/SHA-256 signature against the checked-in public half of the existing v2 update identity. The loaded SubjectPublicKeyInfo DER SHA-256 is `7F6990B9EA36DB367DA071571A983C174DD1D9893346CA424D9805D03DDFB43B`; this semantic key fingerprint is stable across PEM line-ending normalization. The private key remains only in `.secrets`.

Before accepting an update, the core checks the stable channel, exact package, pinned ReForge APK certificate, increasing `versionCode` (the release workflow uses 2,000,000,000 plus its monotonic run number and rejects values at/below the source code), Android 9+ client policy plus the actual APK `minSdk`, device ABI, future timestamps, and an explicit HTTPS hostname allowlist. It fetches metadata and APKs without credentials, cookies, or redirects; the APK downloader checks signed length and SHA-256, writes a temporary file, then atomically publishes it. `scripts/create-release-metadata.py` derives metadata from a release-signed APK; `scripts/sign-update-metadata.ps1` signs those exact bytes using the existing DPAPI-protected v2 key, refuses overwrite, and verifies the detached signature before publishing it.

An Android API 28+ installer adapter rechecks package, version, APK digest, signer certificate and ABI, checks Android's unknown-source install permission, then uses `PackageInstaller` and forwards Android's pending-user-action intent. On Android 12 and newer it explicitly requires user action. The final installation remains under Android's normal user approval flow.

## Not integrated or operational

There is still no Android app module or built APK into which this source can be integrated. GitHub Actions compiles the Android adapter against API 34, but does not build an APK. There is no signed release, metadata instance, approved update hostname, hosting authorization, scheduled/manual UI, progress UI, retry policy, or Wi-Fi preference. This is a compiled adapter and tested security core, not a working in-app updater. No GitHub credential is embedded.

Private GitHub Actions artifacts and releases require authentication and are not a no-credential updater endpoint. The owner must choose an authorized HTTPS host and compile that exact hostname into the client policy before signing release metadata for it. Modified YouTube APKs must not be publicly distributed.

## Metadata format

The signed payload has a fixed LF-only field order: schema, channel, packageName, versionName, versionCode, actual minSdk, sorted ABI list, APK certificate SHA-256, HTTPS APK URL, byte length, APK SHA-256, and UTC publication time. The detached signature is base64-encoded DER ECDSA. Fields, ordering, ASCII encoding, sizes, and URL authority are checked before installation.

## Validation status

Pure-Java verifier/downloader sources compile on JDK 17. Lightweight self-checks accept a valid in-memory ECDSA signature and reject payload tampering, package mismatch, replay/downgrade, unsupported ABI, disallowed host, Android 8 policy, and noncanonical fields. The test also verifies that the checked-in public trust anchor matches the existing v2 key by its DER fingerprint. The Android adapter compiled against Android API 34 in CI; transport against the owner's real host, key-backed release signing, app integration, and Android runtime remain untested.
