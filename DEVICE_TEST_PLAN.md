# Real-device verification checklist

The current APK is a signed build candidate, not a device-verified release. No Android device was attached during the last check and ADB is not installed in the local environment. Use this short smoke pass on an Android 9+ device before treating the APK as a release. Repeat on one additional manufacturer/device family if available.

## Record before testing

Record only the device manufacturer/model, Android version/API, ABI, whether Google Play services are present, ReForge version, and whether the official ReVanced GmsCore is installed. Do not include Google email addresses, tokens, Android IDs, account screenshots, or unredacted log files in reports.

## Smoke pass

- [ ] Verify the RC 2 APK hash and signer certificate against the release values in `BUILD_REPORT.md`.
- [ ] Install the APK on a clean device profile. The ReForge package ID is separate from `com.google.android.youtube`; the original YouTube app can remain installed.
- [ ] Launch ReForge, open ReVanced Settings, then force-stop and relaunch once. Note first-run crashes, permission prompts, and whether settings persist.
- [ ] Play a public video, seek forward and backward, change quality and playback speed, rotate the device, and try the miniplayer.
- [ ] Test Shorts playback, Shorts autoplay, and opening a Short in the regular player.
- [ ] Start playback, leave the app, lock the screen, and verify background playback and audio-interruption behavior.
- [ ] Check an available SponsorBlock segment and the Return YouTube Dislike display. These depend on their upstream services and network availability.
- [ ] If account login is needed, test it only through the official ReVanced GmsCore distribution. Do not provide account credentials to ReForge support or attach sign-in logs.
- [ ] Check the Downloads entry point, picture-in-picture, and playback controls where Android policy, device support, region, and the account permit. This build does not promise access to paid or region-restricted YouTube downloads.
- [ ] Exercise notification/media controls and a second orientation change. Record manufacturer-specific behavior separately.
- [ ] If a crash occurs, save logcat locally and run `python scripts/diagnose-device-log.py <logcat-file>`. Review the redacted output yourself before sharing it.

## Evidence and stop conditions

For each item record pass, fail, or not applicable, plus a short symptom and timestamp. Do not treat unavailable SponsorBlock/Dislike services, paid YouTube features, or unsupported OS behavior as ReForge regressions without checking their upstream service/device requirements. Stop account testing if the sign-in flow is unexpected or asks ReForge to collect credentials.

This checklist does not replace the automated signature, manifest, ABI, provenance, or updater security checks. No runtime or manufacturer compatibility is claimed until a real result is recorded for that device.

## Updater flow (after owner setup and a rebuilt candidate)

- [ ] Confirm the GitHub App authorization shows its one-time code and identifies the private ReForge repository; deny/cancel and confirm no asset is fetched.
- [ ] Complete GitHub's device flow, check that the latest stable private release metadata displays its version, SHA-256, and certificate, and cancel to confirm the temporary APK is removed.
- [ ] On an owner-authorized test account, repeat and approve the update; verify Android's unknown-source settings requirement when applicable and its normal package-install confirmation. Do not bypass either prompt.
- [ ] Confirm a valid update can be offered, while tampered metadata, mismatched package/certificate/ABI, invalid or tampered metadata, and downgrade releases are rejected by automated checks before device use.
- [ ] Revoke GitHub App authorization after the check and confirm a new update check requires fresh user authorization.

RC 2 contains updater code, but its endpoint targets the public source repository and the GitHub App client ID is not configured. Complete the owner setup and rebuild before testing the flow. No updater runtime has been verified on a device. Do not upload a proprietary YouTube APK to a public website or public release.

## Local release-test record

After completing the smoke pass on a candidate, the private publisher requires a JSON record tied to the exact APK SHA-256. Save the filled record as `output/device-test-record.json`; `output/` is gitignored. Do not add a serial number, Android ID, Google email, tokens, screenshots, or raw sign-in logs. The nine base checks below must be `true`; updater checks may be added after the private client is configured and actually tested.

```json
{
  "schema": "youtube-reforge-device-test/v1",
  "packageName": "app.youtube.reforge",
  "apkSha256": "<64 lowercase hex characters for the exact tested APK>",
  "device": {
    "manufacturer": "<manufacturer>",
    "model": "<model>",
    "androidApi": 28
  },
  "completedAt": "2026-12-13T00:00:00Z",
  "tests": {
    "installAndFirstLaunch": true,
    "publicPlayback": true,
    "seeking": true,
    "shorts": true,
    "backgroundPlayback": true,
    "sponsorBlock": true,
    "returnYouTubeDislike": true,
    "revancedSettings": true,
    "gmsCoreLogin": true,
    "updaterDeviceFlow": false,
    "privateReleaseCheck": false,
    "downloadVerification": false,
    "androidInstallConfirmation": false
  }
}
```

This is owner-entered test evidence, not an automated runtime result. RC 2 cannot exercise the private updater because its embedded endpoint still targets the public source repository. To validate the update path, first build and install a configured private candidate, then publish a strictly higher-version private candidate and use the app's user-approved Device Flow, signed metadata check, verified download, and Android installer confirmation. No private release can be tested until its repository and GitHub App exist.
