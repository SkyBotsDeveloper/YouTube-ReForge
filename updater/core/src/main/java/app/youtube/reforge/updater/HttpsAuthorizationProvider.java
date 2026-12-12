package app.youtube.reforge.updater;

import java.io.IOException;
import java.net.URI;

/**
 * Supplies a short-lived bearer token for an already-allowlisted HTTPS endpoint.
 * Implementations should obtain tokens through Android's user-approved OAuth flow and must not
 * persist access tokens or embed a repository credential in the application.
 */
@FunctionalInterface
public interface HttpsAuthorizationProvider {
    HttpsAuthorizationProvider NONE = endpoint -> null;

    /** Return {@code null} for a public endpoint or the raw token (without the {@code Bearer} prefix). */
    String bearerToken(URI endpoint) throws IOException;
}
