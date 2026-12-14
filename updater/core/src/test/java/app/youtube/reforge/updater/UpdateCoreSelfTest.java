package app.youtube.reforge.updater;

import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.nio.file.Path;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.Signature;
import java.time.Instant;
import java.time.Clock;
import java.time.ZoneOffset;
import java.net.URI;
import java.io.IOException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Base64;
import java.util.Collections;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Queue;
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
        reject("release claims a false pre-Android 9 minimum", () -> {
            byte[] oldMinSdk = replace(payload, "minSdk=28", "minSdk=27");
            ReleaseVerifier.verify(oldMinSdk, sign(keyPair, oldMinSdk), keyPair.getPublic(), policy, NOW);
        });
        reject("duplicate/noncanonical fields", () -> ReleaseMetadata.parse(replace(payload, "channel=stable\n", "channel=stable\nchannel=stable\n")));
        require(SignedMetadataClient.bearerHeader(null) == null, "public endpoint unexpectedly received authorization");
        require("Bearer abc.DEF_123-~+/=".equals(SignedMetadataClient.bearerHeader("abc.DEF_123-~+/=")),
                "valid OAuth bearer token was not bounded and formatted correctly");
        reject("bearer header injection", () -> SignedMetadataClient.bearerHeader("token\r\nX-Injected: yes"));
        reject("empty bearer token", () -> SignedMetadataClient.bearerHeader(""));
        reject("oversized bearer token", () -> SignedMetadataClient.bearerHeader("x".repeat(4091)));

        java.net.URI privateAsset = java.net.URI.create(
                "https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/assets/12345");
        require(GitHubPrivateReleasePolicy.isPrivateReleaseAssetEndpoint(privateAsset),
                "pinned private GitHub Release asset endpoint was rejected");
        java.net.URI assetCdn = GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "https://release-assets.githubusercontent.com/github-production-release-asset/opaque?sig=short-lived");
        require("release-assets.githubusercontent.com".equals(assetCdn.getHost()),
                "approved GitHub release asset CDN was not preserved");
        reject("wrong private asset repository", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(
                java.net.URI.create("https://api.github.com/repos/other/repo/releases/assets/123"),
                "https://release-assets.githubusercontent.com/a?sig=x"));
        reject("lookalike release CDN", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "https://release-assets.githubusercontent.com.evil.test/a?sig=x"));
        reject("insecure release CDN", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "http://release-assets.githubusercontent.com/a?sig=x"));
        reject("release CDN user info", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "https://attacker@release-assets.githubusercontent.com/a?sig=x"));
        reject("release CDN nonstandard port", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "https://release-assets.githubusercontent.com:444/a?sig=x"));
        reject("release CDN fragment", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(privateAsset,
                "https://release-assets.githubusercontent.com/a?sig=x#fragment"));
        reject("GitHub asset endpoint query", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(
                java.net.URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/assets/123?download=1"),
                "https://release-assets.githubusercontent.com/a?sig=x"));
        reject("GitHub asset endpoint id overflow", () -> GitHubPrivateReleasePolicy.validateAssetRedirect(
                java.net.URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/assets/9223372036854775808"),
                "https://release-assets.githubusercontent.com/a?sig=x"));

        testGitHubDeviceFlow();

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
        System.out.println("Update core checks passed: signature acceptance; tamper, identity, replay, ABI, host, SDK, canonical-format, GitHub redirect confinement, ephemeral device-flow auth and repository scoping; v2 public-key fingerprint.");
    }

    private static void testGitHubDeviceFlow() throws Exception {
        String clientId = "Iv23TestClient123456";
        // Verified private delivery repository ID; this self-test performs no network request.
        long repositoryId = 1494841928L;
        Queue<GitHubDeviceFlowClient.Response> responses = new ArrayDeque<>();
        responses.add(json(200, "{\"device_code\":\"" + "d".repeat(40)
                + "\",\"user_code\":\"WDJB-MJHT\",\"verification_uri\":\"https://github.com/login/device\",\"expires_in\":900,\"interval\":5}"));
        responses.add(json(200, "{\"error\":\"authorization_pending\"}"));
        responses.add(json(200, "{\"error\":\"slow_down\"}"));
        String token = "ghu_" + "a".repeat(32);
        responses.add(json(200, "{\"access_token\":\"" + token
                + "\",\"token_type\":\"bearer\",\"expires_in\":28800,\"refresh_token\":\"ghr_ignored\"}"));
        List<URI> endpoints = new ArrayList<>();
        List<Map<String, String>> forms = new ArrayList<>();
        GitHubDeviceFlowClient client = new GitHubDeviceFlowClient(clientId, repositoryId, (endpoint, form) -> {
            endpoints.add(endpoint);
            forms.add(new LinkedHashMap<>(form));
            GitHubDeviceFlowClient.Response response = responses.poll();
            if (response == null) throw new AssertionError("device flow made an unexpected HTTP request");
            return response;
        });

        GitHubDeviceFlowClient.Challenge challenge = client.begin(NOW);
        require("WDJB-MJHT".equals(challenge.getUserCode()), "device flow did not expose the verification code");
        require(URI.create("https://github.com/login/device").equals(challenge.getVerificationUri()),
                "device flow did not pin GitHub's verification origin");
        require(forms.get(0).equals(Collections.singletonMap("client_id", clientId)),
                "device flow requested an unexpected scope or offline access");
        require(client.poll(challenge, NOW.plusSeconds(4)).getState() == GitHubDeviceFlowClient.State.PENDING
                        && endpoints.size() == 1,
                "device flow polled before GitHub's initial interval");
        GitHubDeviceFlowClient.PollResult pending = client.poll(challenge, NOW.plusSeconds(5));
        require(pending.getState() == GitHubDeviceFlowClient.State.PENDING && pending.getWaitSeconds() == 5,
                "authorization_pending did not retain GitHub's polling interval");
        GitHubDeviceFlowClient.PollResult slowed = client.poll(challenge, NOW.plusSeconds(10));
        require(slowed.getState() == GitHubDeviceFlowClient.State.PENDING && slowed.getWaitSeconds() == 10
                        && challenge.getPollIntervalSeconds() == 10,
                "slow_down did not add five seconds to the polling interval");
        require(client.poll(challenge, NOW.plusSeconds(19)).getState() == GitHubDeviceFlowClient.State.PENDING
                        && endpoints.size() == 3,
                "device flow polled before the slow_down interval elapsed");
        GitHubDeviceFlowClient.PollResult authorized = client.poll(challenge, NOW.plusSeconds(20));
        require(authorized.getState() == GitHubDeviceFlowClient.State.AUTHORIZED
                        && endpoints.size() == 4 && responses.isEmpty(),
                "device flow did not finish with the expected short-lived authorization");
        Map<String, String> tokenForm = forms.get(1);
        require(repositoryId == Long.parseLong(tokenForm.get("repository_id"))
                        && "urn:ietf:params:oauth:grant-type:device_code".equals(tokenForm.get("grant_type")),
                "device-flow token exchange was not restricted to the pinned repository");
        require(endpoints.stream().allMatch(uri -> uri.getHost().equals("github.com")),
                "device-flow transport used an unapproved host");

        GitHubDeviceFlowClient.Authorization authorization = authorized.getAuthorization();
        HttpsAuthorizationProvider provider = authorization.provider(Clock.fixed(NOW.plusSeconds(20), ZoneOffset.UTC));
        URI privateAsset = URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/assets/12345");
        require(token.equals(provider.bearerToken(privateAsset)), "short-lived token was not restricted to the private asset endpoint");
        URI latestRelease = URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/latest");
        require(token.equals(provider.bearerToken(latestRelease)), "short-lived token was not available for the pinned latest-release lookup");
        URI publicSourceAsset = URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge/releases/assets/12345");
        require(GitHubPrivateReleasePolicy.isPublicSourceRepositoryEndpoint(publicSourceAsset)
                        && provider.bearerToken(publicSourceAsset) == null,
                "private release token was sent to the public source repository");
        require(provider.bearerToken(URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge-Private-Releases/releases/tags/v1")) == null
                        && provider.bearerToken(URI.create("https://api.github.com/repos/SkyBotsDeveloper/YouTube-ReForge/contents/README.md")) == null
                        && provider.bearerToken(URI.create("https://release-assets.githubusercontent.com/a?sig=x")) == null,
                "private GitHub token escaped the release discovery/asset API routes");
        require(!authorization.toString().contains(token), "authorization string representation disclosed its token");
        try {
            authorization.provider(Clock.fixed(NOW.plusSeconds(28820), ZoneOffset.UTC)).bearerToken(privateAsset);
            throw new AssertionError("expired device-flow token was accepted");
        } catch (IOException expected) { }

        GitHubDeviceFlowClient foreignClient = new GitHubDeviceFlowClient(clientId, repositoryId + 1,
                (endpoint, form) -> { throw new AssertionError("foreign repository challenge reached transport"); });
        reject("cross-repository device challenge", () -> foreignClient.poll(challenge, NOW.plusSeconds(21)));

        Queue<GitHubDeviceFlowClient.Response> malformed = new ArrayDeque<>();
        malformed.add(json(200, "{\"device_code\":\"" + "d".repeat(40)
                + "\",\"user_code\":\"WDJB-MJHT\",\"verification_uri\":\"https://attacker.example/login\",\"expires_in\":900,\"interval\":5}"));
        GitHubDeviceFlowClient badUriClient = new GitHubDeviceFlowClient(clientId, repositoryId,
                (endpoint, form) -> malformed.remove());
        rejectIOException("untrusted device verification URI", () -> badUriClient.begin(NOW));
    }

    private static GitHubDeviceFlowClient.Response json(int status, String body) {
        return new GitHubDeviceFlowClient.Response(status, body.getBytes(StandardCharsets.UTF_8));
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
                "minSdk=28\n" +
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
    private static void rejectIOException(String name, Check check) throws Exception {
        try { check.run(); throw new AssertionError(name + " unexpectedly passed"); }
        catch (IOException expected) { }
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

