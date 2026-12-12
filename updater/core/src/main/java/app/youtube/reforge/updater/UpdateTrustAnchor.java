package app.youtube.reforge.updater;

import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.security.KeyFactory;
import java.security.PublicKey;
import java.security.spec.X509EncodedKeySpec;
import java.util.Base64;

/** Loads the checked-in public P-256 update key. The matching private key is never part of the app. */
public final class UpdateTrustAnchor {
    private UpdateTrustAnchor() { }

    public static PublicKey load(InputStream input) throws Exception {
        if (input == null) throw new IOException("Update trust anchor is missing.");
        ByteArrayOutputStream buffer = new ByteArrayOutputStream();
        byte[] chunk = new byte[1024];
        int count;
        while ((count = input.read(chunk)) != -1) {
            if (buffer.size() + count > 4096) throw new IOException("Update trust anchor exceeds its size limit.");
            buffer.write(chunk, 0, count);
        }
        String pem = new String(buffer.toByteArray(), StandardCharsets.US_ASCII).trim();
        if (!pem.startsWith("-----BEGIN PUBLIC KEY-----") || !pem.endsWith("-----END PUBLIC KEY-----")) {
            throw new IOException("Update trust anchor is not a SubjectPublicKeyInfo PEM.");
        }
        String base64 = pem.substring("-----BEGIN PUBLIC KEY-----".length(), pem.length() - "-----END PUBLIC KEY-----".length())
                .replaceAll("\\s", "");
        byte[] der = Base64.getDecoder().decode(base64);
        PublicKey key = KeyFactory.getInstance("EC").generatePublic(new X509EncodedKeySpec(der));
        if (!"EC".equalsIgnoreCase(key.getAlgorithm())) throw new IOException("Update trust anchor is not an EC key.");
        return key;
    }
}

