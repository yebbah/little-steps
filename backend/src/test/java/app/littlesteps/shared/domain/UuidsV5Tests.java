package app.littlesteps.shared.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.UUID;

import org.junit.jupiter.api.Test;

class UuidsV5Tests {

	private static final UUID DNS = UUID.fromString("6ba7b810-9dad-11d1-80b4-00c04fd430c8");

	@Test
	void matchesTheRfcVector() {
		assertThat(Uuids.v5(DNS, "www.example.com")).hasToString("2ed6657d-e927-568b-95e1-2665a8aea6a2");
	}

	@Test
	void aNullNameOrNamespaceIsAClearError() {
		assertThatThrownBy(() -> Uuids.named(null)).isInstanceOf(IllegalArgumentException.class)
			.hasMessageContaining("namespace and a name");
		assertThatThrownBy(() -> Uuids.v5(null, "x")).isInstanceOf(IllegalArgumentException.class);
	}

}
