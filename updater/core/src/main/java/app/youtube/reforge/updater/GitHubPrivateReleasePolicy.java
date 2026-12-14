package app.youtube.reforge.updater;

import java.net.URI;
import java.util.regex.Pattern;

/** Narrow redirect policy for authenticated private GitHub Release assets. */
public final class GitHubPrivateReleasePolicy {
    private static final String RELEASE_REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge-Private-Releases";
    private static final Pattern ASSET_PATH = Pattern.compile(
            "/repos/" + RELEASE_REPOSITORY + "/releases/assets/[1-9][0-9]{0,18}");
    private static final String API_HOST = "api.github.com";
    private static final String ASSET_HOST = "release-assets.githubusercontent.com";
    private static final String LATEST_RELEASE_PATH = "/repos/" + RELEASE_REPOSITORY + "/releases/latest";

    private GitHubPrivateReleasePolicy() { }

    public static boolean isPrivateReleaseAssetEndpoint(URI uri) {
        if (uri == null || !"https".equalsIgnoreCase(uri.getScheme())
                || !API_HOST.equalsIgnoreCase(uri.getHost()) || uri.getUserInfo() != null
                || (uri.getPort() != -1 && uri.getPort() != 443)
                || uri.getQuery() != null || uri.getFragment() != null
                || uri.getPath() == null || !ASSET_PATH.matcher(uri.getPath()).matches()) {
            return false;
        }
        try {
            return Long.parseLong(uri.getPath().substring(uri.getPath().lastIndexOf('/') + 1)) > 0;
        } catch (NumberFormatException ex) {
            return false;
        }
    }

    /** The sole authenticated release-discovery endpoint used by the updater. */
    public static boolean isPrivateReleaseDiscoveryEndpoint(URI uri) {
        return uri != null && "https".equalsIgnoreCase(uri.getScheme())
                && API_HOST.equalsIgnoreCase(uri.getHost()) && uri.getUserInfo() == null
                && (uri.getPort() == -1 || uri.getPort() == 443)
                && uri.getQuery() == null && uri.getFragment() == null
                && LATEST_RELEASE_PATH.equals(uri.getPath());
    }

    /** Authenticated GitHub routes are limited to reading the latest release and exact asset IDs. */
    public static boolean isAuthenticatedPrivateReleaseEndpoint(URI uri) {
        return isPrivateReleaseDiscoveryEndpoint(uri) || isPrivateReleaseAssetEndpoint(uri);
    }

    /** Public source repository routes must never receive a private-release bearer token. */
    public static boolean isPublicSourceRepositoryEndpoint(URI uri) {
        return uri != null && API_HOST.equalsIgnoreCase(uri.getHost()) && uri.getPath() != null
                && uri.getPath().startsWith("/repos/SkyBotsDeveloper/YouTube-ReForge/");
    }

    /** Validate the only allowed API-to-CDN redirect. The returned URL must be fetched without a token. */
    public static URI validateAssetRedirect(URI source, String location) {
        if (!isPrivateReleaseAssetEndpoint(source) || location == null || location.isEmpty()) {
            throw new SecurityException("GitHub release redirect did not originate from the pinned private asset endpoint.");
        }
        final URI target;
        try { target = URI.create(location); }
        catch (RuntimeException ex) { throw new SecurityException("GitHub release redirect URL is malformed.", ex); }
        if (!target.isAbsolute() || !"https".equalsIgnoreCase(target.getScheme())
                || !ASSET_HOST.equalsIgnoreCase(target.getHost()) || target.getUserInfo() != null
                || (target.getPort() != -1 && target.getPort() != 443)
                || target.getFragment() != null || target.getRawPath() == null
                || !target.getRawPath().startsWith("/")) {
            throw new SecurityException("GitHub release redirect host or URL is not allowlisted.");
        }
        return target;
    }
}
