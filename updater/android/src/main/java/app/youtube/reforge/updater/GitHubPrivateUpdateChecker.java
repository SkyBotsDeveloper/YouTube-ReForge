package app.youtube.reforge.updater;

import android.content.Context;
import android.content.pm.PackageInfo;
import android.content.pm.PackageManager;
import android.net.ConnectivityManager;
import android.net.Network;
import android.net.NetworkCapabilities;
import android.os.Build;

import java.io.ByteArrayInputStream;
import java.io.File;
import java.io.IOException;
import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.LinkOption;
import java.security.PublicKey;
import java.time.Clock;
import java.time.Instant;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashSet;
import java.util.UUID;
import java.util.concurrent.atomic.AtomicBoolean;

/** Authenticates and verifies release metadata before offering an opt-in APK download. */
public final class GitHubPrivateUpdateChecker {
    private static final String PACKAGE_NAME = "app.youtube.reforge";
    private static final String RELEASE_CERTIFICATE_SHA256 =
            "812667abd96451d0d4c635706f290f08163242e298c34af8bd30f1e7b0152780";
    private static final String TRUST_ANCHOR_PEM =
            "-----BEGIN PUBLIC KEY-----\n" +
            "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEmVUUPaWqy6dq1XiXpSBWBkhTep6h\n" +
            "PNYWfh1gFeXQifla5KaK5DNGHO4d1Skdd1kcAWmJrc+ZXBlQrs9Fcs55Dg==\n" +
            "-----END PUBLIC KEY-----\n";
    private static final long STALE_CACHE_AGE_MILLIS = 7L * 24 * 60 * 60 * 1000;

    private GitHubPrivateUpdateChecker() { }

    /** Release discovery and metadata verification transfer no APK bytes. */
    public static Result check(Context context, GitHubDeviceFlowClient.Authorization authorization) throws Exception {
        if (context == null || authorization == null) throw new IllegalArgumentException("App context and GitHub authorization are required.");
        if (Build.VERSION.SDK_INT < 28) throw new SecurityException("YouTube ReForge updates require Android 9 or newer.");
        cleanupStaleCache(context.getCacheDir(), System.currentTimeMillis());
        PackageInfo installed = context.getPackageManager().getPackageInfo(PACKAGE_NAME, 0);
        long installedVersionCode = installed.getLongVersionCode();
        HttpsAuthorizationProvider provider = authorization.provider(Clock.systemUTC());
        GitHubPrivateReleaseLocator.AssetSet assets = GitHubPrivateReleaseLocator.discover(provider);
        PublicKey trustKey;
        try (ByteArrayInputStream input = new ByteArrayInputStream(TRUST_ANCHOR_PEM.getBytes(StandardCharsets.US_ASCII))) {
            trustKey = UpdateTrustAnchor.load(input);
        }
        ReleaseVerifier.Policy policy = new ReleaseVerifier.Policy(
                PACKAGE_NAME,
                RELEASE_CERTIFICATE_SHA256,
                Math.max(0, installedVersionCode - 1),
                Build.VERSION.SDK_INT,
                new HashSet<>(Arrays.asList(Build.SUPPORTED_ABIS)),
                Collections.singleton("api.github.com"));
        ReleaseVerifier.VerifiedRelease release = SignedMetadataClient.fetch(
                assets.getMetadata(), assets.getSignature(), trustKey, policy, Instant.now(), provider);
        ReleaseMetadata metadata = release.getMetadata();
        if (!assets.getApk().equals(metadata.getApkUri())) {
            throw new SecurityException("Signed update metadata points to an APK outside the selected private Release.");
        }
        return new Result(metadata, release, metadata.getVersionCode() > installedVersionCode);
    }

