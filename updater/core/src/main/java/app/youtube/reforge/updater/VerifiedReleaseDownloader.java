package app.youtube.reforge.updater;

import javax.net.ssl.HttpsURLConnection;
import java.io.BufferedInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URI;
import java.net.URL;
import java.nio.file.AtomicMoveNotSupportedException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.nio.file.StandardCopyOption;
import java.nio.file.StandardOpenOption;
import java.security.MessageDigest;
import java.util.Locale;

/** Downloads one already-authenticated release; refuses redirects and partial artifacts. */
public final class VerifiedReleaseDownloader {
    private VerifiedReleaseDownloader() { }

    public static Path download(ReleaseVerifier.VerifiedRelease release, Path destination) throws IOException {
        return download(release, destination, HttpsAuthorizationProvider.NONE);
    }

    public static Path download(ReleaseVerifier.VerifiedRelease release, Path destination,
                                HttpsAuthorizationProvider authorizationProvider) throws IOException {
        return download(release, destination, authorizationProvider, DownloadObserver.NONE);
    }

    public static Path download(ReleaseVerifier.VerifiedRelease release, Path destination,
                                HttpsAuthorizationProvider authorizationProvider, DownloadObserver observer) throws IOException {
        if (authorizationProvider == null) throw new IllegalArgumentException("Authorization provider must not be null.");
        if (observer == null) throw new IllegalArgumentException("Download observer must not be null.");
        ReleaseMetadata metadata = release.getMetadata();
        Path parent = destination.toAbsolutePath().getParent();
        if (parent == null || !Files.isDirectory(parent)) throw new IOException("Update destination directory does not exist.");
        if (Files.exists(destination)) throw new IOException("Refusing to overwrite an existing update file.");
        Path part = Files.createTempFile(parent, ".ytr-download-", ".part");
        HttpsURLConnection connection = null;
        boolean committed = false;
        try {
            URI requestUri = metadata.getApkUri();
            connection = openConnection(requestUri, authorizationProvider);
            int status = connection.getResponseCode();
            if (status == HttpsURLConnection.HTTP_MOVED_TEMP
                    && GitHubPrivateReleasePolicy.isPrivateReleaseAssetEndpoint(requestUri)) {
                URI redirect = GitHubPrivateReleasePolicy.validateAssetRedirect(
                        requestUri, connection.getHeaderField("Location"));
                connection.disconnect();
                connection = openConnection(redirect, HttpsAuthorizationProvider.NONE);
                status = connection.getResponseCode();
            }
            if (status != HttpsURLConnection.HTTP_OK) throw new IOException("Update server returned HTTP " + status + "; redirects are not followed.");
            long declaredLength = connection.getContentLengthLong();
            if (declaredLength >= 0 && declaredLength != metadata.getApkSize()) throw new IOException("Update content length does not match signed metadata.");
            MessageDigest digest;
            try { digest = MessageDigest.getInstance("SHA-256"); }
            catch (Exception ex) { throw new IOException("SHA-256 is unavailable.", ex); }
            long written = 0;
            byte[] buffer = new byte[65536];
            observer.onProgress(0, metadata.getApkSize());
            try (InputStream in = new BufferedInputStream(connection.getInputStream());
                 OutputStream out = Files.newOutputStream(part, StandardOpenOption.WRITE, StandardOpenOption.TRUNCATE_EXISTING)) {
                int count;
                while ((count = in.read(buffer)) != -1) {
                    if (observer.isCancelled()) throw new IOException("Update download was cancelled.");
                    written += count;
                    if (written > metadata.getApkSize()) throw new IOException("Update download exceeded its signed length.");
                    digest.update(buffer, 0, count);
                    out.write(buffer, 0, count);
                    observer.onProgress(written, metadata.getApkSize());
                }
            }
            if (observer.isCancelled()) throw new IOException("Update download was cancelled.");
            if (written != metadata.getApkSize()) throw new IOException("Update download was incomplete.");
            String actualHash = toHex(digest.digest());
            if (!MessageDigest.isEqual(actualHash.getBytes(java.nio.charset.StandardCharsets.US_ASCII),
                    metadata.getApkSha256().toLowerCase(Locale.ROOT).getBytes(java.nio.charset.StandardCharsets.US_ASCII))) {
                throw new IOException("Update APK SHA-256 does not match signed metadata.");
            }
            try { Files.move(part, destination, StandardCopyOption.ATOMIC_MOVE); }
            catch (AtomicMoveNotSupportedException ex) { Files.move(part, destination); }
            committed = true;
            return destination;
        } finally {
            if (connection != null) connection.disconnect();
            if (!committed) Files.deleteIfExists(part);
        }
    }

    public interface DownloadObserver {
        DownloadObserver NONE = new DownloadObserver() {
            @Override public boolean isCancelled() { return false; }
            @Override public void onProgress(long bytesDownloaded, long totalBytes) { }
        };

        boolean isCancelled();
        void onProgress(long bytesDownloaded, long totalBytes);
    }

    private static HttpsURLConnection openConnection(URI uri, HttpsAuthorizationProvider authorizationProvider)
            throws IOException {
        HttpsURLConnection connection = (HttpsURLConnection) new URL(uri.toASCIIString()).openConnection();
        connection.setInstanceFollowRedirects(false);
        connection.setConnectTimeout(15000);
        connection.setReadTimeout(30000);
        connection.setRequestMethod("GET");
        connection.setRequestProperty("Accept",
                GitHubPrivateReleasePolicy.isPrivateReleaseAssetEndpoint(uri)
                        ? "application/octet-stream" : "application/vnd.android.package-archive");
        connection.setRequestProperty("User-Agent", "YouTube-ReForge-Updater/1");
        SignedMetadataClient.applyAuthorization(connection, uri, authorizationProvider);
        return connection;
    }

    private static String toHex(byte[] bytes) {
        StringBuilder out = new StringBuilder(bytes.length * 2);
        for (byte value : bytes) out.append(String.format(Locale.ROOT, "%02x", value & 0xff));
        return out.toString();
    }
}
