package app.youtube.reforge.updater;

/** Non-secret build settings. Register a GitHub App with Device Flow and fill in its public client ID. */
public final class ReForgeUpdaterConfig {
    public static final long PRIVATE_REPOSITORY_ID = 1492548672L;
    /** Public OAuth client identifier; intentionally empty until the owner registers the GitHub App. */
    public static final String GITHUB_APP_CLIENT_ID = "";

    private ReForgeUpdaterConfig() { }
}
