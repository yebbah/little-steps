package app.littlesteps.shared.domain;

import java.nio.ByteBuffer;
import java.nio.charset.StandardCharsets;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.security.SecureRandom;
import java.util.UUID;

/**
 * UUID generation (AD-4): v7 for ordinary IDs (a 48-bit millisecond timestamp followed by random bits) and v5 for
 * IDs derived from a stable slug, as the demo seed does.
 */
public final class Uuids {

	private static final SecureRandom RANDOM = new SecureRandom();

	/** The fixed namespace of every {@link #named(String)} ID. Never change it: seeded IDs would change. */
	private static final UUID NAMESPACE = UUID.fromString("5f1e3b8a-9c2d-5e47-8a61-3d0b7f2c9e14");

	private Uuids() {
	}

	public static UUID v7() {
		long millis = System.currentTimeMillis();
		long msb = (millis << 16) | 0x7000L | (RANDOM.nextLong() & 0x0FFFL);
		long lsb = (RANDOM.nextLong() & 0x3FFFFFFFFFFFFFFFL) | 0x8000000000000000L;
		return new UUID(msb, lsb);
	}

	/** A name-based UUIDv5 (RFC 9562, SHA-1) of {@code slug} in this application's namespace: the same slug, the same ID. */
	public static UUID named(String slug) {
		return v5(NAMESPACE, slug);
	}

	/** RFC 9562 section 5.5: SHA-1 of the namespace bytes followed by the name's UTF-8 bytes. */
	static UUID v5(UUID namespace, String name) {
		if (namespace == null || name == null) {
			throw new IllegalArgumentException("A UUIDv5 needs a namespace and a name");
		}
		try {
			MessageDigest sha1 = MessageDigest.getInstance("SHA-1");
			sha1.update(ByteBuffer.allocate(16).putLong(namespace.getMostSignificantBits()).putLong(namespace.getLeastSignificantBits()).array());
			byte[] hash = sha1.digest(name.getBytes(StandardCharsets.UTF_8));
			hash[6] = (byte) ((hash[6] & 0x0F) | 0x50);
			hash[8] = (byte) ((hash[8] & 0x3F) | 0x80);
			ByteBuffer buffer = ByteBuffer.wrap(hash);
			return new UUID(buffer.getLong(), buffer.getLong());
		}
		catch (NoSuchAlgorithmException ex) {
			throw new IllegalStateException("SHA-1 is required by every Java platform", ex);
		}
	}

}
