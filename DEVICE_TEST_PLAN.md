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

### RYD diagnostics and privacy

No manual settings inspection or counter collection is being requested. `scripts/collect-ryd-diagnostics.py` can automatically read only the dedicated `ReForgeRydDiag` tag from exactly one authorized ADB device and emit sanitized aggregate JSON. It does not save or print raw logs or the device serial. RC3 does not contain that candidate-only tag, so this collector cannot extract RC3's in-app preference counters; it returns no instrumented samples for RC3.

The isolated candidate overlay is opt-in and pinned to the trusted ReVanced Patches `6.1.0` commit. Its log fields are limited to fetch/failure/rate-limit counts, elapsed time, HTTP status, hook presence, and boolean layout matches. Layout samples are deduplicated and capped at the 64 possible combinations per process. It emits no IDs, URLs, labels, response bodies, account data, or exception text. The current revision passed fixture tests and the unprivileged PR #9 cloud Gradle compile [49404360329](https://github.com/SkyBotsDeveloper/YouTube-ReForge/actions/runs/49404360329). That run skipped signing and upload; no signed bundle or APK was retained. The overlay has not been run on a device. No RC3 playback or spoof setting needs to change.

This execution host currently lists no ADB device and exposes no present Android/Samsung/ADB USB node. ADB starts but the managed runner does not retain its server process across commands. If a diagnostic candidate later needs physical validation, the only physical prerequisite is making the authorized phone available over this host's ADB USB transport; no settings changes, log export, account data, screenshots, or manual counter reading are required. No such request is being made now.

The official Patches API currently reports `v6.2.1`; its release notes include a layout-filter fix and a Spoof video streams Reel-client change, but no RYD-specific change. The official GitLab tags page does not expose a matching stable `v6.2.1` source tag. The bundle and signature could not be fetched from this host because its DNS cannot resolve the official API domain, so the release is not trusted or adopted for RC3.

## Still unverified or unresolved

- ReVanced settings persistence.
- RYD count behavior with the current final settings; root cause and minimal code fix are not established.
- Long-duration stability and broader device/Android/ABI compatibility.
- Updater Device Flow, private asset retrieval, signed update processing, and Android installation.
- RC3's manifest declares 25 launcher aliases, exactly one enabled. That rules out multiple enabled ReForge aliases in the APK manifest. GmsCore is a separate app with its own icon; whether the Samsung launcher displays a stale/duplicate entry remains unverified because this executor has no connected device.

Do not use the updater to install an update during this test. No APK transfer or distribution is authorized. Never collect account details, tokens, Android IDs, screenshots, or raw sign-in logs. A concise, sanitized result is sufficient.
