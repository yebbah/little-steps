package app.littlesteps.shared.api;

import java.util.List;
import java.util.UUID;

import app.littlesteps.shared.domain.Uuids;

/**
 * A Family of the demo seed, named by a stable slug. Every seeded ID is a UUIDv5 of a slug, so a re-seed and
 * every module agree on it without sharing a table (AD-4). All content is invented and generic.
 */
public record DemoSeedFamily(String slug) {

	/** The Family with two Caregivers and the full seed. */
	public static final DemoSeedFamily A = new DemoSeedFamily("demo-family-a");

	/** A second, separate Family with one Caregiver, so isolation can be tried. */
	public static final DemoSeedFamily B = new DemoSeedFamily("demo-family-b");

	/** Both Families, in the order they are seeded. */
	public static final List<DemoSeedFamily> ALL = List.of(A, B);

	public UUID id() {
		return Uuids.named(slug);
	}

	/** The ID of one of this Family's rows: the slug of the Family and of the row. */
	public UUID id(String name) {
		return Uuids.named(slug + "/" + name);
	}

	public boolean isA() {
		return this.equals(A);
	}

}
