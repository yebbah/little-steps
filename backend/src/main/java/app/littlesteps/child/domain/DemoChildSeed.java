package app.littlesteps.child.domain;

import java.util.UUID;
import java.util.function.Supplier;

import app.littlesteps.child.persistence.ChildProfile;
import app.littlesteps.child.persistence.ChildProfileRepository;
import app.littlesteps.child.persistence.ChildSensitivity;
import app.littlesteps.child.persistence.ChildSensitivityRepository;
import app.littlesteps.shared.api.DemoSeed;
import app.littlesteps.shared.api.DemoSeedContributor;
import app.littlesteps.shared.api.DemoSeedFamily;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * The demo Child Profiles (Story 25.5), seeded by the module that owns the tables. Invented and generic content:
 * a nickname and an age band, never a real name or date of birth (FR-2). Runs inside the Family's tenant scope and
 * inserts only what is absent.
 */
@DemoSeed
class DemoChildSeed implements DemoSeedContributor {

	private final ChildProfileRepository profiles;

	private final ChildSensitivityRepository sensitivities;

	DemoChildSeed(ChildProfileRepository profiles, ChildSensitivityRepository sensitivities) {
		this.profiles = profiles;
		this.sensitivities = sensitivities;
	}

	@Override
	public int order() {
		return 10;
	}

	@Override
	public void seed(DemoSeedFamily family) {
		UUID profileId = family.id("child-profile");
		if (family.isA()) {
			insert(profiles, profileId, () -> new ChildProfile(profileId, "Sunny", "5 to 6 years",
					"trains, bubbles, water play", "wooden blocks, picture cards, a small drum",
					"Does best with short turns and a visual timer."));
			insert(sensitivities, family.id("sensitivity-1"), () -> new ChildSensitivity(family.id("sensitivity-1"),
					profileId, 1, "Loud sudden noises", true));
			insert(sensitivities, family.id("sensitivity-2"), () -> new ChildSensitivity(family.id("sensitivity-2"),
					profileId, 2, "Prefers soft lighting", false));
		}
		else {
			insert(profiles, profileId, () -> new ChildProfile(profileId, "Sprout", "3 to 4 years", "stories, sand",
					"picture books", null));
		}
	}

	private static <T> void insert(JpaRepository<T, UUID> repository, UUID id, Supplier<T> row) {
		if (!repository.existsById(id)) {
			repository.saveAndFlush(row.get());
		}
	}

}
