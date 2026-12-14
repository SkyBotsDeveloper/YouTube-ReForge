# RC3 physical-device smoke test

RC3 is a signed local candidate. The observations below come from one Samsung Galaxy A55 and do not establish broader device compatibility or authorize distribution.

## Candidate and device

- APK: `output/youtube-reforge-rc3.apk`
- SHA-256: `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445`
- Package/version: `app.youtube.reforge`, versionCode `2000000029`
- Release certificate SHA-256: `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`
- Device: Samsung Galaxy A55, model SM-A556E, Android 17 / API 37, arm64-v8a
- Official ReVanced GmsCore: installed; Google sign-in succeeded.

## Owner-confirmed passes

- [x] Install and launch. ADB observed the expected package/version and no recorded crash or ANR.
- [x] Normal video and music playback, seeking, and Shorts.
- [x] Background audio after locking the phone.
- [x] SponsorBlock skipped an in-video promotion.
- [x] Video quality and playback speed selection; fullscreen playback.
- [x] Google account sign-in through official GmsCore and authenticated playback.
- [x] No advertisements appeared in the tested sessions on this one device. This observation is limited to those sessions and is not a universal guarantee.

Current reported working playback configuration: Google signed in; Spoof video streams OFF; Spoof app version OFF. An earlier buffering regression occurred after sign-in while Spoof video streams was enabled. Disabling that option and restarting restored playback; changing Spoof app version or switching Android VR to Android Reel did not resolve it. The cause of the buffering regression is not established.

## Return YouTube Dislike issue

With Return YouTube Dislike enabled, estimated likes and the API-unavailable toast enabled, the like/dislike buttons and native like count were visible, but the RYD dislike count was absent for an affected video. The owner’s separate query to the RYD API returned HTTP 200, a matching video ID, `deleted: false`, and a positive dislike count. This confirms data existed for that sample when queried; it does not prove the app’s own request succeeded.

The count had previously appeared when Spoof app version targeted 20.05.46. Under the current working configuration that spoof is off. This association is not a confirmed fix or root cause. The RC3 CLI catalog records the official RYD patch as successfully applied, but patch application alone does not prove runtime hook or layout matching.

The exact failure point remains unknown. The trusted source archive for RC3 confirms the video-ID hooks and the regular-player matcher `segmented_like_dislike_button.e`; RC3 contains the same matcher. A previous comparison with `.eml` came from a different archived integration revision and is not evidence of a mismatch. No current device fetch counters or live conversion context were obtained because ADB did not return a device. The laptop API query does not establish an app-side request.

### Existing privacy-safe RYD diagnostics in RC3

RC3 already includes the official RYD statistics category; no extra diagnostic patch is needed. Open **ReVanced Settings → Return YouTube Dislike → API statistics of this device**. If the category is hidden, enable **ReVanced Settings → Miscellaneous → Enable debugging**, close and reopen the app, and return to the RYD settings. The category shows fetch-call count, fetch failures, client rate-limit count, and last/average/minimum/maximum response time. These counters are in memory and reset after the app process stops.

For a focused sample, after app restart open the affected video, wait for the RYD result, then reopen the statistics category. Share only those numeric values. If component context is also needed, run `python -B scripts/diagnose-ryd-log.py <local-log-file>` on an exported debug log and share only its JSON summary; never share the raw log, which can contain video IDs and other log data. The tool emits counts and matcher-presence flags only. Debug logging must have been enabled; zero log events are inconclusive.

No playback or spoof setting needs to change for this diagnostic. The API's newer `v6.2.1` metadata has no RYD-specific fix, and its source/bundle trust chain was not verified for this candidate, so RC3 remains unchanged.

## Still unverified or unresolved

- ReVanced settings persistence.
- RYD count behavior with the current final settings; root cause and minimal code fix are not established.
- Long-duration stability and broader device/Android/ABI compatibility.
- Updater Device Flow, private asset retrieval, signed update processing, and Android installation.
- Duplicate ReForge/GmsCore launcher icons were reported; no profile or package changes were made, and their cause is unresolved.

Do not use the updater to install an update during this test. No APK transfer or distribution is authorized. Never collect account details, tokens, Android IDs, screenshots, or raw sign-in logs. A concise, sanitized result is sufficient.
