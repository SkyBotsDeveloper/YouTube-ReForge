# RC3 real-device smoke test

RC3 is a signed local candidate. It installed and passed a partial smoke test on one Android 17 / arm64 phone. The remaining checks below do not establish broader compatibility or authorize distribution.

## Before installation

1. On the computer, confirm `output/youtube-reforge-rc3.apk` has SHA-256 `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445` and the existing release certificate fingerprint `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
2. Transfer that local APK directly to the test phone using a trusted cable or local transfer. Do not upload it to a public site or messaging service.
3. Open it with Android's package installer and approve installation. Android must show package `app.youtube.reforge` and app name **YouTube ReForge**. If Android reports a signature conflict, stop; do not uninstall or replace another app to force the install.

## Essential checks

- [x] Install and launch. ADB found the expected package and version, and no crash or ANR was recorded.
- [x] Play normal video and music, seek, and play Shorts (owner observed).
- [x] Lock the screen during playback and confirm background audio (owner observed).
- [x] No advertisements appeared in the tested playback sessions on this one phone (owner observed; not a universal guarantee).
- [ ] Check ReVanced Settings and harmless preference persistence, video quality/speed/rotation, and opening a Short in the regular player.
- [ ] Check SponsorBlock on a video with a known segment and Return YouTube Dislike where rating data is available.
- [ ] If account access is needed, use only installed official ReVanced GmsCore; Google login has not been tested. Never record account details.

The updater is embedded but not operationally verified. Do not use it to install an update during this smoke test: the private delivery repository has no authorized APK release, and no live Device Flow or update installation has been verified.

Record only phone manufacturer/model, Android version/API, ABI, Google Play Services present/absent, candidate version, and pass/fail symptoms. Do not capture screenshots of account pages or collect account identifiers, tokens, Android IDs, or unredacted logs. A concise result is enough: `model | API | ABI | checks passed/failed | sanitized symptom`.
