package app.youtube.reforge.updater;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.Signature;
import java.time.Instant;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collections;
import java.util.HashSet;
import java.util.Set;

/** Small dependency-free checks; this is not an Android runtime test. */
public final class UpdateCoreSelfTest {
    private static final String CERT = "812667abd96451d0d4c635706f290f08163242e298c34af8bd30f1e7b0152780";
    private static final String HASH = "a".repeat(64);
    private static final String PACKAGE = "app.youtube.reforge";
    private static final Instant NOW = Instant.parse("2026-12-12T00:00:00Z");

    public static void main(String[] args) throws Exception {
        KeyPairGenerator generator = KeyPairGenerator.getInstance("EC");
        generator.initialize(256);
        KeyPair keyPair = generator.generateKeyPair();
        byte[] payload = metadata(2, "arm64-v8a,armeabi-v7a", "https://updates.example.test/releases/2.apk", NOW.minusSeconds(5));
        byte[] signature = sign(keyPair, payload);
        ReleaseVerifier.Policy policy = policy(1, new HashSet<>(Arrays.asList("arm64-v8a")), Collections.singleton("updates.example.test"));
        require(ReleaseVerifier.verify(payload, signature, keyPair.getPublic(), policy, NOW).getMetadata().getVersionCode() == 2,
                "valid signed update rejected");

        reject("payload tamper", () -> ReleaseVerifier.verify(replace(payload, "versionCode=2", "versionCode=3"), signature, keyPair.getPublic(), policy, NOW));
        byte[] corruptedSignature = signature.clone();
        corruptedSignature[0] = '!';
        reject("signature tamper", () -> ReleaseVerifier.verify(payload, corruptedSignature, keyPair.getPublic(), policy, NOW));
        reject("wrong package", () -> {
            byte[] wrongPackage = metadataFor("other.package", 2, NOW).getBytes(StandardCharsets.US_ASCII);
            ReleaseVerifier.verify(wrongPackage, sign(keyPair, wrongPackage), keyPair.getPublic(), policy, NOW);
        });
        reject("wrong APK certificate", () -> {
            byte[] wrongCertificate = replace(payload, "signingCertificateSha256=" + CERT,
                    "signingCertificateSha256=" + "b".repeat(64));
            ReleaseVerifier.verify(wrongCertificate, sign(keyPair, wrongCertificate), keyPair.getPublic(), policy, NOW);
        });
        reject("downgrade/replay", () -> ReleaseVerifier.verify(payload, signature, keyPair.getPublic(), policy(2, policyAbis(), policyHosts()), NOW));
        reject("unsupported ABI", () -> ReleaseVerifier.verify(payload, signature, keyPair.getPublic(), policy(1, Collections.singleton("x86"), policyHosts()), NOW));
        reject("unapproved host", () -> {
            byte[] badHost = metadata(2, "arm64-v8a,armeabi-v7a", "https://evil.example.test/2.apk", NOW.minusSeconds(5));
            ReleaseVerifier.verify(badHost, sign(keyPair, badHost), keyPair.getPublic(), policy, NOW);
        });
        reject("URL user info", () -> {
            byte[] userInfo = metadata(2, "arm64-v8a,armeabi-v7a", "https://attacker@updates.example.test/2.apk", NOW.minusSeconds(5));
            ReleaseVerifier.verify(userInfo, sign(keyPair, userInfo), keyPair.getPublic(), policy, NOW);
        });
        reject("future publication time", () -> {
            byte[] future = metadata(2, "arm64-v8a,armeabi-v7a", "https://updates.example.test/releases/2.apk", NOW.plusSeconds(601));
            ReleaseVerifier.verify(future, sign(keyPair, future), keyPair.getPublic(), policy, NOW);
        });
        reject("device below Android 9 policy", () -> {
            byte[] lowerManifestMinSdk = metadata(2, "arm64-v8a,armeabi-v7a", "https://updates.example.test/releases/2.apk", NOW.minusSeconds(5));
            ReleaseVerifier.verify(lowerManifestMinSdk, sign(keyPair, lowerManifestMinSdk), keyPair.getPublic(), policy(1, policyAbis(), policyHosts(), 27), NOW);
        });
        reject("duplicate/noncanonical fields", () -> ReleaseMetadata.parse(replace(payload, "channel=stable\n", "channel=stable\nchannel=stable\n")));
        require(SignedMetadataClient.bearerHeader(null) == null, "public endpoint unexpectedly received authorization");
        require("Bearer abc.DEF_123-~+/=".equals(SignedMetadataClient.bearerHeader("abc.DEF_123-~+/=")),
                "valid OAuth bearer token was not bounded and formatted correctly");
        reject("bearer header injection", () -> SignedMetadataClient.bearerHeader("token\r\nX-Injected: yes"));
        reject("empty bearer token", () -> SignedMetadataClient.bearerHeader(""));
        reject("oversized bearer token", () -> SignedMetadataClient.bearerHeader("x".repeat(4091)));

        Path trustFile = Path.of(args[0]);
        byte[] trustPem = Files.readAllBytes(trustFile);
        require(new String(trustPem, StandardCharsets.US_ASCII).contains("BEGIN PUBLIC KEY"), "metadata trust anchor is malformed");
        java.security.PublicKey trustKey;
        try (java.io.InputStream in = Files.newInputStream(trustFile)) {
            trustKey = UpdateTrustAnchor.load(in);
        }
        require("EC".equalsIgnoreCase(trustKey.getAlgorithm()), "existing v2 trust anchor did not load as an EC key");
        String keyDigest = hex(java.security.MessageDigest.getInstance("SHA-256").digest(trustKey.getEncoded()));
        require("7f6990b9ea36db367da071571a983c174dd1d9893346ca424d9805d03ddfb43b".equals(keyDigest),
                "checked-in metadata trust anchor does not match the existing v2 public key");
        System.out.println("Update core checks passed: signature acceptance; tamper, identity, replay, ABI, host, SDK and canonical-format rejection; v2 public-key fingerprint.");
    }