    /** Downloads only after the user accepts the verified update prompt. */
    public static File download(Context context, Result result,
                                GitHubDeviceFlowClient.Authorization authorization,
                                boolean wifiOnly, AtomicBoolean cancelled,
                                VerifiedReleaseDownloader.DownloadObserver observer) throws Exception {
        if (context == null || result == null || authorization == null || cancelled == null || observer == null) {
            throw new IllegalArgumentException("Context, verified release, authorization, cancellation, and progress observer are required.");
        }
        if (!result.hasUpdate()) throw new IllegalStateException("There is no newer verified release to download.");
        if (wifiOnly && !isOnWifi(context)) throw new IOException("Wi-Fi only is enabled, but no Wi-Fi network is active.");
        HttpsAuthorizationProvider provider = authorization.provider(Clock.systemUTC());
        File destination = new File(context.getCacheDir(),
                ".youtube-reforge-update-" + result.getMetadata().getVersionCode() + "-" + UUID.randomUUID() + ".apk");
        if (Files.exists(destination.toPath(), LinkOption.NOFOLLOW_LINKS)) {
            throw new SecurityException("Refusing to overwrite an update candidate file.");
        }
        VerifiedReleaseDownloader.DownloadObserver guardedObserver = new VerifiedReleaseDownloader.DownloadObserver() {
            @Override public boolean isCancelled() {
                return cancelled.get() || (wifiOnly && !isOnWifi(context)) || observer.isCancelled();
            }

            @Override public void onProgress(long bytesDownloaded, long totalBytes) {
                observer.onProgress(bytesDownloaded, totalBytes);
            }
        };
        VerifiedReleaseDownloader.download(result.getVerifiedRelease(), destination.toPath(), provider, guardedObserver);
        result.setDownloadedApk(destination);
        return destination;
    }

    public static boolean isOnWifi(Context context) {
        if (context == null || Build.VERSION.SDK_INT < 23) return false;
        Object service = context.getSystemService(Context.CONNECTIVITY_SERVICE);
        if (!(service instanceof ConnectivityManager)) return false;
        ConnectivityManager manager = (ConnectivityManager) service;
        Network active = manager.getActiveNetwork();
        NetworkCapabilities capabilities = active == null ? null : manager.getNetworkCapabilities(active);
        return capabilities != null && capabilities.hasTransport(NetworkCapabilities.TRANSPORT_WIFI);
    }

    private static void cleanupStaleCache(File cacheDirectory, long nowMillis) {
        File[] files = cacheDirectory.listFiles();
        if (files == null) return;
        long cutoff = nowMillis - STALE_CACHE_AGE_MILLIS;
        for (File file : files) {
            String name = file.getName();
            boolean ownedCandidate = name.matches("\\.youtube-reforge-update-[0-9]+-[0-9a-fA-F-]{36}\\.apk");
            boolean ownedPartial = name.startsWith(".ytr-download-") && name.endsWith(".part");
            if ((ownedCandidate || ownedPartial) && Files.isRegularFile(file.toPath(), LinkOption.NOFOLLOW_LINKS)
                    && file.lastModified() > 0 && file.lastModified() < cutoff) {
                try { Files.deleteIfExists(file.toPath()); }
                catch (IOException ignored) { /* Cache cleanup is best-effort and never touches non-updater files. */ }
            }
        }
    }

    public static final class Result {
        private final ReleaseMetadata metadata;
        private final ReleaseVerifier.VerifiedRelease verifiedRelease;
        private final boolean updateAvailable;
        private File apk;

        private Result(ReleaseMetadata metadata, ReleaseVerifier.VerifiedRelease verifiedRelease, boolean updateAvailable) {
            this.metadata = metadata;
            this.verifiedRelease = verifiedRelease;
            this.updateAvailable = updateAvailable;
        }

        private synchronized void setDownloadedApk(File downloaded) {
            if (apk != null) throw new IllegalStateException("An update candidate is already attached.");
            apk = downloaded;
        }

        public ReleaseMetadata getMetadata() { return metadata; }
        public ReleaseVerifier.VerifiedRelease getVerifiedRelease() { return verifiedRelease; }
        public boolean hasUpdate() { return updateAvailable; }
        public synchronized boolean hasDownloadedApk() { return apk != null && apk.isFile(); }
        public synchronized File getApk() { return apk; }

        public synchronized void discardDownloadedApk() {
            if (apk == null) return;
            try { Files.deleteIfExists(apk.toPath()); }
            catch (IOException ignored) { /* A later stale-cache pass retries cleanup. */ }
            apk = null;
        }
    }
}
