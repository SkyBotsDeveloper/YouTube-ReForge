# Updater

## Status: not implemented

There is no Android app or updater code in this project. No update checks, background scheduling, download, compatibility selection, signature validation, retry/resume, progress, install prompt, or temporary-file cleanup has been implemented or tested.

The private repository cannot serve as anonymous APK hosting. A future updater needs an authorized delivery design that does not place a personal access token or private repository credential in the app. It must verify signed metadata, APK hash, package ID, signing certificate, version/anti-downgrade policy, supported Android version and ABI, then use Android's package installer and follow its confirmation policy.

The upstream patch source restriction also blocks generating new compatible app releases today. No schedule should publish a release until official source access, the input APK verification path, stable signer, metadata key, and private distribution authorization are in place.
