package app.youtube.reforge.updater;

import java.net.URI;
import java.security.PublicKey;
import java.security.Signature;
import java.time.Instant;
import java.util.Base64;
import java.util.Collections;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/** Fail-closed signature and device-policy verifier. */
public final class ReleaseVerifier {
    private ReleaseVerifier() { }

    public static final class Policy {
        private final String packageName;
        private final String certificateSha256;
        private final long installedVersionCode;
        private final int deviceSdk;
        private final Set<String> deviceAbis;
        private final Set<String> allowedHosts;

        public Policy(String packageName, String certificateSha256, long installedVersionCode,
                      int deviceSdk, Set<String> deviceAbis, Set<String> allowedHosts) {
            this.packageName = packageName;
            this.certificateSha256 = certificateSha256.toLowerCase(Locale.ROOT);
            this.installedVersionCode = installedVersionCode;
            this.deviceSdk = deviceSdk;
            this.deviceAbis = Collections.unmodifiableSet(new HashSet<>(deviceAbis));
            Set<String> normalizedHosts = new HashSet<>();
            for (String host : allowedHosts) normalizedHosts.add(host.toLowerCase(Locale.ROOT));
            this.allowedHosts = Collections.unmodifiableSet(normalizedHosts);
        }

        boolean allowsHost(String host) { return allowedHosts.contains(host.toLowerCase(Locale.ROOT)); }
    }

    public static final class VerifiedRelease {
        private final ReleaseMetadata metadata;
        private VerifiedRelease(ReleaseMetadata metadata) { this.metadata = metadata; }
        public ReleaseMetadata getMetadata() { return metadata; }
    }

    public static VerifiedRelease verify(byte[] payload, byte[] base64Signature, PublicKey publicKey,
                                         Policy policy, Instant now) throws Exception {
        if (publicKey == null || !"EC".equalsIgnoreCase(publicKey.getAlgorithm())) {
            throw new SecurityException("The update trust anchor is not an EC public key.");
        }
        ReleaseMetadata metadata = ReleaseMetadata.parse(payload);
        byte[] signatureBytes;
        try {
            String encoded = new String(base64Signature, java.nio.charset.StandardCharsets.US_ASCII).trim();
            if (!encoded.matches("[A-Za-z0-9+/]+={0,2}")) throw new IllegalArgumentException("Invalid base64 signature encoding.");
            signatureBytes = Base64.getDecoder().decode(encoded);
        } catch (RuntimeException ex) {
            throw new SecurityException("The update metadata signature encoding is invalid.", ex);
        }
        Signature verifier = Signature.getInstance("SHA256withECDSA");
        verifier.initVerify(publicKey);
        verifier.update(payload);
        if (!verifier.verify(signatureBytes)) throw new SecurityException("Update metadata signature verification failed.");

        if (!policy.packageName.equals(metadata.getPackageName())) throw new SecurityException("Update package identity mismatch.");
        if (!constantTimeEquals(policy.certificateSha256, metadata.getSigningCertificateSha256())) {
            throw new SecurityException("Update APK signing certificate mismatch.");
        }
        if (metadata.getVersionCode() <= policy.installedVersionCode) throw new SecurityException("Update is a downgrade or replay.");
        if (metadata.getMinSdk() < 28 || policy.deviceSdk < 28 || metadata.getMinSdk() > policy.deviceSdk) {
            throw new SecurityException("Update is not compatible with the Android 9+ target policy or this device API level.");
        }
        boolean abiMatch = false;
        for (String abi : metadata.getAbis()) if (policy.deviceAbis.contains(abi)) abiMatch = true;
        if (!abiMatch) throw new SecurityException("Update does not contain a native architecture supported by this device.");
        if (metadata.getPublishedAt().isAfter(now.plusSeconds(600))) throw new SecurityException("Update metadata publication time is in the future.");

        URI uri = metadata.getApkUri();
        if (!"https".equalsIgnoreCase(uri.getScheme()) || uri.getHost() == null || uri.getUserInfo() != null || uri.getFragment() != null
                || (uri.getPort() != -1 && uri.getPort() != 443)
                || !policy.allowedHosts.contains(uri.getHost().toLowerCase(Locale.ROOT))) {
            throw new SecurityException("Update URL is outside the configured HTTPS host allowlist.");
        }
        return new VerifiedRelease(metadata);
    }

    private static boolean constantTimeEquals(String left, String right) {
        return java.security.MessageDigest.isEqual(
                left.toLowerCase(Locale.ROOT).getBytes(java.nio.charset.StandardCharsets.US_ASCII),
                right.toLowerCase(Locale.ROOT).getBytes(java.nio.charset.StandardCharsets.US_ASCII));
    }
}
