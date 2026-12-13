# Upstream source and license notices

## Official ReVanced Patches

The selected patch source is the ReVanced-developer-designated temporary GitLab repository:

- Source: <https://gitlab.com/revanced/revanced-patches>
- Pin: `015fe10a23ea5b919a3fda6e7da2c176517ae75d` (`main`, version 6.1.0)
- License: GNU General Public License, version 3, as stated in the upstream README; the upstream `LICENSE` file is part of the source checkout.

The patch sources are used without edits. CI applies `patches/revanced-patches-local-resolution.patch` only to build settings: it pins the Gradle distribution SHA-256, resolves the official Gradle plugin from its pinned source checkout, and replaces the upstream moving `master-SNAPSHOT` protobuf plugin dependency with an immutable commit coordinate. The patch content remains unchanged.

## ReVanced Patches Gradle plugin

- Source: <https://github.com/ReVanced/revanced-patches-gradle-plugin>
- Pin: `7bdf4324e1ad394cd33f8b77e1c166b5257bbbd5` (`v1.0.0-dev.10`)
- License: GNU General Public License, version 3; its upstream `LICENSE` file is part of the source checkout.

CI applies `patches/revanced-plugin-local-patcher.patch` to add a local Maven repository for the checksum-verified Patcher classes contained in the official ReVanced CLI all-in-one JAR. This is a documented build-only modification; the exact patch and corresponding GPL source are included in the generated source archive.

## ReVanced Protobuf Gradle plugin

- Source: <https://github.com/ReVanced/protobuf-gradle-plugin>
- Pin: commit `4d2ccc9d92a7571264ede97f02376c5040bb7894` on `master` (the commit selected for the immutable JitPack coordinate).
- License: BSD 3-Clause, per the upstream `LICENSE` file; the corresponding source and notice are included in the generated archive.

This pin replaces `master-SNAPSHOT`, a moving dependency whose presence coincided with different `.rvp` digests across two pre-pin builds. The pinned build completed successfully, but another build from the same pinned source produced a different `.rvp` digest. The workflow records each artifact checksum; byte-for-byte reproducibility is not claimed.

## ReVanced CLI and Patcher

- CLI: <https://github.com/ReVanced/revanced-cli>, `v6.0.0`, commit `30faac46c75efc620c4f5f10f38bc0bbf1c18319`.
- CLI asset: `revanced-cli-6.0.0-all.jar`; SHA-256 `c25549bc17d59d2eb94fa5f86e60e9b77a02772ca88f7050f8f1276f923a9958`.
- Patcher API: version `22.0.0`, commit `2b892baf87c49de1de1720ab7440c636fab19854`.

The CLI JAR is downloaded from its official immutable release and hash-checked before use. A Maven-local shim allows the patch build to consume its embedded Patcher API without requiring inaccessible GitHub Packages credentials. This does not change the source code of ReVanced Patches.

## Build dependency notes

Gradle 9.3.1 is pinned by SHA-256 `b266d5ff6b90eada6dc3b20cb090e3731302e553a27c5d3e4df1f0d76beaff06`. The patch build uses Android SDK platform 34 and Build Tools 36.0.0, installed only on the ephemeral build runner. An official CLI patch operation on an APK does not require a complete Android SDK.

## Attribution and legal status

This project is independent and unofficial. It is not affiliated with Google, YouTube, ReVanced, or the Morphe project. ReVanced's status announcement says its developers submitted a counter-notification to GitHub and identify the GitLab repository above as their temporary official repository. GitHub's DMCA notice records allegations; this audit does not present those allegations or ReVanced's response as a court ruling. No third-party mirror or unofficial prepatched YouTube APK is used.

If source or patch files are redistributed, include the corresponding GPL license text, attribution, this notice, the build patches, and the complete corresponding source/build instructions. No modified proprietary YouTube APK may be uploaded or publicly redistributed by this project.

## ReForge-owned updater extension

The ReForge updater patch (`patches/reforge-updater/`) and runtime extension (`updater/revanced-extension/`, `updater/core/`, and `updater/android/`) are a separately attributed GPL-3.0-only addition. The cloud build overlays the patch and extension after reconciling the pinned upstream catalog, and includes `YOUTUBE_REFORGE_UPDATER_OVERLAY.json` with per-file SHA-256 records, the ReForge source commit, upstream source pin, license, and build-time client-ID configuration state. The extension does not replace YouTube's interface. It uses the official GitHub App Device Flow and Android's user-approved PackageInstaller API. Release Candidate 2 includes this addition; Release Candidate 1 remains preserved unchanged. The updater is not configured or runtime-tested. No GitHub client secret, private token, or signing key is part of the extension.
