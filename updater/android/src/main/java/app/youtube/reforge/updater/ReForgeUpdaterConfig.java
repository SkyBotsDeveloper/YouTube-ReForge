package app.youtube.reforge.updater;

/** Non-secret build settings for the separate private binary-delivery repository. */
public final class ReForgeUpdaterConfig {
    public static final String PRIVATE_RELEASE_REPOSITORY = "SkyBotsDeveloper/YouTube-ReForge-Private-Releases";
    /** GitHub API-verified ID of SkyBotsDeveloper/YouTube-ReForge-Private-Releases. */
    public static final long PRIVATE_REPOSITORY_ID = 1494841928L;
    /** Public OAuth client identifier; intentionally empty until the owner registers the GitHub App. */
    public static final String GITHUB_APP_CLIENT_ID = "";

    public static boolean isConfigured() {
        return PRIVATE_REPOSITORY_ID > 0 && !GITHUB_APP_CLIENT_ID.isEmpty();
    }

    private ReForgeUpdaterConfig() { }
}
