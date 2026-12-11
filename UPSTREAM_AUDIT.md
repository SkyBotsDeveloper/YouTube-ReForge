# Upstream source audit

Checked on 2026-12-11 through the connected GitHub API. These are observations for provenance and planning; no binary was downloaded or executed.

| Component | Observed source status | Observed version / identifier | Use in this project |
| --- | --- | --- | --- |
| ReVanced Patches | Official repository and release API return HTTP 451, GitHub block reason `dmca` | Version, commit, catalog, and asset digests unavailable | Blocked. Do not fetch from mirrors or forks. |
| ReVanced CLI | Official repository and latest release accessible | `v6.0.0`, published 2026-03-14; asset `revanced-cli-6.0.0-all.jar`; SHA-256 `c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958`; release metadata marks it immutable | Not acquired or run; CLI alone has no patch bundle. |
| ReVanced Patcher | Official repository accessible | Repository `ReVanced/revanced-patcher`; no release pin selected | Not acquired; cannot replace the blocked patch catalog. |
| ReVanced Manager | Official repository and latest release accessible | `v2.6.0`, published 2026-04-26; manager APK asset SHA-256 `cba4c461553ea74eb25a7b2e1842419c7f4f40adc619b10d518c114204b7e846` | Not acquired or run; is an upstream manager, not a ReForge build. |
| ReVanced GmsCore | Official repository and latest release accessible | `v0.3.13.2.250932`, published 2026-02-16; default signed APK asset SHA-256 `62119f040d629a9cd3225f280649a464936730c6466cafb5b9dd5ded14269a65` | Not acquired or run; not enough without the required compatible patch configuration. |
| Original YouTube APK | No artifact supplied or acquired | Package, version, source URL, publisher certificate, hash, and ABI not established | Blocked; no APK may be patched until each is verified. |

Official endpoints used:

- `https://api.github.com/repos/ReVanced/revanced-patches/releases/latest`
- `https://api.github.com/repos/ReVanced/revanced-cli/releases/latest`
- `https://api.github.com/repos/ReVanced/revanced-patcher`
- `https://api.github.com/repos/ReVanced/revanced-manager/releases/latest`
- `https://api.github.com/repos/ReVanced/GmsCore/releases/latest`

The local terminal could not resolve `api.github.com`, so release metadata was read with the connected GitHub integration. Do not treat GitHub's reported asset digest as an independent publisher signature; it is a content digest supplied in GitHub release metadata.
