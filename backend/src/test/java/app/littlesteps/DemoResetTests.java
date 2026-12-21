package app.littlesteps;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import java.util.List;

import javax.sql.DataSource;

import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.WebApplicationType;
import org.springframework.boot.builder.SpringApplicationBuilder;
import org.springframework.jdbc.core.JdbcTemplate;

/**
 * Story 25.5: {@code littlesteps.demo.reset=true} on the real application. It seeds, runs without a web server and
 * stops; without the demo flag the start fails and changes nothing.
 */
class DemoResetTests extends IntegrationTest {

	@Value("${spring.datasource.url}")
	private String url;

	@Value("${spring.datasource.username}")
	private String username;

	@Value("${spring.datasource.password}")
	private String password;

	@Autowired
	private DataSource dataSource;

	@Test
	void resetRemovesTheSeededFamiliesSeedsAgainAndNeedsNoWebServer() {
		JdbcTemplate jdbc = new JdbcTemplate(dataSource);
		new DemoFixtures(jdbc).reset();
		jdbc.update("insert into families (id, timezone) values (?, 'Europe/Paris')", app.littlesteps.shared.domain.Uuids.named("demo-family-a"));
		jdbc.update("insert into child_profile (id, family_id, nickname) values (?, ?, 'Stale')",
				java.util.UUID.randomUUID(), app.littlesteps.shared.domain.Uuids.named("demo-family-a"));

		try (var ctx = new SpringApplicationBuilder(LittlestepsApplication.class).web(WebApplicationType.NONE)
			.profiles("test")
			.properties(properties("true", "true"))
			.run()) {
			assertThat(ctx.getBeanNamesForType(jakarta.servlet.ServletContext.class)).isEmpty();
		}
		assertThat(jdbc.queryForObject("select count(*) from families", Integer.class)).isEqualTo(2);
		assertThat(jdbc.queryForObject("select count(*) from caregivers", Integer.class)).isEqualTo(3);
		assertThat(jdbc.queryForList("select nickname from child_profile order by nickname", String.class))
			.containsExactly("Sprout", "Sunny");
	}

	@Test
	void resetWithoutTheDemoFlagFailsTheStartAndChangesNothing() {
		JdbcTemplate jdbc = new JdbcTemplate(dataSource);
		new DemoFixtures(jdbc).reset();
		new DemoFixtures(jdbc).family(app.littlesteps.shared.domain.Uuids.named("demo-family-a"));

		assertThatThrownBy(() -> new SpringApplicationBuilder(LittlestepsApplication.class).web(WebApplicationType.NONE)
			.profiles("test")
			.properties(properties("false", "true"))
			.run()
			.close()).satisfies(failure -> {
				for (Throwable t = failure; t != null; t = t.getCause()) {
					if (t instanceof IllegalStateException && String.valueOf(t.getMessage()).contains("littlesteps.demo.reset")) {
						return;
					}
				}
				throw new AssertionError("The start did not fail because of the reset guard", failure);
			});
		assertThat(jdbc.queryForObject("select count(*) from families", Integer.class)).isEqualTo(1);
	}

	@Test
	void theResetFlagIsReadFromTheArgument() {
		assertThat(DemoReset.requested(new String[] { "--littlesteps.demo.reset=true" }, name -> null)).isTrue();
		assertThat(DemoReset.requested(new String[] { "--littlesteps.demo.reset=false" }, name -> "true")).isFalse();
	}

	@Test
	void theResetFlagIsReadFromTheEnvironmentVariable() {
		assertThat(DemoReset.requested(new String[0], name -> "LS_DEMO_RESET".equals(name) ? "true" : null)).isTrue();
		assertThat(DemoReset.requested(new String[0], name -> "LS_DEMO_RESET".equals(name) ? "false" : null)).isFalse();
		assertThat(DemoReset.requested(new String[0], name -> null)).isFalse();
	}

	@Test
	void theResetFlagIsReadFromTheSystemProperty() {
		System.setProperty("littlesteps.demo.reset", "true");
		try {
			assertThat(DemoReset.requested(new String[0], name -> null)).isTrue();
			assertThat(DemoReset.requested(new String[0], name -> "LS_DEMO_RESET".equals(name) ? "false" : null)).isTrue();
		}
		finally {
			System.clearProperty("littlesteps.demo.reset");
		}
	}

	@Test
	void theResetFlagIsReadFromSpringApplicationJson() {
		String json = "{\"littlesteps.demo.reset\":\"true\"}";
		assertThat(DemoReset.requested(new String[0], name -> "SPRING_APPLICATION_JSON".equals(name) ? json : null)).isTrue();
		assertThat(DemoReset.requested(new String[0], name -> "SPRING_APPLICATION_JSON".equals(name) ? "{\"other\":1}" : null))
			.isFalse();
	}

	@Test
	void mainRunsAResetWithoutAWebServerAndReturnsExitCodeZero() {
		JdbcTemplate jdbc = new JdbcTemplate(dataSource);
		new DemoFixtures(jdbc).reset();
		Integer exit = LittlestepsApplication.start(startArgs("true"), name -> null, application -> {
		});
		assertThat(exit).isZero();
		assertThat(jdbc.queryForObject("select count(*) from families", Integer.class)).isEqualTo(2);
	}

	@Test
	void mainWithTheResetFromTheEnvironmentAlsoRunsWithoutAWebServer() {
		Integer exit = LittlestepsApplication.start(startArgs(null), name -> "LS_DEMO_RESET".equals(name) ? "true" : null,
				application -> {
				});
		assertThat(exit).isZero();
	}

	@Test
	void mainReturnsANonZeroExitCodeWhenTheRunnerFails() {
		Integer exit = LittlestepsApplication.start(startArgs("true"), name -> null,
				application -> application.addInitializers(ctx -> ctx.getBeanFactory()
					.registerSingleton("failingRunner", (org.springframework.boot.ApplicationRunner) args -> {
						throw new IllegalStateException("the reset failed");
					})));
		assertThat(exit).isNotNull().isNotZero();
	}

	@Test
	void mainReturnsANonZeroExitCodeWhenTheResetIsRefusedWithoutTheFlag() {
		var args = new java.util.ArrayList<>(java.util.Arrays.asList(startArgs("true")));
		args.set(args.indexOf("--littlesteps.demo.enabled=true"), "--littlesteps.demo.enabled=false");
		assertThat(LittlestepsApplication.start(args.toArray(String[]::new), name -> null, application -> {
		})).isNotNull().isNotZero();
	}

	private String[] startArgs(String reset) {
		List<String> args = new java.util.ArrayList<>(List.of("--spring.profiles.active=test", "--littlesteps.demo.enabled=true",
				"--spring.datasource.url=" + url, "--spring.datasource.username=" + username,
				"--spring.datasource.password=" + password, "--spring.main.banner-mode=off"));
		if (reset != null) {
			args.add("--littlesteps.demo.reset=" + reset);
		}
		return args.toArray(String[]::new);
	}

	private String[] properties(String demo, String reset) {
		return List.of("LS_DEMO=" + demo, "LS_DEMO_RESET=" + reset, "spring.datasource.url=" + url,
				"spring.datasource.username=" + username, "spring.datasource.password=" + password)
			.toArray(String[]::new);
	}

}
