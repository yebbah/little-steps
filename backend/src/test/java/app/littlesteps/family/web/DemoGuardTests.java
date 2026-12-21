package app.littlesteps.family.web;

import static org.assertj.core.api.Assertions.assertThat;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.springframework.boot.test.system.CapturedOutput;
import org.springframework.boot.test.system.OutputCaptureExtension;
import org.mockito.Mockito;
import app.littlesteps.family.persistence.CaregiverMembershipRepository;
import app.littlesteps.family.persistence.CaregiverRepository;
import org.springframework.boot.test.context.runner.ApplicationContextRunner;

/** The demo resolver is absent in prod, and the app does not start with the flag on there. */
class DemoGuardTests {

	private final ApplicationContextRunner runner = new ApplicationContextRunner()
		.withUserConfiguration(DemoGuard.class, DemoConfiguration.class)
		.withBean(CaregiverRepository.class, () -> Mockito.mock(CaregiverRepository.class))
		.withBean(CaregiverMembershipRepository.class, () -> Mockito.mock(CaregiverMembershipRepository.class));

	@Test
	void flagOnInProdFailsTheStart() {
		runner.withPropertyValues("spring.profiles.active=prod", "littlesteps.demo.enabled=true")
			.run(ctx -> assertThat(ctx).hasFailed());
	}

	@Test
	void flagOnWithNoProfileFailsTheStart() {
		runner.withPropertyValues("littlesteps.demo.enabled=true").run(ctx -> assertThat(ctx).hasFailed());
	}

	@Test
	void flagOnWithProdAndLocalFailsTheStart() {
		runner.withPropertyValues("spring.profiles.active=local,prod", "littlesteps.demo.enabled=true")
			.run(ctx -> assertThat(ctx).hasFailed());
	}

	@Test
	void flagOffInProdStartsWithoutTheDemoResolver() {
		runner.withPropertyValues("spring.profiles.active=prod").run(ctx -> {
			assertThat(ctx).hasNotFailed();
			assertThat(ctx).doesNotHaveBean(DemoCaregiverResolver.class);
		});
	}

	@Test
	void flagOnInLocalAndTestHasTheDemoResolver() {
		for (String profile : new String[] { "local", "test" }) {
			runner.withPropertyValues("spring.profiles.active=" + profile, "littlesteps.demo.enabled=true")
				.run(ctx -> assertThat(ctx).hasNotFailed().hasSingleBean(DemoCaregiverResolver.class));
		}
	}

	@Test
	void flagOffInLocalHasNoDemoResolver() {
		runner.withPropertyValues("spring.profiles.active=local")
			.run(ctx -> assertThat(ctx).hasNotFailed().doesNotHaveBean(DemoCaregiverResolver.class));
	}

	@Test
	@ExtendWith(OutputCaptureExtension.class)
	void flagOnLogsTheImpersonationWarningAtStart(CapturedOutput output) {
		runner.withPropertyValues("spring.profiles.active=local", "littlesteps.demo.enabled=true")
			.run(ctx -> assertThat(ctx).hasNotFailed());
		assertThat(output).contains("DEMO IDENTITY ON").contains("X-Demo-Caregiver");
	}

	@Test
	@ExtendWith(OutputCaptureExtension.class)
	void flagOffLogsNoWarning(CapturedOutput output) {
		runner.withPropertyValues("spring.profiles.active=local").run(ctx -> assertThat(ctx).hasNotFailed());
		assertThat(output).doesNotContain("DEMO IDENTITY ON");
	}

	@Test
	void resetWithTheFlagOffFailsTheStartInEveryProfile() {
		for (String profile : new String[] { "local", "test", "prod", "" }) {
			runner.withPropertyValues("spring.profiles.active=" + profile, "littlesteps.demo.reset=true")
				.run(ctx -> assertThat(ctx).hasFailed().getFailure().hasStackTraceContaining("littlesteps.demo.reset"));
			runner.withPropertyValues("spring.profiles.active=" + profile, "littlesteps.demo.reset=true",
					"littlesteps.demo.enabled=false")
				.run(ctx -> assertThat(ctx).hasFailed());
		}
	}

	@Test
	void resetWithTheFlagOnStartsInLocalAndTest() {
		for (String profile : new String[] { "local", "test" }) {
			runner.withPropertyValues("spring.profiles.active=" + profile, "littlesteps.demo.enabled=true",
					"littlesteps.demo.reset=true")
				.run(ctx -> assertThat(ctx).hasNotFailed());
		}
	}

	@Test
	void resetWithTheFlagOnFailsInProdAndWithNoProfile() {
		runner.withPropertyValues("spring.profiles.active=prod", "littlesteps.demo.enabled=true", "littlesteps.demo.reset=true")
			.run(ctx -> assertThat(ctx).hasFailed().getFailure().hasStackTraceContaining("not local or test"));
		runner.withPropertyValues("littlesteps.demo.enabled=true", "littlesteps.demo.reset=true")
			.run(ctx -> assertThat(ctx).hasFailed().getFailure().hasStackTraceContaining("not local or test"));
	}

	@Test
	void resetOffAndFlagOffStartsNormally() {
		runner.withPropertyValues("spring.profiles.active=prod", "littlesteps.demo.reset=false")
			.run(ctx -> assertThat(ctx).hasNotFailed());
	}

}
