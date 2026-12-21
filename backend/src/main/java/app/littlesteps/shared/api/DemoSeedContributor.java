package app.littlesteps.shared.api;

/**
 * One module's part of the demo seed (Story 25.5). The module that owns a table seeds it: {@code family} runs
 * every contributor once per demo Family, inside {@code TenantContext.open(familyId)}, in {@link #order()}.
 * References to another module's rows are the same slugs ({@link DemoSeedFamily#id(String)}), so no module edge
 * is added. The interface carries no data.
 *
 * <p>
 * An implementation inserts only what is absent, so running the seed twice changes nothing, and writes through its
 * own repositories: the tenant comes from the open scope, never from the contributor.
 */
public interface DemoSeedContributor {

	/** Lower runs first: a row is seeded before the rows that reference it (child 10, careteam 20, goals 30). */
	int order();

	void seed(DemoSeedFamily family);

}
