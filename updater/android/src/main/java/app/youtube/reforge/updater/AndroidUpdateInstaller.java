package app.youtube.reforge.updater;

import android.app.PendingIntent;
import android.content.Context;
import android.content.Intent;
import android.content.pm.PackageInfo;
import android.content.pm.PackageInstaller;
import android.content.pm.PackageManager;
import android.content.pm.Signature;
import android.os.Build;

import java.io.File;
import java.io.FileInputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.nio.file.Files;
import java.security.MessageDigest;
import java.util.HashSet;
import java.util.Locale;
import java.util.Set;

/** Android API 28+ package/signature checks followed by the system's user-approved installer. */
public final class AndroidUpdateInstaller {
    private AndroidUpdateInstaller() { }

    public static void prepareInstall(Context context, File apk, ReleaseVerifier.VerifiedRelease release)
            throws Exception {
        ReleaseMetadata metadata = release.getMetadata();
        if (Build.VERSION.SDK_INT < metadata.getMinSdk() || Build.VERSION.SDK_INT < 28) {
            throw new SecurityException("This release is not supported on the current Android version.");
        }
        if (!apk.isFile() || Files.isSymbolicLink(apk.toPath()) || apk.length() != metadata.getApkSize()) {
            throw new SecurityException("Downloaded APK file is missing, redirected, or has the wrong size.");
        }
        if (!hash(apk).equalsIgnoreCase(metadata.getApkSha256())) throw new SecurityException("Downloaded APK hash mismatch.");

        Set<String> deviceAbis = new HashSet<>();
        for (String abi : Build.SUPPORTED_ABIS) deviceAbis.add(abi);
        boolean abiMatch = false;
        for (String abi : metadata.getAbis()) if (deviceAbis.contains(abi)) abiMatch = true;
        if (!abiMatch) throw new SecurityException("This APK does not support the device ABI.");

        PackageManager manager = context.getPackageManager();
        if (!manager.canRequestPackageInstalls()) {
            throw new SecurityException("Allow installs from YouTube ReForge in Android Settings before starting this update.");
        }
        PackageInfo incoming = manager.getPackageArchiveInfo(apk.getAbsolutePath(), PackageManager.GET_SIGNING_CERTIFICATES);
        if (incoming == null || !metadata.getPackageName().equals(incoming.packageName)
                || incoming.getLongVersionCode() != metadata.getVersionCode()) {
            throw new SecurityException("APK package/version does not match authenticated release metadata.");
        }
        if (incoming.signingInfo == null || incoming.signingInfo.getApkContentsSigners().length != 1) {
            throw new SecurityException("APK must have exactly one expected release signer.");
        }
        String signer = hash(incoming.signingInfo.getApkContentsSigners()[0].toByteArray());
        if (!signer.equalsIgnoreCase(metadata.getSigningCertificateSha256())) {
            throw new SecurityException("APK signing certificate does not match the pinned ReForge release identity.");
        }

        PackageInfo installed = manager.getPackageInfo(metadata.getPackageName(), PackageManager.GET_SIGNING_CERTIFICATES);
        if (installed.getLongVersionCode() >= metadata.getVersionCode()) {
            throw new SecurityException("Update is not newer than the installed application.");
        }
        if (installed.signingInfo == null || installed.signingInfo.getApkContentsSigners().length != 1
                || !hash(installed.signingInfo.getApkContentsSigners()[0].toByteArray())
                .equalsIgnoreCase(metadata.getSigningCertificateSha256())) {
            throw new SecurityException("Installed app identity does not match the update signer.");
        }

        PackageInstaller installer = manager.getPackageInstaller();
        PackageInstaller.SessionParams params = new PackageInstaller.SessionParams(PackageInstaller.SessionParams.MODE_FULL_INSTALL);
        params.setAppPackageName(metadata.getPackageName());
        params.setSize(apk.length());
        if (Build.VERSION.SDK_INT >= 31) {
            params.setRequireUserAction(PackageInstaller.SessionParams.USER_ACTION_REQUIRED);
        }
        int sessionId = installer.createSession(params);
        try (PackageInstaller.Session session = installer.openSession(sessionId);
             InputStream in = new FileInputStream(apk);
             OutputStream out = session.openWrite("base.apk", 0, apk.length())) {
            byte[] buffer = new byte[65536];
            int count;
            while ((count = in.read(buffer)) != -1) out.write(buffer, 0, count);
            session.fsync(out);
            Intent status = new Intent(context, UpdateInstallReceiver.class)
                    .setAction(context.getPackageName() + ".REFORGE_INSTALL_" + sessionId);
            int flags = PendingIntent.FLAG_UPDATE_CURRENT;
            if (Build.VERSION.SDK_INT >= 31) flags |= PendingIntent.FLAG_MUTABLE;
            PendingIntent result = PendingIntent.getBroadcast(context, sessionId, status, flags);
            session.commit(result.getIntentSender());
        } catch (Exception ex) {
            installer.abandonSession(sessionId);
            throw ex;
        }
    }

    private static String hash(File file) throws Exception {
        MessageDigest digest = MessageDigest.getInstance("SHA-256");
        try (InputStream in = new FileInputStream(file)) {
            byte[] buffer = new byte[65536];
            int count;
            while ((count = in.read(buffer)) != -1) digest.update(buffer, 0, count);
        }
        return toHex(digest.digest());
    }

    private static String hash(byte[] bytes) throws Exception {
        return toHex(MessageDigest.getInstance("SHA-256").digest(bytes));
    }

    private static String toHex(byte[] bytes) {
        StringBuilder output = new StringBuilder(bytes.length * 2);
        for (byte value : bytes) output.append(String.format(Locale.ROOT, "%02x", value & 0xff));
        return output.toString();
    }
}

