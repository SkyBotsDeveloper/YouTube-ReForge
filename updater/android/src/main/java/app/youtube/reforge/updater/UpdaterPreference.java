package app.youtube.reforge.updater;

import android.app.AlertDialog;
import android.content.Context;
import android.content.Intent;
import android.net.Uri;
import android.os.Handler;
import android.os.Looper;
import android.preference.Preference;
import android.provider.Settings;
import android.util.AttributeSet;

import java.time.Instant;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.atomic.AtomicBoolean;

/** Owner-authorized manual update flow exposed from ReVanced Settings. */
@SuppressWarnings("deprecation")
public final class UpdaterPreference extends Preference {
    private final Handler main = new Handler(Looper.getMainLooper());
    private final AtomicBoolean busy = new AtomicBoolean();

    public UpdaterPreference(Context context, AttributeSet attributes) {
        super(context, attributes);
        setOnPreferenceClickListener(preference -> {
            beginAuthorization();
            return true;
        });
    }

    private void beginAuthorization() {
        if (!busy.compareAndSet(false, true)) {
            showMessage("YouTube ReForge updates", "An update check is already running.");
            return;
        }
        if (ReForgeUpdaterConfig.GITHUB_APP_CLIENT_ID.isEmpty()) {
            busy.set(false);
            showMessage("Updater setup required",
                    "The project owner must register a GitHub App with Device Flow enabled and add its public client ID to the updater build. No account token or client secret is embedded.");
            return;
        }
        Flow flow = new Flow();
        flow.worker = Executors.newSingleThreadExecutor(runnable -> new Thread(runnable, "reforge-update-auth"));
        flow.client = new GitHubDeviceFlowClient(
                ReForgeUpdaterConfig.GITHUB_APP_CLIENT_ID, ReForgeUpdaterConfig.PRIVATE_REPOSITORY_ID);
        flow.worker.execute(() -> {
            try {
                flow.challenge = flow.client.begin(Instant.now());
                main.post(() -> showChallenge(flow));
            } catch (Exception ex) {
                main.post(() -> finishWithMessage(flow, "GitHub authorization could not start. Check the network and GitHub App configuration."));
            }
        });
    }

    private void showChallenge(Flow flow) {
        if (flow.cancelled.get()) { finish(flow); return; }
        try {
            AlertDialog dialog = new AlertDialog.Builder(getContext())
                    .setTitle("Authorize YouTube ReForge")
                    .setMessage("Open GitHub's verification page and enter this one-time code:\n\n"
                            + flow.challenge.getUserCode()
                            + "\n\nGitHub handles sign-in. ReForge never asks for or stores your password. Authorization is limited to the private project repository.")
                    .setPositiveButton("Open GitHub", null)
                    .setNegativeButton("Cancel", (window, which) -> flow.cancelled.set(true))
                    .create();
            flow.dialog = dialog;
            dialog.setOnCancelListener(window -> flow.cancelled.set(true));
            dialog.setOnDismissListener(window -> {
                if (!flow.authorized) flow.cancelled.set(true);
            });
            dialog.setOnShowListener(window -> dialog.getButton(AlertDialog.BUTTON_POSITIVE).setOnClickListener(view -> {
                try {
                    Intent browser = new Intent(Intent.ACTION_VIEW, Uri.parse(flow.challenge.getVerificationUri().toASCIIString()));
                    getContext().startActivity(browser);
                } catch (RuntimeException ex) {
                    showMessage("Open GitHub manually", "Visit https://github.com/login/device and enter the code shown here.");
                }
            }));
            dialog.show();
            schedulePoll(flow, flow.challenge.getPollIntervalSeconds());
        } catch (RuntimeException ex) {
            flow.cancelled.set(true);
            finishWithMessage(flow, "The authorization prompt could not be shown.");
        }
    }

    private void schedulePoll(Flow flow, long delaySeconds) {
        main.postDelayed(() -> {
            if (flow.cancelled.get()) { finish(flow); return; }
            flow.worker.execute(() -> {
                try {
                    GitHubDeviceFlowClient.PollResult result = flow.client.poll(flow.challenge, Instant.now());
                    main.post(() -> handlePoll(flow, result));
                } catch (Exception ex) {
                    main.post(() -> finishWithMessage(flow, "GitHub authorization polling failed. Start a new check and try again."));
                }
            });
        }, Math.max(1, delaySeconds) * 1000L);
    }

