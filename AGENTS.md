# Permanent project requirements

## Operating rules

- Never access, capture, or inspect the user's screen. Never use mouse, keyboard, GUI, browser GUI, or desktop automation. Use terminal commands, APIs, scripts, and filesystem operations only.
- Never restart the computer, weaken security protections, root a phone, alter unrelated projects, or expose credentials or signing material.
- Work autonomously through safe, reversible development. Do not claim a build, installation, feature, or runtime check succeeded unless it actually did.
- Check free disk space and reuse existing tools before downloading anything. Do not install Android Studio, emulators, Docker, WSL, or an operating system for this project. Do not delete caches or files outside this repository.
- Keep original source provenance, versions, commit IDs, checksums, and licenses with each release.

## Upstream and feature coverage

- Base patching only on official ReVanced sources and documentation. Verify the current repository, release, patch catalog, compatibility constraints, license, source authenticity, and build instructions before each upstream update.
- Treat an official developer-designated alternate hosting location as an official source only after verifying that designation, its availability, provenance, license, and legal status. Do not use third-party mirrors, forks, or repackaged bundles to work around restrictions.
- A GitHub-specific takedown does not by itself establish that the upstream project has ended. Record the notice and any counter-notice as allegations and responses, not as a court ruling.
- Inspect the complete current official patch catalog. Record every named YouTube, shared, and universal patch, relevant unnamed helpers, compatibility, direct dependencies, known conflicts, and every exclusion reason in `FEATURE_MATRIX.md`. Never present an unenumerated catalog as complete.
- Include stable compatible features only. Do not silently drop a patch or enable experimental, deprecated, unsafe, or incompatible patches.
- Never use CLI signature/provenance bypass flags. If a locally built bundle lacks an accepted signature or attestation, leave it untrusted until a valid trust root is configured.
- Use a genuine unmodified YouTube APK from an authorized source and verify package, publisher signature, and integrity before patching.

## Android compatibility and identity

- Target Android 9 / API 28 and newer only where the upstream app, patches, native code, and Android APIs genuinely support it. Do not claim compatibility by lowering `minSdkVersion` alone.
- Support architectures only when verified in the source APK and produced artifact. Document device, OS, manufacturer, and Google-services limitations.
- Keep the familiar upstream experience, provide ReForge branding and clear unofficial attribution, and preserve upstream credits and licenses.
- Do not collect, intercept, log, or persist Google account credentials. Use only official ReVanced GmsCore sources where required.

## Updates, signing, and automation

- Updates must use authenticated metadata, HTTPS, package/version/certificate/device checks, anti-downgrade checks, and Android's package installer. Never bypass Android confirmation or installation policy.
- Do not distribute proprietary modified YouTube APKs publicly. A private GitHub repository is not anonymously readable; never embed a PAT or other private repository credential in an APK.
- Keep the stable release signing key outside Git and outside the app. Use restricted CI secrets and an offline backup. Never use debug signing for releases.
- Pin build inputs and third-party actions to verified immutable revisions when possible. Separate untrusted upstream inputs from signing operations.

## Validation and reporting

- Do only lightweight validation unless the project owner asks for more. Run required build, APK structure/signature/manifest/package/SDK/ABI checks and updater metadata/signature rejection checks before claiming a release.
- Do not claim runtime playback, account login, installation, or device compatibility without real-device evidence.
- Report completed, blocked, partially implemented, and untested items separately. Preserve blockers and exact required owner actions in `BUILD_REPORT.md`.
