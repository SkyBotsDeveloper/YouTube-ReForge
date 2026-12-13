# Real-device smoke checklist

RC 2 is a signed candidate, not a device-verified release. Run this short checklist on an Android 9+ test device before treating any candidate as ready. A second manufacturer/device family is useful when available.

Record only device manufacturer/model, Android version/API, ABI, Google Play Services availability, candidate version, and pass/fail symptoms. Do not record Google account details, tokens, Android IDs, screenshots of account pages, or unredacted logs.

## App smoke test

- [ ] Verify the candidate SHA-256 and signer against its release record.
- [ ] Install through Android's normal package installer and launch ReForge.
- [ ] Open ReVanced Settings, change one harmless preference, force-stop, relaunch, and verify it persists.
- [ ] Play a public video; seek, change quality/speed, rotate, and test the miniplayer.
- [ ] Test Shorts playback and opening a Short in the regular player.
- [ ] Leave playback running, lock the device, and check background playback.
- [ ] Check an available SponsorBlock segment and Return YouTube Dislike display.
- [ ] If account login is needed, use only official ReVanced GmsCore where required.

## Updater test (only after a configured candidate exists)

- [ ] Start Device Flow, approve with the owner account, and verify read-only access to a harmless non-APK release fixture.
- [ ] Confirm the updater displays authenticated version/hash/certificate metadata.
- [ ] Cancel a download and verify temporary bytes are removed.
- [ ] Confirm tampered metadata, incorrect package/certificate/ABI, and downgrade metadata are rejected.
- [ ] For an authorized test release, complete the download and confirm Android presents its normal installer approval.
- [ ] Revoke App authorization and verify the updater requests authorization again.

The GitHub App and private-delivery integration are being configured in source. RC 2 predates those changes, and the private release has no APK. No updater runtime result is claimed. Never upload a modified YouTube APK publicly.