    private void handlePoll(Flow flow, GitHubDeviceFlowClient.PollResult result) {
        if (flow.cancelled.get()) { finish(flow); return; }
        switch (result.getState()) {
            case PENDING:
                if (flow.dialog != null && flow.dialog.isShowing()) {
                    flow.dialog.setMessage("Enter the one-time code " + flow.challenge.getUserCode()
                            + " at https://github.com/login/device. Waiting for GitHub authorization…");
                }
                schedulePoll(flow, result.getWaitSeconds());
                break;
            case AUTHORIZED:
                flow.authorized = true;
                if (flow.dialog != null) flow.dialog.dismiss();
                checkPrivateRelease(flow, result.getAuthorization());
                break;
            case DENIED:
                finishWithMessage(flow, "GitHub authorization was denied. No update was downloaded.");
                break;
            case EXPIRED:
                finishWithMessage(flow, "The one-time GitHub code expired. Start a new update check.");
                break;
            default:
                finishWithMessage(flow, "GitHub authorization did not complete. Start a new update check.");
                break;
        }
    }

    private void checkPrivateRelease(Flow flow, GitHubDeviceFlowClient.Authorization authorization) {
        flow.worker.execute(() -> {
            try {
                GitHubPrivateUpdateChecker.Result result = GitHubPrivateUpdateChecker.check(getContext(), authorization);
                main.post(() -> {
                    finish(flow);
                    showUpdateResult(result);
                });
            } catch (Exception ex) {
                main.post(() -> finishWithMessage(flow,
                        "No signed compatible private update could be verified. Check the owner's private Release and try again."));
            }
        });
    }

    private void showUpdateResult(GitHubPrivateUpdateChecker.Result result) {
        ReleaseMetadata metadata = result.getMetadata();
        if (!result.hasUpdate()) {
            showMessage("YouTube ReForge is up to date", "Installed version " + metadata.getVersionName()
                    + " is current. No APK was downloaded or installed.");
            return;
        }
        AlertDialog dialog = new AlertDialog.Builder(getContext())
                .setTitle("Verified update available")
                .setMessage("Version " + metadata.getVersionName() + " (" + metadata.getVersionCode() + ")\n"
                        + "SHA-256: " + metadata.getApkSha256()
                        + "\nRelease certificate: " + metadata.getSigningCertificateSha256()
                        + "\n\nAndroid will ask you to confirm installation.")
                .setPositiveButton("Install", (window, which) -> installVerified(result))
                .setNegativeButton("Not now", (window, which) -> result.discardDownloadedApk())
                .create();
        dialog.setOnCancelListener(window -> result.discardDownloadedApk());
        dialog.show();
    }

    private void installVerified(GitHubPrivateUpdateChecker.Result result) {
        if (!getContext().getPackageManager().canRequestPackageInstalls()) {
            AlertDialog permission = new AlertDialog.Builder(getContext())
                    .setTitle("Allow YouTube ReForge updates")
                    .setMessage("Android requires you to allow this app to request updates before installation. ReForge will then check the signed update again; Android still asks for final approval.")
                    .setPositiveButton("Open Android settings", (window, which) -> {
                        result.discardDownloadedApk();
                        try {
                            Intent settings = new Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
                                    Uri.parse("package:" + getContext().getPackageName()));
                            getContext().startActivity(settings);
                        } catch (RuntimeException ex) {
                            showMessage("Open Android settings", "Allow installs from this app in Android Settings, then start a new update check.");
                        }
                    })
                    .setNegativeButton("Cancel", (window, which) -> result.discardDownloadedApk())
                    .create();
            permission.setOnCancelListener(window -> result.discardDownloadedApk());
            permission.show();
            return;
        }
        ExecutorService installer = Executors.newSingleThreadExecutor(runnable -> new Thread(runnable, "reforge-update-install"));
        installer.execute(() -> {
            String message;
            try {
                AndroidUpdateInstaller.prepareInstall(getContext(), result.getApk(), result.getVerifiedRelease());
                message = "Android's package installer is ready. Review and approve its confirmation to continue.";
            } catch (Exception ex) {
                message = "The verified update could not be handed to Android's installer. Check install permission and try again.";
            } finally {
                result.discardDownloadedApk();
                installer.shutdown();
            }
            String finalMessage = message;
            main.post(() -> showMessage("YouTube ReForge update", finalMessage));
        });
    }

    private void finishWithMessage(Flow flow, String message) {
        finish(flow);
        showMessage("YouTube ReForge updates", message);
    }

    private void finish(Flow flow) {
        if (flow.dialog != null && flow.dialog.isShowing()) flow.dialog.dismiss();
        if (flow.worker != null) flow.worker.shutdownNow();
        busy.set(false);
    }

    private void showMessage(String title, String message) {
        try { new AlertDialog.Builder(getContext()).setTitle(title).setMessage(message).setPositiveButton("OK", null).show(); }
        catch (RuntimeException ignored) { /* The settings screen may have been closed while the request completed. */ }
    }

    private static final class Flow {
        private final AtomicBoolean cancelled = new AtomicBoolean();
        private GitHubDeviceFlowClient client;
        private GitHubDeviceFlowClient.Challenge challenge;
        private GitHubDeviceFlowClient.Authorization authorization;
        private AlertDialog dialog;
        private ExecutorService worker;
        private boolean authorized;
    }
}
