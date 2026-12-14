# Security policy

YouTube ReForge is unofficial software. Treat every build as untrusted until its source, provenance, signature, package identity, and integrity have been independently verified.

## Project safeguards

- Keep private signing material, credentials, recovery data, and local APK inputs out of source control and public releases.
- Use authenticated build provenance and signature checks. Do not bypass verification failures.
- Keep signing operations separate from untrusted pull-request code and require user review before release signing or installation.
- Update metadata must be authenticated and bind the package, version, signing certificate, Android SDK floor, device ABI, size, and SHA-256. Reject downgrade or mismatched artifacts.
- Use HTTPS and Android's normal package-installer confirmation. The updater must not silently install APKs or collect Google account credentials.
- Do not distribute modified proprietary YouTube APKs through the public source repository, website, or anonymous hosting.

## Reporting a vulnerability

Do not post credentials, private keys, unpublished APKs, or unredacted account/device data in an issue. Use GitHub's private vulnerability reporting option for this repository when available; otherwise contact the project maintainer privately through GitHub.

## Scope and limitations

A successful build or cryptographic check does not establish that an APK works on a particular device. Physical-device installation, playback, account behavior, and OEM-specific behavior must be reported separately from automated test results.

