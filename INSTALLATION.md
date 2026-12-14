# Installation and GmsCore

Release Candidate 3 is a signed local candidate, not a public download. Its SHA-256 is `079ec69dea5d23d5c4ce15cef430e20449ea04a9d03c2c0579eab7a760e78445`. It identifies as `app.youtube.reforge`, label **YouTube ReForge**, version `20.40.45` / version code `2000000029`, and declares Android API 28 as its minimum. APK Signature Scheme v3 verification passed.

RC 3 was installed with ADB on one Samsung Galaxy A55 (Android 17 / API 37). That test does not establish support on other devices. The package identity is separate from stock YouTube; do not uninstall another app or bypass Android's normal package-signature checks to force an installation.

The official ReVanced **GmsCore support** patch is included, but GmsCore is not bundled. Official ReVanced GmsCore was installed from its signed upstream release and Google sign-in plus authenticated playback passed on the tested device. If account integration is needed, use only [official ReVanced GmsCore releases](https://github.com/ReVanced/GmsCore/releases/latest). Never provide Google credentials to ReForge or bypass Android's normal installation confirmation.

The private-delivery updater is embedded and configured in RC 3, but Device Flow, private asset retrieval, and update installation have not been tested. No APK download is available. Do not use the updater to install an update until a release is authorized and the in-app path is verified.
