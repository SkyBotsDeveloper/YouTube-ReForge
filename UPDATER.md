# Updater design and status

## Design

The in-app updater is a user-initiated flow. It uses the GitHub App Device Flow and targets only the dedicated private release repository. The APK contains the public App client ID and numeric repository ID; it contains no client secret, App private key, personal access token, or user token.

The client omits the optional offline-access request and does not retain a refresh token. GitHub documents that user tokens expire after eight hours by default; access is the intersection of the user's permissions and the App's permissions, and the request includes the repository ID as an additional restriction. The App installation is reported as selected-repository-only with read-only Contents and Metadata permissions. Device Flow and token-expiry requirements must be confirmed in the App configuration before release.

Before offering an update, the verifier authenticates canonical signed release metadata and checks the stable channel, package name, strictly increasing version code, signing-certificate identity, Android minimum SDK, device ABI, timestamp, content length, and APK SHA-256. HTTPS requests are bounded to fixed GitHub API routes. Redirect handling permits only the expected release-asset CDN and strips authorization before following that redirect. Android PackageInstaller handles the final install with user confirmation.

The updater does not collect Google credentials, install silently, or provide background auto-installation. A user explicitly checks for an update and approves installation.

## Implementation status

- The Device Flow client, private-release locator, canonical metadata verifier, artifact checks, Android installer adapter, and updater UI are present in source.
- Main validation run 49235674754 previously passed updater-core security checks and compiled the Android installer adapter against Android API 34.
- RC 3 contains the private-delivery endpoint, public App client ID, and private repository target. RC 2 still has the earlier endpoint and is not configured for the private delivery repository.
- The owner reports that the GitHub App was installed with repository selection limited to the private delivery repository and read-only Contents and Metadata permissions. A live token exchange followed by read of a harmless private fixture has not been verified.
- The private repository has no authorized APK asset or production update metadata. No APK transfer is authorized.

Therefore, the updater is integrated and configured in RC 3, but it is not operationally verified. No successful live Device Flow, private fixture retrieval, update download, or Android installer handoff is claimed.

## Remaining before operational verification

1. Confirm Device Flow is enabled, expiring tokens are enabled, webhooks are disabled, and the installation still selects only the private delivery repository with read-only permissions.
2. Complete a live Device Flow exchange and read a harmless non-APK fixture from that repository; record only pass/fail and never report tokens or codes.
3. Validate signed metadata and a harmless fixture through the same private-repository route. Do not publish APK bytes.
4. Test the rebuilt updater-enabled app on a physical device through Android's normal install confirmation.
5. Obtain separate owner authorization before transferring any proprietary APK to private release hosting.

GitHub documentation: [GitHub App Device Flow](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-user-access-token-for-a-github-app), [GitHub App permissions](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/choosing-permissions-for-a-github-app), and [release asset API](https://docs.github.com/en/rest/releases/assets).

