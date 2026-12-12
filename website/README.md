# YouTube ReForge website template

This is an original, dependency-free static site prepared for a separate public, website-only GitHub Pages repository. It does not contain the original YouTube APK, the modified APK, signing keys, or credentials. The site explicitly reports that no public APK download is available and does not create a fake download link.

## Publish through GitHub Pages

1. Create a new public repository dedicated to this site. Keep `SkyBotsDeveloper/YouTube-ReForge` private.
2. Copy the **contents** of this `website/` directory, including its `.github/workflows/pages.yml`, into the new repository root.
3. Set the default branch to `main`. In the new repository's Pages settings choose **GitHub Actions** as the source.
4. Push the site files. The pinned Pages workflow validates the release metadata, local links, image, content security policy, and absence of APK files before deployment.
5. Confirm the deployed URL and link behavior. GitHub Pages is public hosting; never add the APK to this repository, its artifacts, or Pages output.

GitHub Free supports Pages from public repositories. Private-repository Pages requires an eligible paid plan. The owner's account plan was not available to this session, so a separate public website-only repository is the prepared path. GitHub documents Pages eligibility and public site behavior in its [Pages overview](https://docs.github.com/en/pages/getting-started-with-github-pages/what-is-github-pages).

## Release/download policy

`release.json` is verified metadata for the local candidate only. Its `downloadUrl` stays `null`, `publicDistributionAuthorized` is `false`, and `realDeviceTested` is `false`. Update these fields only after a genuinely authorized release. The app binary must remain in an authenticated private delivery channel until public redistribution rights and device validation are established.

## Design and privacy

The HTML/CSS uses the original generated ReForge icon, no external font or JavaScript, no analytics, and no remote images. There are no user-input forms or trackers. No screenshots are included because no real device capture has been authorized or supplied.
