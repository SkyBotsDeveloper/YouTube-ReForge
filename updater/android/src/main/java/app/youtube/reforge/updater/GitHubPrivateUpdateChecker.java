package app.youtube.reforge.updater;

import android.content.Context;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.os.Build;

import java.io.ByteArrayInputStream;
import java.io.File;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.security.PublicKey;
import java.time.Clock;
import java.time.Instant;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.UUID;

/** Authenticates and downloads one private release only after GitHub user authorization. */
public final class GitHubPrivateUpdateChecker {
    private static final String PACKAGE_NAME = "app.youtube.reforge";
    private static final String RELEASE_CERTIFICATE_SHA256 =
            "812667abd96451d0d4c635706f290f08163242e298c34af8bd30f1e7b0152780";
    private static final String TRUST_ANCHOR_PEM =
            "-----BEGIN PUBLIC KEY-----\n" +
            "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEmVUUPaWqy6dq1XiXpSBWBkhTep6h\n" +
            "PNYWfh1gFeXQifla5KaK5DNGHO4d1Skdd1kcAWmJrc+ZXBlQrs9Fcs55Dg==\n" +
            "-----END PUBLIC KEY-----\n";

    private GitHubPrivateUpdateChecker() { }

    public static Result check(Context context, GitHubDeviceFlowClient.Authorization authorization) throws Exception {
        if (context == null || authorization == null) throw new IllegalArgumentException("App context and GitHub authorization are required.");
        if (Build.VERSION.SDK_INT < 28) throw new SecurityException("YouTube ReForge updates require Android 9 or newer.");
        PackageInfo installed = context.getPackageManager().getPackageInfo(PACKAGE_NAME, 0);
        long installedVersionCode = installed.getLongVersionCode();
        HttpsAuthorizationProvider provider = authorization.provider(Clock.systemUTC());
        GitHubPrivateReleaseLocator.AssetSet assets = GitHubPrivateReleaseLocator.discover(provider);
        PublicKey trustKey;
        try (ByteArrayInputStream input = new ByteArrayInputStream(TRUST_ANCHOR_PEM.getBytes(StandardCharsets.US_ASCII))) {
            trustKey = UpdateTrustAnchor.load(input);
        }
        long verifierFloor = Math.max(0, installedVersionCode - 1);
        ReleaseVerifier.Policy policy = new ReleaseVerifier.Policy(
                PACKAGE_NAME,
                RELEASE_CERTIFICATE_SHA256,
                verifierFloor,
                Build.VERSION.SDK_INT,
                new HashSet<>(Arrays.asList(Build.SUPPORTED_ABIS)),
                Collections.singleton("api.github.com"));
        ReleaseVerifier.VerifiedRelease release = SignedMetadataClient.fetch(
                assets.getMetadata(), assets.getSignature(), trustKey, policy, Instant.now(), provider);
        ReleaseMetadata metadata = release.getMetadata();
        if (!assets.getApk().equals(metadata.getApkUri())) {
            throw new SecurityException("Signed update metadata points to an APK outside the selected private Release.");
        }
        if (metadata.getVersionCode() <= installedVersionCode) return new Result(metadata, null, release);

        File destination = new File(context.getCacheDir(),
                ".youtube-reforge-update-" + metadata.getVersionCode() + "-" + UUID.randomUUID() + ".apk");
        if (destination.exists()) throw new SecurityException("Refusing to overwrite an update candidate file.");
        VerifiedReleaseDownloader.download(release, destination.toPath(), provider);
        return new Result(metadata, destination, release);
    }

    public static final class Result {
        private final ReleaseMetadata metadata;
        private final File apk;
        private final ReleaseVerifier.VerifiedRelease verifiedRelease;
        private Result(ReleaseMetadata metadata, File apk, ReleaseVerifier.VerifiedRelease verifiedRelease) {
            this.metadata = metadata;
            this.apk = apk;
            this.verifiedRelease = verifiedRelease;
        }
        public ReleaseMetadata getMetadata() { return metadata; }
        public ReleaseVerifier.VerifiedRelease getVerifiedRelease() { return verifiedRelease; }
        public boolean hasUpdate() { return apk != null; }
        public File getApk() { return apk; }
        public void discardDownloadedApk() {
            if (apk != null && apk.isFile()) apk.delete();
        }
    }
}
