package app.littlesteps.family.domain;

import static org.assertj.core.api.Assertions.assertThat;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.UUID;

import app.littlesteps.family.persistence.CaregiverMembershipRepository;
import app.littlesteps.family.persistence.CaregiverRepository;
import app.littlesteps.family.persistence.FamilyRepository;
import app.littlesteps.shared.api.DemoSeedContributor;
import app.littlesteps.shared.api.DemoSeedFamily;
import app.littlesteps.shared.persistence.TenantContext;
import org.junit.jupiter.api.Test;
import org.springframework.boot.DefaultApplicationArguments;

/** Story 25.5: the runner's modes, and the order and tenant scope of the contributors, without a database. */
class DemoSeedRunnerTests {

	private final FamilyRepository families = mock(FamilyRepository.class);

	private final CaregiverRepository caregivers = mock(CaregiverRepository.class);

	private final CaregiverMembershipRepository memberships = mock(CaregiverMembershipRepository.class);

	private final java.util.List<String> calls = new java.util.ArrayList<>();

	private DemoSeedContributor contributor(int order) {
		return new DemoSeedContributor() {
			@Override
			public int order() {
				return order;
			}

			@Override
			public void seed(DemoSeedFamily family) {
				calls.add(order + ":" + family.slug() + ":" + TenantContext.current().orElse(null));
			}
		};
	}

	private DemoSeedRunner runner(boolean seed, boolean reset) {
		when(memberships.findByCaregiverIdAndEndedAtIsNull(any())).thenReturn(java.util.Optional.empty());
		return new DemoSeedRunner(families, caregivers, memberships, List.of(contributor(30), contributor(10)), seed, reset);
	}

	@Test
	void seedFalseSkipsTheSeedAtStart() {
		runner(false, false).run(new DefaultApplicationArguments());
		verifyNoInteractions(families, caregivers, memberships);
		assertThat(calls).isEmpty();
	}

	@Test
	void contributorsRunInOrderPerFamilyInsideThatFamilysTenant() {
		runner(true, false).run(new DefaultApplicationArguments());
		UUID a = DemoSeedFamily.A.id();
		UUID b = DemoSeedFamily.B.id();
		assertThat(calls).containsExactly("10:demo-family-a:" + a, "30:demo-family-a:" + a, "10:demo-family-b:" + b,
				"30:demo-family-b:" + b);
		assertThat(TenantContext.current()).isEmpty();
		verify(families, never()).deleteAllById(any());
	}

	@Test
	void resetDeletesThenSeedsEvenWhenSeedIsOff() {
		runner(false, true).run(new DefaultApplicationArguments());
		verify(families).deleteAllById(List.of(DemoSeedFamily.A.id(), DemoSeedFamily.B.id()));
		verify(caregivers).deleteAllById(any());
		assertThat(calls).hasSize(4);
	}

	@Test
	void existingRowsAreNotInsertedAgain() {
		when(families.existsById(any())).thenReturn(true);
		when(caregivers.existsById(any())).thenReturn(true);
		DemoSeedRunner runner = runner(true, false);
		when(memberships.findByCaregiverIdAndEndedAtIsNull(any())).thenReturn(java.util.Optional
			.of(new app.littlesteps.family.persistence.CaregiverMembership(UUID.randomUUID(), UUID.randomUUID())));
		runner.seed();
		verify(families, never()).saveAndFlush(any());
		verify(caregivers, never()).saveAndFlush(any());
		verify(memberships, never()).saveAndFlush(any());
	}

}