    private static byte[] metadata(long version, String abis, String url, Instant when) {
        return metadataFor(PACKAGE, version, when).replace("apkUrl=https://updates.example.test/releases/2.apk", "apkUrl=" + url)
                .replace("abis=arm64-v8a,armeabi-v7a", "abis=" + abis).getBytes(StandardCharsets.US_ASCII);
    }

    private static String metadataFor(String packageName, long version, Instant when) {
        return "schema=youtube-reforge-release-v1\n" +
                "channel=stable\n" +
                "packageName=" + packageName + "\n" +
                "versionName=20.40.45-r2\n" +
                "versionCode=" + version + "\n" +
                "minSdk=26\n" +
                "abis=arm64-v8a,armeabi-v7a\n" +
                "signingCertificateSha256=" + CERT + "\n" +
                "apkUrl=https://updates.example.test/releases/2.apk\n" +
                "apkSize=1024\n" +
                "apkSha256=" + HASH + "\n" +
                "publishedAt=" + when.toString() + "\n";
    }

    private static byte[] sign(KeyPair pair, byte[] payload) throws Exception {
        Signature signer = Signature.getInstance("SHA256withECDSA");
        signer.initSign(pair.getPrivate());
        signer.update(payload);
        return Base64.getEncoder().encode(signer.sign());
    }

    private static ReleaseVerifier.Policy policy(long installed, Set<String> abis, Set<String> hosts) {
        return policy(installed, abis, hosts, 35);
    }
    private static ReleaseVerifier.Policy policy(long installed, Set<String> abis, Set<String> hosts, int sdk) {
        return new ReleaseVerifier.Policy(PACKAGE, CERT, installed, sdk, abis, hosts);
    }
    private static Set<String> policyAbis() { return Collections.singleton("arm64-v8a"); }
    private static Set<String> policyHosts() { return Collections.singleton("updates.example.test"); }
    private interface Check { void run() throws Exception; }
    private static void reject(String name, Check check) throws Exception {
        try { check.run(); throw new AssertionError(name + " unexpectedly passed"); }
        catch (SecurityException | IllegalArgumentException expected) { }
    }
    private static void require(boolean value, String message) { if (!value) throw new AssertionError(message); }
    private static byte[] replace(byte[] input, String oldText, String newText) {
        return new String(input, StandardCharsets.US_ASCII).replace(oldText, newText).getBytes(StandardCharsets.US_ASCII);
    }
    private static String hex(byte[] bytes) {
        StringBuilder result = new StringBuilder(bytes.length * 2);
        for (byte value : bytes) result.append(String.format("%02x", value & 0xff));
        return result.toString();
    }
}
