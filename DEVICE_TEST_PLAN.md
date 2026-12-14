# RC3 real-device smoke test

RC3 is a signed local candidate. It has not been installed or tested on a physical device. Run this short check on one Android 9 / API 28+ device with an ABI listed in [BUILD_REPORT.md](BUILD_REPORT.md). This is a smoke test, not a compatibility claim.

## Before installation

1. On the computer, confirm `output/youtube-reforge-rc3.apk` has SHA-256 `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445` and the existing release certificate fingerprint `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
2. Transfer that local APK directly to the test phone using a trusted cable or local transfer. Do not upload it to a public site or messaging service.
3. Open it with Android's package installer and approve installation. Android must show package `app.youtube.reforge` and app name **YouTube ReForge**. If Android reports a signature conflict, stop; do not uninstall or replace another app to force the install.

## Essential checks

- [ ] Install and launch; confirm ReVanced Settings opens and a harmless preference remains after force-stop and relaunch.
- [ ] Play a public video, seek, change quality and speed, rotate once, and confirm playback continues normally.
- [ ] Open Shorts, play one, then use the available action to open it in the regular player.
- [ ] Start a public video, lock the screen for about one minute, unlock, and confirm expected background playback controls and audio.
- [ ] Confirm SponsorBlock controls appear and a known segment is handled when available; confirm a Return YouTube Dislike rating appears where data is available.
- [ ] If account access is needed, use only the official ReVanced GmsCore flow. Never provide Google credentials to ReForge or record account details.

The updater is embedded but not operationally verified. Do not use it to install an update during this smoke test: the private delivery repository has no authorized APK release, and no live Device Flow or update installation has been verified.

Record only phone manufacturer/model, Android version/API, ABI, Google Play Services present/absent, candidate version, and pass/fail symptoms. Do not capture screenshots of account pages or collect account identifiers, tokens, Android IDs, or unredacted logs. A concise result is enough: `model | API | ABI | checks passed/failed | sanitized symptom`.

