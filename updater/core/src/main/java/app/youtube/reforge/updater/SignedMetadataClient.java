package app.youtube.reforge.updater;

import javax.net.ssl.HttpsURLConnection;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.URL;
import java.security.PublicKey;
import java.time.Instant;
import java.util.Locale;
import java.util.Set;

/** Fetches a signed stable manifest over HTTPS, without cookies or redirects. */
public final class SignedMetadataClient {
    private SignedMetadataClient() { }

    public static ReleaseVerifier.VerifiedRelease fetch(URI metadataUri, URI signatureUri, PublicKey trustAnchor,
                                                         ReleaseVerifier.Policy policy, Instant now) throws Exception {
        return fetch(metadataUri, signatureUri, trustAnchor, policy, now, HttpsAuthorizationProvider.NONE);
    }

    public static ReleaseVerifier.VerifiedRelease fetch(URI metadataUri, URI signatureUri, PublicKey trustAnchor,
                                                         ReleaseVerifier.Policy policy, Instant now,
                                                         HttpsAuthorizationProvider authorizationProvider) throws Exception {
        if (authorizationProvider == null) throw new IllegalArgumentException("Authorization provider must not be null.");
        validateEndpoint(metadataUri, policy);
        validateEndpoint(signatureUri, policy);
        if (!metadataUri.getHost().equalsIgnoreCase(signatureUri.getHost())) {
            throw new SecurityException("Metadata and detached signature must use the same configured host.");
        }
        byte[] metadata = get(metadataUri, 32768, "text/plain", authorizationProvider);
        byte[] signature = get(signatureUri, 512, "text/plain", authorizationProvider);
        return ReleaseVerifier.verify(metadata, signature, trustAnchor, policy, now);
    }

    private static void validateEndpoint(URI uri, ReleaseVerifier.Policy policy) {
        if (uri == null || !"https".equalsIgnoreCase(uri.getScheme()) || uri.getHost() == null
                || uri.getUserInfo() != null || uri.getFragment() != null
                || (uri.getPort() != -1 && uri.getPort() != 443)
                || !policy.allowsHost(uri.getHost())) {
            throw new SecurityException("Update metadata endpoint is outside the configured HTTPS host allowlist.");
        }
    }

    private static byte[] get(URI uri, int limit, String accept, HttpsAuthorizationProvider authorizationProvider) throws IOException {
        HttpsURLConnection connection = null;
        try {
            boolean privateGitHubAsset = GitHubPrivateReleasePolicy.isPrivateReleaseAssetEndpoint(uri);
            connection = openConnection(uri, privateGitHubAsset ? "application/octet-stream" : accept,
                    authorizationProvider);
            int status = connection.getResponseCode();
            if (status == HttpsURLConnection.HTTP_MOVED_TEMP && privateGitHubAsset) {
                URI redirect = GitHubPrivateReleasePolicy.validateAssetRedirect(
                        uri, connection.getHeaderField("Location"));
                connection.disconnect();
                connection = openConnection(redirect, "application/octet-stream", HttpsAuthorizationProvider.NONE);
                status = connection.getResponseCode();
            }
            if (status != HttpsURLConnection.HTTP_OK) throw new IOException("Update metadata server returned HTTP " + status + "; redirects are not followed.");
            long declared = connection.getContentLengthLong();
            if (declared > limit) throw new IOException("Update metadata response exceeds its size limit.");
            try (InputStream input = connection.getInputStream(); ByteArrayOutputStream output = new ByteArrayOutputStream()) {
                byte[] buffer = new byte[1024];
                int count;
                while ((count = input.read(buffer)) != -1) {
                    if (output.size() + count > limit) throw new IOException("Update metadata response exceeds its size limit.");
                    output.write(buffer, 0, count);
                }
                return output.toByteArray();
            }
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private static HttpsURLConnection openConnection(URI uri, String accept,
                                                       HttpsAuthorizationProvider authorizationProvider)
            throws IOException {
        HttpsURLConnection connection = (HttpsURLConnection) new URL(uri.toASCIIString()).openConnection();
        connection.setInstanceFollowRedirects(false);
        connection.setConnectTimeout(15000);
        connection.setReadTimeout(20000);
        connection.setRequestMethod("GET");
        connection.setRequestProperty("Accept", accept);
        connection.setRequestProperty("Cache-Control", "no-cache, no-store");
        connection.setRequestProperty("Pragma", "no-cache");
        connection.setRequestProperty("User-Agent", "YouTube-ReForge-Updater/1");
        applyAuthorization(connection, uri, authorizationProvider);
        return connection;
    }

    static void applyAuthorization(HttpsURLConnection connection, URI uri,
                                   HttpsAuthorizationProvider authorizationProvider) throws IOException {
        String token = authorizationProvider.bearerToken(uri);
        String value = bearerHeader(token);
        if (value != null) connection.setRequestProperty("Authorization", value);
    }

    static String bearerHeader(String token) {
        if (token == null) return null;
        if (token.isEmpty() || token.length() > 4090
                || !token.matches("[A-Za-z0-9\\-._~+/]+=*")) {
            throw new SecurityException("Update authorization token has an invalid or unsafe format.");
        }
        return "Bearer " + token;
    }
}
