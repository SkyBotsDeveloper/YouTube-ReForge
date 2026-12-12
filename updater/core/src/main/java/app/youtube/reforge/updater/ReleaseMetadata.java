package app.youtube.reforge.updater;

import java.net.URI;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.regex.Pattern;

/** Strict parser for the byte-for-byte signed ReForge release manifest. */
public final class ReleaseMetadata {
    private static final List<String> KEYS = Collections.unmodifiableList(Arrays.asList(
            "schema", "channel", "packageName", "versionName", "versionCode", "minSdk",
            "abis", "signingCertificateSha256", "apkUrl", "apkSize", "apkSha256", "publishedAt"));
    private static final Pattern TOKEN = Pattern.compile("[A-Za-z0-9._+-]{1,96}");
    private static final Pattern HASH = Pattern.compile("[0-9a-fA-F]{64}");
    private static final Pattern ABI = Pattern.compile("(arm64-v8a|armeabi-v7a|x86|x86_64)");

    private final String channel;
    private final String packageName;
    private final String versionName;
    private final long versionCode;
    private final int minSdk;
    private final List<String> abis;
    private final String signingCertificateSha256;
    private final URI apkUri;
    private final long apkSize;
    private final String apkSha256;
    private final Instant publishedAt;
    private final byte[] signedBytes;

    private ReleaseMetadata(String[] values, byte[] signedBytes) {
        this.channel = values[1];
        this.packageName = values[2];
        this.versionName = values[3];
        this.versionCode = Long.parseLong(values[4]);
        this.minSdk = Integer.parseInt(values[5]);
        this.abis = Collections.unmodifiableList(new ArrayList<>(Arrays.asList(values[6].split(","))));
        this.signingCertificateSha256 = values[7].toLowerCase(java.util.Locale.ROOT);
        this.apkUri = URI.create(values[8]);
        this.apkSize = Long.parseLong(values[9]);
        this.apkSha256 = values[10].toLowerCase(java.util.Locale.ROOT);
        this.publishedAt = Instant.parse(values[11]);
        this.signedBytes = signedBytes.clone();
    }

    public static ReleaseMetadata parse(byte[] bytes) {
        if (bytes == null || bytes.length == 0 || bytes.length > 32768) {
            throw new IllegalArgumentException("Metadata length is outside the allowed range.");
        }
        for (byte value : bytes) {
            int ch = value & 0xff;
            if (ch == '\r' || ch == 0 || (ch != '\n' && (ch < 0x20 || ch > 0x7e))) {
                throw new IllegalArgumentException("Metadata must contain canonical printable ASCII with LF line endings.");
            }
        }
        if (bytes[bytes.length - 1] != '\n') {
            throw new IllegalArgumentException("Metadata must end with one LF newline.");
        }
        String text = new String(bytes, StandardCharsets.US_ASCII);
        String[] lines = text.substring(0, text.length() - 1).split("\n", -1);
        if (lines.length != KEYS.size()) {
            throw new IllegalArgumentException("Metadata has missing, extra, or duplicate fields.");
        }
        String[] values = new String[KEYS.size()];
        for (int i = 0; i < lines.length; i++) {
            int equals = lines[i].indexOf('=');
            if (equals <= 0 || !KEYS.get(i).equals(lines[i].substring(0, equals))) {
                throw new IllegalArgumentException("Metadata fields are not in the required canonical order.");
            }
            values[i] = lines[i].substring(equals + 1);
            if (values[i].isEmpty()) throw new IllegalArgumentException("Metadata contains an empty field.");
        }
        if (!"youtube-reforge-release-v1".equals(values[0])) throw new IllegalArgumentException("Unsupported metadata schema.");
        if (!"stable".equals(values[1])) throw new IllegalArgumentException("Only the stable channel is accepted.");
        if (!values[2].matches("[A-Za-z][A-Za-z0-9_]*(\\.[A-Za-z][A-Za-z0-9_]*){1,5}")) {
            throw new IllegalArgumentException("Invalid Android package name.");
        }
        if (!TOKEN.matcher(values[3]).matches()) throw new IllegalArgumentException("Invalid version name.");
        parseLong(values[4], 1, Long.MAX_VALUE, "versionCode");
        parseLong(values[5], 1, 1000, "minSdk");
        String[] abis = values[6].split(",", -1);
        if (abis.length == 0 || abis.length > 4) throw new IllegalArgumentException("Invalid ABI list.");
        String previous = "";
        for (String abi : abis) {
            if (!ABI.matcher(abi).matches() || abi.compareTo(previous) <= 0) {
                throw new IllegalArgumentException("ABI list must be known, unique, and sorted.");
            }
            previous = abi;
        }
        if (!HASH.matcher(values[7]).matches() || !HASH.matcher(values[10]).matches()) {
            throw new IllegalArgumentException("Certificate and APK digests must be SHA-256 hex strings.");
        }
        URI url;
        try { url = URI.create(values[8]); }
        catch (RuntimeException ex) { throw new IllegalArgumentException("Invalid APK URL.", ex); }
        if (!"https".equalsIgnoreCase(url.getScheme()) || url.getHost() == null || url.getUserInfo() != null || url.getFragment() != null) {
            throw new IllegalArgumentException("APK URL must be HTTPS without user info or fragment.");
        }
        parseLong(values[9], 1, 512L * 1024 * 1024, "apkSize");
        try { Instant.parse(values[11]); }
        catch (RuntimeException ex) { throw new IllegalArgumentException("Invalid publication timestamp.", ex); }
        return new ReleaseMetadata(values, bytes);
    }

    private static long parseLong(String text, long min, long max, String name) {
        if (!text.matches("0|[1-9][0-9]{0,18}")) throw new IllegalArgumentException("Invalid " + name + ".");
        try {
            long value = Long.parseLong(text);
            if (value < min || value > max) throw new IllegalArgumentException(name + " is out of range.");
            return value;
        } catch (NumberFormatException ex) {
            throw new IllegalArgumentException(name + " is out of range.", ex);
        }
    }

    public String getChannel() { return channel; }
    public String getPackageName() { return packageName; }
    public String getVersionName() { return versionName; }
    public long getVersionCode() { return versionCode; }
    public int getMinSdk() { return minSdk; }
    public List<String> getAbis() { return abis; }
    public String getSigningCertificateSha256() { return signingCertificateSha256; }
    public URI getApkUri() { return apkUri; }
    public long getApkSize() { return apkSize; }
    public String getApkSha256() { return apkSha256; }
    public Instant getPublishedAt() { return publishedAt; }
    public byte[] getSignedBytes() { return signedBytes.clone(); }
}

