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

/** Fetches a signed stable manifest over HTTPS, without cookies, credentials, or redirects. */
public final class SignedMetadataClient {
    private SignedMetadataClient() { }

    public static ReleaseVerifier.VerifiedRelease fetch(URI metadataUri, URI signatureUri, PublicKey trustAnchor,
                                                         ReleaseVerifier.Policy policy, Instant now) throws Exception {
        validateEndpoint(metadataUri, policy);
        validateEndpoint(signatureUri, policy);
        if (!metadataUri.getHost().equalsIgnoreCase(signatureUri.getHost())) {
            throw new SecurityException("Metadata and detached signature must use the same configured host.");
        }
        byte[] metadata = get(metadataUri, 32768, "text/plain");
        byte[] signature = get(signatureUri, 512, "text/plain");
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

    private static byte[] get(URI uri, int limit, String accept) throws IOException {
        HttpsURLConnection connection = null;
        try {
            connection = (HttpsURLConnection) new URL(uri.toASCIIString()).openConnection();
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(15000);
            connection.setReadTimeout(20000);
            connection.setRequestMethod("GET");
            connection.setRequestProperty("Accept", accept);
            connection.setRequestProperty("Cache-Control", "no-cache, no-store");
            connection.setRequestProperty("Pragma", "no-cache");
            connection.setRequestProperty("User-Agent", "YouTube-ReForge-Updater/1");
            int status = connection.getResponseCode();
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
}

