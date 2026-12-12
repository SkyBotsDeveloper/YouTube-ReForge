package app.youtube.reforge.updater;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.net.URI;
import java.net.URLEncoder;
import java.net.URL;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.time.Clock;
import java.time.Duration;
import java.time.Instant;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.regex.Pattern;

/** User-authorized GitHub App device flow; tokens and device codes stay in memory only. */
public final class GitHubDeviceFlowClient {
    private static final URI DEVICE_CODE_ENDPOINT = URI.create("https://github.com/login/device/code");
    private static final URI ACCESS_TOKEN_ENDPOINT = URI.create("https://github.com/login/oauth/access_token");
    private static final URI VERIFICATION_URI = URI.create("https://github.com/login/device");
    private static final String DEVICE_GRANT = "urn:ietf:params:oauth:grant-type:device_code";
    private static final Pattern CLIENT_ID = Pattern.compile("[A-Za-z0-9_.-]{8,128}");
    private static final Pattern DEVICE_CODE = Pattern.compile("[A-Za-z0-9_-]{32,128}");
    private static final Pattern USER_CODE = Pattern.compile("[A-Z0-9]{4}-[A-Z0-9]{4}");
    private static final Pattern GITHUB_APP_TOKEN = Pattern.compile("ghu_[A-Za-z0-9_]{20,4000}");
    private static final int MAX_RESPONSE_BYTES = 8192;

    private final String clientId;
    private final long repositoryId;
    private final Transport transport;

    public GitHubDeviceFlowClient(String clientId, long repositoryId) {
        this(clientId, repositoryId, GitHubDeviceFlowClient::postHttps);
    }

    GitHubDeviceFlowClient(String clientId, long repositoryId, Transport transport) {
        if (clientId == null || !CLIENT_ID.matcher(clientId).matches()) {
            throw new IllegalArgumentException("A valid public GitHub App client ID is required.");
        }
        if (repositoryId <= 0) throw new IllegalArgumentException("A positive private repository ID is required.");
        if (transport == null) throw new IllegalArgumentException("Transport must not be null.");
        this.clientId = clientId;
        this.repositoryId = repositoryId;
        this.transport = transport;
    }

    /** Starts a flow without requesting offline_access or a refresh token. */
    public Challenge begin(Instant now) throws IOException {
        if (now == null) throw new IllegalArgumentException("Current time must not be null.");
        Map<String, String> form = new LinkedHashMap<>();
        form.put("client_id", clientId);
        Map<String, JsonValue> values = responseValues(transport.post(DEVICE_CODE_ENDPOINT, form));
        String deviceCode = string(values, "device_code");
        String userCode = string(values, "user_code");
        URI verificationUri = parseUri(string(values, "verification_uri"));
        long expiresIn = integer(values, "expires_in");
        long interval = integer(values, "interval");
        if (!DEVICE_CODE.matcher(deviceCode).matches() || !USER_CODE.matcher(userCode).matches()
                || !VERIFICATION_URI.equals(verificationUri) || expiresIn < 60 || expiresIn > 1800
                || interval < 1 || interval > 60) {
            throw new IOException("GitHub returned invalid device authorization parameters.");
        }
        return new Challenge(clientId, repositoryId, deviceCode, userCode, verificationUri,
                now.plusSeconds(expiresIn), Math.toIntExact(interval), now.plusSeconds(interval));
    }

