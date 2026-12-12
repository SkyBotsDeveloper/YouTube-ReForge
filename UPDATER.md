# Secure update architecture

## Implemented components

`updater/core` verifies a strict canonical ASCII release manifest with the existing v2 P-256/SHA-256 metadata identity. The checked-in public SubjectPublicKeyInfo DER fingerprint is `7F6990B9EA36DB367DA071571A983C174DD1D9893346CA424D9805D03DDFB43B`; the private key stays in `.secrets` and is never placed in the app or repository.

Before accepting a release, the core checks the stable channel, exact package ID, pinned ReForge APK certificate, strictly increasing version code, actual `minSdk`, Android 9+ policy, device ABI, timestamp, and an explicit HTTPS hostname allowlist. Network requests reject redirects, cookies, and non-HTTPS endpoints. APK bytes are bounded by the signed length and SHA-256, written to a temporary file, then moved into place without overwriting an existing destination.

`HttpsAuthorizationProvider` now supports short-lived bearer tokens for owner-authorized private HTTPS hosts. It returns only a raw token; the request layer restricts its syntax and length before adding the `Bearer` scheme. The provider is called only after the endpoint passes the allowlist checks. The app must obtain such a token through a user-approved OAuth flow, hold it only in memory, and never embed a GitHub PAT, storage secret, or static credential. Public endpoints use no authorization header.

`updater/android` contains an API 28+ adapter that rechecks downloaded APK hash, size, package, version, signer certificate, and device ABI; it checks Android's unknown-source install permission and delegates installation to `PackageInstaller`. Android retains control of the final user confirmation. `scripts/create-release-metadata.py` reads only an APK signed by the persistent ReForge release identity. `scripts/sign-update-metadata.ps1` signs those exact bytes with the existing DPAPI-protected v2 update key, refuses overwrites, and verifies the detached signature.

## Not yet integrated or operational

These components are **not integrated into the generated YouTube ReForge APK**. The project does not yet have an app source module or custom ReVanced patch that embeds updater UI and invokes the core. CI compiles the core and Android installer adapter; it does not produce an updater-enabled YouTube APK. There is no production update host, release metadata/signature pair, authenticated fetch flow, polling UI, or device runtime result. Therefore automatic update checks and installation are not currently available in the APK.

The metadata-generation probe against the signed APK used `updates.example.invalid`. It verified local format generation only; it was not a real release, signed metadata, or publication. The generated APK remains a private personal-use build. Modified YouTube APKs must not be publicly distributed.

## Host options and authorization needed

The app's host allowlist and OAuth provider must be fixed before building an updater-enabled APK. The owner has not authorized a production host or authentication app registration, so no host or secret has been configured.

- **Private Cloudflare R2 behind an authenticated Worker** is a plausible low-cost option: the bucket can remain private, and the Worker can serve a narrowly scoped release endpoint after validating short-lived OAuth bearer tokens. R2 pricing and free allowances are documented at [Cloudflare R2 pricing](https://developers.cloudflare.com/r2/pricing/); pricing is changing in January 2027, so recheck it before provisioning. A public bucket or anonymous APK URL is not appropriate.
- **Google Drive API** could use the owner's existing storage, but the app still needs a user-consented OAuth flow and a server/API path compatible with the updater's no-redirect and host-allowlist rules. Drive access scopes are documented at [Google Drive API scopes](https://developers.google.com/workspace/drive/api/guides/api-specific-auth). A mounted desktop drive is not a mobile HTTPS update service.
- **Private GitHub Actions artifacts or releases** are unsuitable as a direct app endpoint: they require repository authentication and artifacts expire. A PAT must not be embedded in the app. See the [GitHub Actions artifact API](https://docs.github.com/en/rest/actions/artifacts).

Before enabling the update path, the owner must select a host and approve its OAuth/authentication model. For a private repository or personal build, a user-authorized OAuth session or an owner-operated authenticated gateway is required; the Android client cannot receive a private GitHub credential. The implementation should use a single approved HTTPS authority for metadata, signature, and APK URLs (or explicitly reviewed host entries), keep bearer tokens ephemeral, and preserve Android's normal installer confirmation.

## Metadata and validation

The signed payload has a fixed LF-only field order: schema, channel, package name, version name/code, actual minimum SDK, sorted ABI list, APK certificate SHA-256, HTTPS APK URL, byte length, APK SHA-256, and UTC publication time. The detached signature is base64-encoded DER ECDSA. Field order, ASCII encoding, sizes, signer identity, version floor, host, and device compatibility are checked before download or installation.

The dependency-free Java core compiles on JDK 17 with `-Xlint:all -Werror`. Its self-check accepts a valid in-memory signature and rejects payload/signature tampering, package or certificate mismatch, replay/downgrade, unsupported ABI, unapproved host, URL user info, future timestamps, Android below API 28, malformed metadata, and unsafe bearer tokens. It also checks the existing v2 public-key fingerprint. The Android adapter has compiled against API 34 in CI. Production host transport, owner-backed OAuth, app integration, signed production metadata, package installation, playback, and login remain unverified on a device.
