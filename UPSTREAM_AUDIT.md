# Upstream source, provenance, and alternatives

**Checked:** 2026-12-13. Build inputs are pinned in [UPSTREAM_PINS.json](UPSTREAM_PINS.json).

## Official ReVanced source

ReVanced's [official status repository](https://github.com/ReVanced/where-is-revanced-patches) designates [GitLab ReVanced Patches](https://gitlab.com/revanced/revanced-patches) as its temporary official source while its GitHub repository is unavailable. The upstream GitLab project links to that announcement. This is the developer-designated source, not a third-party mirror.

The selected source is Patches `6.1.0`, commit `015fe10a23ea5b919a3fda6e7da2c176517ae75d`, licensed under GNU GPL version 3. It declares YouTube support through `20.40.45`. The pinned official ReVanced CLI `6.0.0` uses Patcher API 22, matching this source generation. The CLI accepted the PGP signature and Sigstore provenance for the ReForge-built patch bundle without a bypass. The ReForge signature identifies this project's build and is not represented as a signature from ReVanced.

The official API reports a newer stable Patches version, but its corresponding source commit, complete catalog, trust chain, and YouTube compatibility were not verified for this build. It is not silently substituted. The complete catalog and patch decisions for the selected pin are enumerated in [FEATURE_MATRIX.md](FEATURE_MATRIX.md).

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