    /** Polls no faster than the interval GitHub supplied (including slow_down increases). */
    public PollResult poll(Challenge challenge, Instant now) throws IOException {
        if (challenge == null || now == null) throw new IllegalArgumentException("Challenge and current time are required.");
        if (!clientId.equals(challenge.clientId) || repositoryId != challenge.repositoryId) {
            throw new SecurityException("Device challenge belongs to a different GitHub app or repository.");
        }
        if (challenge.finished) throw new IllegalStateException("Device challenge has already completed.");
        if (!challenge.expiresAt.isAfter(now)) {
            challenge.finished = true;
            return new PollResult(State.EXPIRED, 0, null);
        }
        if (now.isBefore(challenge.nextPollAt)) {
            long wait = Math.max(1, Duration.between(now, challenge.nextPollAt).getSeconds());
            return new PollResult(State.PENDING, wait, null);
        }

        Map<String, String> form = new LinkedHashMap<>();
        form.put("client_id", clientId);
        form.put("device_code", challenge.deviceCode);
        form.put("grant_type", DEVICE_GRANT);
        form.put("repository_id", Long.toString(repositoryId));
        Map<String, JsonValue> values = responseValues(transport.post(ACCESS_TOKEN_ENDPOINT, form));
        String error = optionalString(values, "error");
        if ("authorization_pending".equals(error)) return pending(challenge, now);
        if ("slow_down".equals(error)) {
            challenge.intervalSeconds = Math.min(300, challenge.intervalSeconds + 5);
            return pending(challenge, now);
        }
        if ("access_denied".equals(error)) {
            challenge.finished = true;
            return new PollResult(State.DENIED, 0, null);
        }
        if ("expired_token".equals(error) || "token_expired".equals(error)) {
            challenge.finished = true;
            return new PollResult(State.EXPIRED, 0, null);
        }
        if (error != null) {
            challenge.finished = true;
            return new PollResult(State.FAILED, 0, null);
        }

        String accessToken = string(values, "access_token");
        String tokenType = string(values, "token_type");
        long expiresIn = integer(values, "expires_in");
        if (!GITHUB_APP_TOKEN.matcher(accessToken).matches() || !"bearer".equalsIgnoreCase(tokenType)
                || expiresIn < 60 || expiresIn > 86400) {
            challenge.finished = true;
            return new PollResult(State.FAILED, 0, null);
        }
        challenge.finished = true;
        // Any refresh_token field is intentionally ignored and never persisted or returned.
        return new PollResult(State.AUTHORIZED, 0, new Authorization(accessToken, now.plusSeconds(expiresIn)));
    }

    private static PollResult pending(Challenge challenge, Instant now) {
        challenge.nextPollAt = now.plusSeconds(challenge.intervalSeconds);
        return new PollResult(State.PENDING, challenge.intervalSeconds, null);
    }

    private static Map<String, JsonValue> responseValues(Response response) throws IOException {
        if (response == null || response.statusCode != 200 || response.body.length > MAX_RESPONSE_BYTES) {
            throw new IOException("GitHub authentication endpoint returned an invalid response.");
        }
        return FlatJson.parse(decodeUtf8(response.body));
    }

