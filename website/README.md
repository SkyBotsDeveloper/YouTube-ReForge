# YouTube ReForge public website

This repository contains only the public project website. It must never contain the original YouTube APK, the modified APK, signing keys, credentials, private reports, or recovery material. The Pages workflow validates the site and stages only `index.html`, `release.json`, and `assets/` for deployment.

## GitHub Pages deployment

Keep the site repository public. A repository administrator must enable the first Pages site once with `gh api --method POST repos/SkyBotsDeveloper/YouTube-ReForge-Website/pages -f build_type=workflow`; the Actions token cannot create that initial site. After that, `.github/workflows/pages.yml` validates the site, packages only the allowlisted public files, and deploys with GitHub Pages actions pinned to immutable commits.

The deployed site is public. It contains the candidate's checksum and signing-certificate fingerprint but no APK download. The linked Releases page belongs to the separate private `SkyBotsDeveloper/YouTube-ReForge` repository; only authenticated users with access to that repository can view its private release assets.

## Release and owner-authenticated downloads

RC 1 is a local, real-device-untested candidate. It has not been published as a private Release, and its metadata explicitly says `downloadAvailable: false`. The public website link only opens GitHub's private Releases page. GitHub performs sign-in and repository authorization in its own browser flow; the site never handles GitHub credentials or stores tokens.

After physical-device testing, owner approval, and confirmation of the permitted distribution scope, create a draft private release in the private project repository and upload the single final APK there. Example command, to use only after those gates are met:

```powershell
gh release create v<approved-version> D:\YouTube-ReForge\output\youtube-reforge.apk `
  --repo SkyBotsDeveloper/YouTube-ReForge --draft `
  --title "YouTube ReForge <approved-version>" `
  --notes-file D:\YouTube-ReForge\release-notes.md
```

Attach the verified provenance/checksum sidecars as appropriate. Do not copy the APK to this public repository, Pages output, public Releases, or an anonymous storage URL. Publish the draft only after the owner confirms the exact release record. Because this static website is public, GitHub Pages cannot make an individual page or APK link private; the actual asset must stay in the private project Release.

## Candidate reference

- YouTube base: `20.40.45`; ReVanced Patches: `6.1.0`.
- Applied patches: `64`; intentionally excluded patches: `23`.
- Package: `app.youtube.reforge`; declared minimum: Android 9 / API 28; runtime support is not yet verified on devices.
- ABIs: `arm64-v8a`, `armeabi-v7a`, `x86`, and `x86_64`.
- APK SHA-256: `c960a84428392e2e0c4935f1fd9b3f3b0cb5b6c5efde6a11630f5290a20d4cd6`.
- Signing-certificate SHA-256: `812667ABD96451D0D4C635706F290F08163242E298C34AF8BD30F1E7B0152780`.
- Google account compatibility uses the official ReVanced GmsCore where required; login is untested.
- Automatic updates are not integrated into the APK.

See `release.json` for machine-readable metadata. It describes RC 1 as a private local candidate and does not authorize distribution.
