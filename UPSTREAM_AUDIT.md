# Upstream source, provenance, and alternatives

**Checked:** 2026-12-13. Build inputs are pinned in [UPSTREAM_PINS.json](UPSTREAM_PINS.json).

## Official ReVanced source

ReVanced's [official status repository](https://github.com/ReVanced/where-is-revanced-patches) designates [GitLab ReVanced Patches](https://gitlab.com/revanced/revanced-patches) as its temporary official source while its GitHub repository is unavailable. The upstream GitLab project links to that announcement. This is the developer-designated source, not a third-party mirror.

The selected source is Patches `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, licensed under GNU GPL version 3. It declares YouTube support through `20.40.45`. The pinned official ReVanced CLI `6.0.0` uses Patcher API 22, matching this source generation. The CLI accepted the PGP signature and Sigstore provenance for the ReForge-built patch bundle without a bypass. The ReForge signature identifies this project's build and is not represented as a signature from ReVanced.

The official API reports a newer stable Patches version, but its corresponding source commit, complete catalog, trust chain, and YouTube compatibility were not verified for this build. It is not silently substituted. The complete catalog and patch decisions for the selected pin are enumerated in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

## RC3 Return YouTube Dislike follow-up (2026-12-14)

The owner-side API request for an affected public video returned HTTP 200, a matching ID, `deleted: false`, and a positive dislike count. This rules out missing server data for that sample at that query time, but it does not prove the app's request succeeded.

The official ReVanced integrations source has a prior fix explicitly titled “Fix dislikes not appearing due to new component name” (commit `509e1516f817bd736c3b2cc75bb5b48ab7de404a`). Its current archived source performs the regular-video replacement only when the Litho conversion context contains `segmented_like_dislike_button.eml` and the current video data is available. These facts make a component-hook mismatch a plausible explanation, not a confirmed one.

A read-only string scan of RC3's DEX found `segmented_like_dislike_button.e` but not the full `.eml` literal used by that integrations source. Because the exact integration revision and live Litho conversion-context string were not captured, this is suggestive static evidence only; it does not prove a faulty runtime hook. The RYD integration also exposes fetch-count, failure-count, rate-limit-count, and response-time diagnostics. Those counters after loading the affected video are the smallest next observation that can distinguish “no app fetch” from network/API failure; if a successful fetch is recorded while the count is still absent, investigate the component match/rendering path.

The official Patches API reports stable version `v6.2.1`. Its published release metadata lists YouTube hide-layout and spoof-video-stream changes but no RYD-specific fix. The bundle and its signature/trust chain were not independently verified for this candidate in this review. RC3 therefore remains on its pinned, verified `6.1.0` bundle; no rebuild or source change is justified solely by the current evidence.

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

