# Upstream source, provenance, and alternatives

**Checked:** 2026-12-15. Build inputs are pinned in [UPSTREAM_PINS.json](UPSTREAM_PINS.json).

## Official ReVanced source

ReVanced's [official status repository](https://github.com/ReVanced/where-is-revanced-patches) designates [GitLab ReVanced Patches](https://gitlab.com/revanced/revanced-patches) as its temporary official source while its GitHub repository is unavailable. The upstream GitLab project links to that announcement. This is the developer-designated source, not a third-party mirror.

The selected source is Patches `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, licensed under GNU GPL version 3. It declares YouTube support through `20.40.45`. The pinned official ReVanced CLI `6.0.0` uses Patcher API 22, matching this source generation. The CLI accepted the PGP signature and Sigstore provenance for the ReForge-built patch bundle without a bypass. The ReForge signature identifies this project's build and is not represented as a signature from ReVanced.

The official [Patches API](https://api.revanced.app/v5/patches/version) reports stable `v6.2.1` and its metadata is dated 2026-06-02. On 2026-12-14, the official [GitLab tags page](https://gitlab.com/ReVanced/revanced-patches/-/tags) exposed `v6.1.0` and `v6.1.1-dev.4`, but no matching `v6.2.1` source tag. The API [release changelog](https://api.revanced.app/v5/patches) lists YouTube layout-filtering and Spoof video streams changes, plus Dim Shorts buttons; it lists no RYD-specific fix. The `v6.2.1` source commit, complete catalog, signed bundle trust chain, and YouTube compatibility were not independently verified, so it is not substituted.

An official GitLab [merge request !6987](https://gitlab.com/ReVanced/revanced-patches/-/merge_requests/6987) proposes porting patches to YouTube `21.36.47`, but targets `dev`, contains 93 commits, shows no pipeline, and its author says the work is heavily AI-assisted and may not work. It is not a stable, verified base. The official [Google Play listing](https://play.google.com/store/apps/details?id=com.google.android.youtube) reports an update on 2026-12-11 but does not expose a version number in the listing. Therefore no newer base APK is claimed compatible; the highest version verified by the selected stable source remains `20.40.45`. The complete trusted catalog and patch decisions for that pin are enumerated in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

## RC3 Return YouTube Dislike follow-up (2026-12-14)

The owner-side API request for an affected public video returned HTTP 200, a matching ID, `deleted: false`, and a positive dislike count. This rules out missing server data for that sample at that query time, but it does not prove the app's request succeeded.

The corresponding-source archive shipped with the trusted RC3 patch-bundle artifact was checked against its recorded SHA-256 (`b8c7d91c481d0e019ed33f3b23a0563a8e92dcd78ddb49ac2c95980bf1882ee9`). That exact [patch source](https://gitlab.com/revanced/revanced-patches/-/blob/015fe10a23ea5b919a3fda6e7da2c176517ae75d/patches/src/main/kotlin/app/revanced/patches/youtube/layout/returnyoutubedislike/ReturnYouTubeDislikePatch.kt) shows that the RYD patch depends on `videoIdPatch` and injects both the current-video `newVideoLoaded` hook and the earlier `preloadVideoId` hook. Its [bundled integration](https://gitlab.com/revanced/revanced-patches/-/blob/015fe10a23ea5b919a3fda6e7da2c176517ae75d/extensions/youtube/src/main/java/app/revanced/extension/youtube/patches/ReturnYouTubeDislikePatch.java) matches the regular action-button context `segmented_like_dislike_button.e`; RC3's DEX contains that same marker, along with the RYD hook and statistics method names. This corrects the earlier comparison against a different, archived GitHub integration revision that used `.eml`: the RC3 string evidence does not indicate a matcher mismatch.

The same trusted source includes a built-in RYD statistics category in ReVanced Settings. It is shown only when `revanced_debug` is enabled and reports fetch calls, failures, rate limits, and last/average/minimum/maximum response times; see the exact [`ReturnYouTubeDislikeDebugStatsPreferenceCategory`](https://gitlab.com/revanced/revanced-patches/-/blob/015fe10a23ea5b919a3fda6e7da2c176517ae75d/extensions/youtube/src/main/java/app/revanced/extension/youtube/returnyoutubedislike/ui/ReturnYouTubeDislikeDebugStatsPreferenceCategory.java). RC3's patch log confirms that `Enable debugging` and `Return YouTube Dislike` both applied. The counters are in-memory and reset when the app process stops. The integration also logs the Litho conversion context in debug mode. The local `diagnose-device-log.py` only extracts crash/ANR evidence; the new offline `diagnose-ryd-log.py` summarizes selected hook, fetch, rate-limit, and matcher events without printing IDs or raw lines.

This executor's ADB probe stalled without listing a device, so no current counters or runtime conversion context were read. The owner's laptop-side HTTP 200 proves data existed for one query, not that RC3 fetched it. Root cause remains unresolved. The next evidence should be collected in this order: current-video hook event and built-in fetch count; failure/rate-limit/latency values; then whether debug conversion contexts contain the pinned `.e` matcher. A successful fetch with matching video data and no displayed count would justify a focused render investigation. No runtime hook was changed and RC3 was not rebuilt.

## Legal-status notes

The GitHub DMCA notice records the complainant's allegations. ReVanced's status announcement records a counter-notification and the developers' response. Those statements are positions by the parties, not a court judgment. This project uses the repository designated by the upstream developers, preserves its license and notices, and does not treat a hosting-specific block as evidence that upstream development ended. This document is not legal advice.

## Alternatives reviewed

| Project | Relationship to upstream and licensing | Fit for the ReForge goal |
| --- | --- | --- |
| **Official ReVanced** | Developer-designated source; GPLv3 patch project and official CLI. | Preserves YouTube's app experience and is the selected patching route. |
| **Morphe** | Independent project with its own repositories, patch format, and license notices. | Closest client-preserving alternative, but would require replacing the current trusted patch/build chain. |
| **RVX by Anddea** | Third-party GPLv3 patch fork with a separate build format. | Retains a YouTube-derived UI but is not the official ReVanced patch chain. |
| **LibreTube** | Independent GPL-licensed client. | Separate interface and service implementation; not a drop-in YouTube/ReVanced build. |
| **NewPipe** | Independent GPL-licensed client. | Lightweight alternative client; not a drop-in YouTube/ReVanced build. |

These alternatives are not interchangeable: independent clients do not preserve the original YouTube application interface or provide identical Google account behavior. This project therefore keeps the official ReVanced source as its primary patch route and does not substitute another client without explicit review.

