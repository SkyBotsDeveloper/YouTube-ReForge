package app.youtube.reforge.updater;

import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

import javax.net.ssl.HttpsURLConnection;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.util.HashMap;
import java.util.Map;

/** Reads only the latest stable private ReForge release and its three named assets. */
public final class GitHubPrivateReleaseLocator {
    public static final URI LATEST_RELEASE = URI.create(
            "https://api.github.com/repos/" + ReForgeUpdaterConfig.PRIVATE_RELEASE_REPOSITORY + "/releases/latest");
    public static final String METADATA_NAME = "youtube-reforge-release.txt";
    public static final String SIGNATURE_NAME = "youtube-reforge-release.txt.sig";
    public static final String APK_NAME = "youtube-reforge.apk";
    private static final int MAX_RESPONSE_BYTES = 131072;
    private static final int REQUIRED_ASSETS = 3;

    private GitHubPrivateReleaseLocator() { }

    public static AssetSet discover(HttpsAuthorizationProvider authorizationProvider) throws IOException {
        if (!GitHubPrivateReleasePolicy.isPrivateReleaseDiscoveryEndpoint(LATEST_RELEASE)) {
            throw new SecurityException("GitHub release discovery endpoint is not allowlisted.");
        }
        if (authorizationProvider == null) throw new IllegalArgumentException("Authorization provider must not be null.");
        HttpsURLConnection connection = null;
        try {
            connection = (HttpsURLConnection) new URL(LATEST_RELEASE.toASCIIString()).openConnection();
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(15000);
            connection.setReadTimeout(20000);
            connection.setRequestMethod("GET");
            connection.setRequestProperty("Accept", "application/vnd.github+json");
            connection.setRequestProperty("X-GitHub-Api-Version", "2026-03-10");
            connection.setRequestProperty("Cache-Control", "no-cache, no-store");
            connection.setRequestProperty("Pragma", "no-cache");
            connection.setRequestProperty("User-Agent", "YouTube-ReForge-Updater/1");
            SignedMetadataClient.applyAuthorization(connection, LATEST_RELEASE, authorizationProvider);
            int status = connection.getResponseCode();
            if (status != HttpsURLConnection.HTTP_OK) {
                throw new IOException("Private GitHub Releases lookup returned HTTP " + status + ".");
            }
            long declaredSize = connection.getContentLengthLong();
            if (declaredSize > MAX_RESPONSE_BYTES) throw new IOException("GitHub release response exceeds its size limit.");
            byte[] response;
            try (InputStream input = connection.getInputStream()) { response = readBounded(input); }
            return parse(response);
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private static AssetSet parse(byte[] bytes) throws IOException {
        final JSONObject release;
        try {
            release = new JSONObject(new String(bytes, StandardCharsets.UTF_8));
            if (release.getBoolean("draft") || release.getBoolean("prerelease")
                    || release.getString("tag_name").isEmpty()
                    || release.isNull("published_at")) {
                throw new IOException("GitHub did not return a published stable release.");
            }
            JSONArray assets = release.getJSONArray("assets");
            if (assets.length() != REQUIRED_ASSETS) {
                throw new IOException("Private release must contain exactly the signed metadata, signature, and APK assets.");
            }
            Map<String, URI> selected = new HashMap<>();
            for (int i = 0; i < assets.length(); i++) {
                JSONObject asset = assets.getJSONObject(i);
                String name = asset.getString("name");
                if (!METADATA_NAME.equals(name) && !SIGNATURE_NAME.equals(name) && !APK_NAME.equals(name)) {
                    throw new IOException("Private release contains an unexpected asset.");
                }
                if (!"uploaded".equals(asset.getString("state"))) {
                    throw new IOException("A private release asset is not fully uploaded.");
                }
                long id = positiveLong(asset.get("id"));
                long size = positiveLong(asset.get("size"));
                if ((METADATA_NAME.equals(name) && size > 32768)
                        || (SIGNATURE_NAME.equals(name) && size > 512)
                        || (APK_NAME.equals(name) && size > 512L * 1024 * 1024)) {
                    throw new IOException("A named release asset exceeds its size limit.");
                }
                URI expected = URI.create("https://api.github.com/repos/" + ReForgeUpdaterConfig.PRIVATE_RELEASE_REPOSITORY
                        + "/releases/assets/" + id);
                if (!expected.toASCIIString().equals(asset.getString("url"))
                        || selected.putIfAbsent(name, expected) != null) {
                    throw new IOException("GitHub returned a duplicate or unexpected private asset record.");
                }
            }
            URI metadata = selected.get(METADATA_NAME);
            URI signature = selected.get(SIGNATURE_NAME);
            URI apk = selected.get(APK_NAME);
            if (metadata == null || signature == null || apk == null) {
                throw new IOException("Latest private release is missing signed metadata, signature, or APK assets.");
            }
            return new AssetSet(metadata, signature, apk, release.getString("tag_name"));
        } catch (JSONException | RuntimeException ex) {
            throw new IOException("GitHub release response was malformed or incomplete.", ex);
        }
    }

    private static long positiveLong(Object value) throws IOException {
        if (!(value instanceof Number)) throw new IOException("GitHub release asset ID or size was not numeric.");
        String decimal = value.toString();
        if (!decimal.matches("[1-9][0-9]{0,18}")) throw new IOException("GitHub release asset ID or size was invalid.");
        try { return Long.parseLong(decimal); }
        catch (NumberFormatException ex) { throw new IOException("GitHub release asset ID or size was out of range.", ex); }
    }

    private static byte[] readBounded(InputStream input) throws IOException {
        try (ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[4096];
            int count;
            while ((count = input.read(buffer)) != -1) {
                if (output.size() + count > MAX_RESPONSE_BYTES) throw new IOException("GitHub release response exceeds its size limit.");
                output.write(buffer, 0, count);
            }
            return output.toByteArray();
        }
    }

    public static final class AssetSet {
        private final URI metadata;
        private final URI signature;
        private final URI apk;
        private final String tag;

        private AssetSet(URI metadata, URI signature, URI apk, String tag) {
            this.metadata = metadata;
            this.signature = signature;
            this.apk = apk;
            this.tag = tag;
        }
        public URI getMetadata() { return metadata; }
        public URI getSignature() { return signature; }
        public URI getApk() { return apk; }
        public String getTag() { return tag; }
    }
}
