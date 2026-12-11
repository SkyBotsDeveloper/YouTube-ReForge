# Feature matrix

**Audit status: blocked; no complete upstream patch catalog was available to inspect.** At the time of this audit, requests to both the official GitHub API endpoint and repository page for `ReVanced/revanced-patches` returned HTTP 451, reason `dmca`. The response linked to GitHub's [DMCA notice](https://github.com/github/dmca/blob/master/2026/03/2026-03-12-morpheapp.md).

Therefore the exact number of relevant YouTube and shared patches is **unknown**, and the number included is **zero**. Zero means no patch was applied in this project; it does not mean the upstream catalog contains no patches. This table tracks every capability explicitly requested in the project brief, but is not a substitute for a row-by-row upstream patch catalog.

| Requested capability | Upstream patch identity discovered | Status | Reason |
| --- | --- | --- | --- |
| Video and general advertisement removal | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Background playback and picture-in-picture | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| SponsorBlock and Return YouTube Dislike | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Shorts customization and visibility controls | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Player, navigation, swipe, and playback controls | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Video quality and default playback preferences | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Theme, layout, feed, fullscreen, seekbar, and description customization | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| External link handling and privacy options | Not discoverable | Blocked / unverified | Official patch catalog unavailable. |
| Google account support / GmsCore integration | Not discoverable | Blocked / unverified | The required patch identity and configuration could not be verified. Official GmsCore source remains available, but that alone does not implement the integration. |
| All other YouTube-specific and shared patches | Not discoverable | Blocked / unverified | No complete catalog, dependency graph, conflicts, or experimental/deprecated markers could be inspected. |

No compatibility or exclusion decision is implied by these blocked statuses. Rebuild this matrix only after the official upstream catalog is accessible and its current documentation and release compatibility are verified. Do not fill gaps from mirrors or forks.
