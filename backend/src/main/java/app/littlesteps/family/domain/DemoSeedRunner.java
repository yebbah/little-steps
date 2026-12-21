package app.littlesteps.family.domain;

import java.time.DayOfWeek;
import java.util.Comparator;
import java.util.List;
import java.util.Map;
import java.util.UUID;

import app.littlesteps.family.persistence.Caregiver;
import app.littlesteps.family.persistence.CaregiverMembership;
import app.littlesteps.family.persistence.CaregiverMembershipRepository;
import app.littlesteps.family.persistence.CaregiverRepository;
import app.littlesteps.family.persistence.Family;
import app.littlesteps.family.persistence.FamilyRepository;
import app.littlesteps.shared.api.DemoSeed;
import app.littlesteps.shared.api.DemoSeedContributor;
import app.littlesteps.shared.api.DemoSeedFamily;
import app.littlesteps.shared.persistence.TenantContext;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;

/**
 * Seeds the demo Families at start (Story 25.5), and resets them. A bean only with the demo flag on in {@code local}
 * or {@code test} (see {@link DemoSeed}), so it does not exist in {@code prod}.
 *
 * <p>
 * The Families, Caregivers and memberships are this module's own rows. Every other module's rows are seeded by its
 * {@link DemoSeedContributor}, which this runner calls once per Family inside {@code TenantContext.open(familyId)}:
 * the seed never uses the root tenant. Each part inserts only what is absent, so a second run changes nothing.
 *
 * <p>
 * With {@code littlesteps.demo.reset=true} the runner first deletes the seeded Families (the database cascade
 * removes their rows) and Caregivers, then seeds again. The application then exits without a web server (see
 * {@code DemoReset}). {@code littlesteps.demo.seed=false} skips the seed at a normal start.
 */
@DemoSeed
public class DemoSeedRunner implements ApplicationRunner {

	private static final Logger log = LoggerFactory.getLogger(DemoSeedRunner.class);

	private static final String TIMEZONE = "Europe/Paris";

	/** The Caregivers of each Family, in creation order: the earliest is the demo's default Caregiver. */
	private static final Map<DemoSeedFamily, List<Person>> CAREGIVERS = Map.of(DemoSeedFamily.A,
			List.of(new Person("caregiver-1", "demo-a", "Demo Caregiver A"),
					new Person("caregiver-2", "demo-b", "Demo Caregiver B")),
			DemoSeedFamily.B, List.of(new Person("caregiver-1", "demo-c", "Demo Caregiver C")));

	private record Person(String slug, String sub, String displayName) {
	}

	private final FamilyRepository families;

	private final CaregiverRepository caregivers;

	private final CaregiverMembershipRepository memberships;

	private final List<DemoSeedContributor> contributors;

	private final boolean seedAtStart;

	private final boolean reset;

	DemoSeedRunner(FamilyRepository families, CaregiverRepository caregivers, CaregiverMembershipRepository memberships,
			List<DemoSeedContributor> contributors, @Value("${littlesteps.demo.seed:true}") boolean seedAtStart,
			@Value("${littlesteps.demo.reset:false}") boolean reset) {
		this.families = families;
		this.caregivers = caregivers;
		this.memberships = memberships;
		this.contributors = contributors.stream().sorted(Comparator.comparingInt(DemoSeedContributor::order)).toList();
		this.seedAtStart = seedAtStart;
		this.reset = reset;
	}

	@Override
	public void run(ApplicationArguments args) {
		if (reset) {
			reset();
			seed();
			log.info("Demo data reset");
		}
		else if (seedAtStart) {
			seed();
		}
	}

	/** Inserts every demo Family, Caregiver and part that is absent. Idempotent. */
	public void seed() {
		for (DemoSeedFamily family : DemoSeedFamily.ALL) {
			UUID familyId = family.id();
			if (!families.existsById(familyId)) {
				families.saveAndFlush(new Family(familyId, TIMEZONE, DayOfWeek.MONDAY));
			}
			for (Person person : CAREGIVERS.get(family)) {
				UUID caregiverId = family.id(person.slug());
				if (!caregivers.existsById(caregiverId)) {
					caregivers.saveAndFlush(new Caregiver(caregiverId, person.sub(), person.displayName(),
							person.sub() + "@example.invalid"));
				}
				if (memberships.findByCaregiverIdAndEndedAtIsNull(caregiverId).isEmpty()) {
					memberships.saveAndFlush(new CaregiverMembership(caregiverId, familyId));
				}
			}
			try (TenantContext.Scope scope = TenantContext.open(familyId)) {
				contributors.forEach(contributor -> contributor.seed(family));
			}
		}
		log.info("Demo data seeded: {} Families", DemoSeedFamily.ALL.size());
	}

	/** Deletes the seeded Families (their rows go with them, by cascade) and Caregivers. Nothing else is touched. */
	public void reset() {
		families.deleteAllById(DemoSeedFamily.ALL.stream().map(DemoSeedFamily::id).toList());
		caregivers.deleteAllById(CAREGIVERS.entrySet()
			.stream()
			.flatMap(e -> e.getValue().stream().map(p -> e.getKey().id(p.slug())))
			.toList());
		families.flush();
	}

}
