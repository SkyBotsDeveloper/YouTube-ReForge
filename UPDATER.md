# Updater design and status

## Design

The in-app updater is an optional user-initiated flow. It uses a GitHub App Device Flow authorization and targets a dedicated private release repository. The app requests read-only access to release contents; the Android build contains a public App client identifier, not a client secret, private key, personal access token, or user token.

The user authorizes in GitHub. The updater keeps the short-lived user token in memory for the current operation and does not persist the token or any refresh token. GitHub user tokens normally expire after eight hours, so a later update check may require a new user authorization. GitHub App access is the intersection of the user's access and the App's permissions; the request also supplies a repository ID to further narrow access. The repository selection and App permission remain the primary access limits.

Before offering an update, the verifier authenticates canonical signed release metadata and checks the stable channel, package name, strictly increasing version code, signing-certificate identity, Android minimum SDK, device ABI, timestamp, content length, and APK SHA-256. Downloads use HTTPS and bounded storage. Android's `PackageInstaller` handles the final install with the usual user confirmation.

The updater does not collect Google credentials, install silently, or provide background auto-installation. A user explicitly checks for an update and approves installation.

## Implementation status

- The metadata verifier, GitHub Device Flow client, private-release locator, Android adapter, and updater UI exist in source.
- CI previously passed dependency-free updater security checks and compiled the Android adapter against Android API 34.
- The owner reports that the GitHub App has been created and installed. The Device Flow endpoint accepted a request for this App, but an owner-approved token and private-repository read have not yet been tested.
- Current source changes route the updater to the dedicated private release repository and support the App's `Iv23…` client-ID format. These changes are under draft PR review; they are not included in RC 2.
- RC 2 still has its earlier release endpoint and unconfigured updater identity. It cannot retrieve private release assets.
- The private release has no published APK or signed production update metadata. No APK transfer is authorized.

Therefore, the updater is not operational in any released candidate. No live authentication, release retrieval, device download, or Android install test is claimed.

## Requirements before an updater-enabled candidate

1. Complete review and CI for the source integration.
2. Set the public GitHub App client identifier and private-repository identity in the authorized build configuration.
3. Verify the App uses Device Flow, expiring user tokens, no active webhook, no installation-time OAuth, and only read access to the selected private release repository.
4. Build and cryptographically verify a new candidate with the existing app signing identity.
5. Test authorization and repository read access using a harmless non-APK fixture.
6. Test the real-device update path with authenticated metadata and Android's normal installer confirmation.
7. Obtain separate owner authorization before transferring any proprietary APK to private release hosting.

GitHub documentation: [GitHub App Device Flow](https://docs.github.com/en/apps/creating-github-apps/authenticating-with-a-github-app/generating-a-user-access-token-for-a-github-app), [GitHub App permissions](https://docs.github.com/en/apps/creating-github-apps/registering-a-github-app/choosing-permissions-for-a-github-app), and [release asset API](https://docs.github.com/en/rest/releases/assets).