    private static String decodeUtf8(byte[] bytes) throws IOException {
        try {
            return StandardCharsets.UTF_8.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT).decode(ByteBuffer.wrap(bytes)).toString();
        } catch (CharacterCodingException ex) {
            throw new IOException("GitHub authentication response was not valid UTF-8.", ex);
        }
    }

    private static String string(Map<String, JsonValue> values, String name) throws IOException {
        JsonValue value = values.get(name);
        if (value == null || !value.stringValue || value.value.isEmpty()) {
            throw new IOException("GitHub authentication response omitted a required value.");
        }
        return value.value;
    }

    private static String optionalString(Map<String, JsonValue> values, String name) throws IOException {
        JsonValue value = values.get(name);
        if (value == null) return null;
        if (!value.stringValue) throw new IOException("GitHub authentication response contained an invalid error field.");
        return value.value;
    }

    private static long integer(Map<String, JsonValue> values, String name) throws IOException {
        JsonValue value = values.get(name);
        if (value == null || value.stringValue || !value.value.matches("[0-9]{1,9}")) {
            throw new IOException("GitHub authentication response contained an invalid numeric value.");
        }
        try { return Long.parseLong(value.value); }
        catch (NumberFormatException ex) { throw new IOException("GitHub authentication numeric value is out of range.", ex); }
    }

    private static URI parseUri(String value) throws IOException {
        try { return URI.create(value); }
        catch (RuntimeException ex) { throw new IOException("GitHub verification URI is invalid.", ex); }
    }

    private static Response postHttps(URI endpoint, Map<String, String> form) throws IOException {
        if (!DEVICE_CODE_ENDPOINT.equals(endpoint) && !ACCESS_TOKEN_ENDPOINT.equals(endpoint)) {
            throw new SecurityException("GitHub OAuth endpoint is not allowlisted.");
        }
        javax.net.ssl.HttpsURLConnection connection = null;
        try {
            connection = (javax.net.ssl.HttpsURLConnection) new URL(endpoint.toASCIIString()).openConnection();
            connection.setInstanceFollowRedirects(false);
            connection.setConnectTimeout(15000);
            connection.setReadTimeout(20000);
            connection.setRequestMethod("POST");
            connection.setDoOutput(true);
            connection.setRequestProperty("Accept", "application/json");
            connection.setRequestProperty("Content-Type", "application/x-www-form-urlencoded; charset=UTF-8");
            connection.setRequestProperty("Cache-Control", "no-store");
            connection.setRequestProperty("User-Agent", "YouTube-ReForge-Updater/1");
            byte[] request = encodeForm(form).getBytes(StandardCharsets.UTF_8);
            connection.setFixedLengthStreamingMode(request.length);
            try (OutputStream output = connection.getOutputStream()) { output.write(request); }
            int status = connection.getResponseCode();
            InputStream stream = status >= 200 && status < 300 ? connection.getInputStream() : connection.getErrorStream();
            byte[] body = readBounded(stream);
            return new Response(status, body);
        } finally {
            if (connection != null) connection.disconnect();
        }
    }

    private static byte[] readBounded(InputStream input) throws IOException {
        if (input == null) return new byte[0];
        try (InputStream in = input; ByteArrayOutputStream output = new ByteArrayOutputStream()) {
            byte[] buffer = new byte[1024];
            int count;
            while ((count = in.read(buffer)) != -1) {
                if (output.size() + count > MAX_RESPONSE_BYTES) throw new IOException("GitHub authentication response is too large.");
                output.write(buffer, 0, count);
            }
            return output.toByteArray();
        }
    }

    private static String encodeForm(Map<String, String> form) {
        StringBuilder encoded = new StringBuilder();
        for (Map.Entry<String, String> entry : form.entrySet()) {
            if (encoded.length() > 0) encoded.append('&');
            encoded.append(URLEncoder.encode(entry.getKey(), StandardCharsets.UTF_8));
            encoded.append('=');
            encoded.append(URLEncoder.encode(entry.getValue(), StandardCharsets.UTF_8));
        }
        return encoded.toString();
    }

    public enum State { PENDING, AUTHORIZED, DENIED, EXPIRED, FAILED }

    @FunctionalInterface
    interface Transport {
        Response post(URI endpoint, Map<String, String> form) throws IOException;
    }

    static final class Response {
        private final int statusCode;
        private final byte[] body;
        Response(int statusCode, byte[] body) {
            this.statusCode = statusCode;
            this.body = body == null ? new byte[0] : body.clone();
        }
    }

    public static final class Challenge {
        private final String clientId;
        private final long repositoryId;
        private final String deviceCode;
        private final String userCode;
        private final URI verificationUri;
        private final Instant expiresAt;
        private int intervalSeconds;
        private Instant nextPollAt;
        private boolean finished;

        private Challenge(String clientId, long repositoryId, String deviceCode, String userCode,
                          URI verificationUri, Instant expiresAt, int intervalSeconds, Instant nextPollAt) {
            this.clientId = clientId;
            this.repositoryId = repositoryId;
            this.deviceCode = deviceCode;
            this.userCode = userCode;
            this.verificationUri = verificationUri;
            this.expiresAt = expiresAt;
            this.intervalSeconds = intervalSeconds;
            this.nextPollAt = nextPollAt;
        }

        public String getUserCode() { return userCode; }
        public URI getVerificationUri() { return verificationUri; }
        public Instant getExpiresAt() { return expiresAt; }
        public int getPollIntervalSeconds() { return intervalSeconds; }
        @Override public String toString() { return "GitHubDeviceChallenge{verificationUri=" + verificationUri + ", expiresAt=" + expiresAt + "}"; }
    }

    public static final class PollResult {
        private final State state;
        private final long waitSeconds;
        private final Authorization authorization;
        private PollResult(State state, long waitSeconds, Authorization authorization) {
            this.state = state;
            this.waitSeconds = waitSeconds;
            this.authorization = authorization;
        }
        public State getState() { return state; }
        public long getWaitSeconds() { return waitSeconds; }
        public Authorization getAuthorization() { return authorization; }
    }

    public static final class Authorization {
        private final String accessToken;
        private final Instant expiresAt;
        private Authorization(String accessToken, Instant expiresAt) {
            this.accessToken = accessToken;
            this.expiresAt = expiresAt;
        }
        public Instant getExpiresAt() { return expiresAt; }
        public HttpsAuthorizationProvider provider(Clock clock) {
            if (clock == null) throw new IllegalArgumentException("Clock must not be null.");
            return endpoint -> {
                if (!GitHubPrivateReleasePolicy.isAuthenticatedPrivateReleaseEndpoint(endpoint)) return null;
                if (!expiresAt.isAfter(clock.instant())) throw new IOException("GitHub access token expired; authorize again.");
                return accessToken;
            };
        }
        @Override public String toString() { return "GitHubAuthorization{expiresAt=" + expiresAt + ", accessToken=<redacted>}"; }
    }

    private static final class JsonValue {
        private final String value;
        private final boolean stringValue;
        private JsonValue(String value, boolean stringValue) { this.value = value; this.stringValue = stringValue; }
    }

    /** A bounded parser for GitHub's flat device-flow JSON objects; nested values fail closed. */
    private static final class FlatJson {
        private final String input;
        private int offset;
        private FlatJson(String input) { this.input = input; }

        static Map<String, JsonValue> parse(String input) throws IOException {
            FlatJson parser = new FlatJson(input);
            Map<String, JsonValue> result = parser.parseObject();
            parser.whitespace();
            if (parser.offset != input.length()) throw new IOException("GitHub authentication response had trailing JSON data.");
            return Collections.unmodifiableMap(result);
        }

        private Map<String, JsonValue> parseObject() throws IOException {
            expect('{');
            Map<String, JsonValue> values = new LinkedHashMap<>();
            whitespace();
            if (take('}')) return values;
            while (true) {
                whitespace();
                String key = parseString();
                whitespace();
                expect(':');
                whitespace();
                JsonValue value = parseValue();
                if (values.putIfAbsent(key, value) != null) throw new IOException("GitHub authentication response had duplicate fields.");
                whitespace();
                if (take('}')) return values;
                expect(',');
            }
        }

        private JsonValue parseValue() throws IOException {
            if (peek('"')) return new JsonValue(parseString(), true);
            if (offset >= input.length()) throw new IOException("GitHub authentication response ended unexpectedly.");
            char first = input.charAt(offset);
            if (first == '-' || (first >= '0' && first <= '9')) return new JsonValue(parseNumber(), false);
            for (String literal : new String[]{"true", "false", "null"}) {
                if (input.startsWith(literal, offset)) { offset += literal.length(); return new JsonValue(literal, false); }
            }
            throw new IOException("GitHub authentication response contains an unsupported JSON value.");
        }

        private String parseNumber() throws IOException {
            int start = offset;
            while (offset < input.length() && "-+0123456789.eE".indexOf(input.charAt(offset)) >= 0) offset++;
            String value = input.substring(start, offset);
            if (!value.matches("-?(0|[1-9][0-9]*)(\\.[0-9]+)?([eE][+-]?[0-9]+)?")) {
                throw new IOException("GitHub authentication response contains an invalid JSON number.");
            }
            return value;
        }

        private String parseString() throws IOException {
            expect('"');
            StringBuilder value = new StringBuilder();
            while (offset < input.length()) {
                char current = input.charAt(offset++);
                if (current == '"') return value.toString();
                if (current < 0x20) throw new IOException("GitHub authentication response contains a control character.");
                if (current != '\\') { value.append(current); continue; }
                if (offset >= input.length()) throw new IOException("GitHub authentication JSON escape is incomplete.");
                char escaped = input.charAt(offset++);
                switch (escaped) {
                    case '"': value.append('"'); break;
                    case '\\': value.append('\\'); break;
                    case '/': value.append('/'); break;
                    case 'b': value.append('\b'); break;
                    case 'f': value.append('\f'); break;
                    case 'n': value.append('\n'); break;
                    case 'r': value.append('\r'); break;
                    case 't': value.append('\t'); break;
                    case 'u': value.append(parseUnicodeEscape()); break;
                    default: throw new IOException("GitHub authentication response has an invalid JSON escape.");
                }
            }
            throw new IOException("GitHub authentication JSON string is unterminated.");
        }

        private char parseUnicodeEscape() throws IOException {
            if (offset + 4 > input.length()) throw new IOException("GitHub authentication Unicode escape is incomplete.");
            String hex = input.substring(offset, offset + 4);
            if (!hex.matches("[0-9A-Fa-f]{4}")) throw new IOException("GitHub authentication Unicode escape is invalid.");
            offset += 4;
            return (char) Integer.parseInt(hex, 16);
        }

        private void expect(char expected) throws IOException {
            whitespace();
            if (!take(expected)) throw new IOException("GitHub authentication response is not a flat JSON object.");
        }
        private boolean peek(char value) { return offset < input.length() && input.charAt(offset) == value; }
        private boolean take(char value) {
            if (!peek(value)) return false;
            offset++;
            return true;
        }
        private void whitespace() {
            while (offset < input.length() && " \t\r\n".indexOf(input.charAt(offset)) >= 0) offset++;
        }
    }
}
