package app.littlesteps.goals.domain;

import java.time.LocalDate;
import java.time.ZoneId;
import java.util.UUID;
import java.util.function.Supplier;

import app.littlesteps.goals.persistence.Goal;
import app.littlesteps.goals.persistence.GoalPeriod;
import app.littlesteps.goals.persistence.GoalPeriodRepository;
import app.littlesteps.goals.persistence.GoalRepository;
import app.littlesteps.goals.persistence.Restriction;
import app.littlesteps.goals.persistence.RestrictionAvoidTerm;
import app.littlesteps.goals.persistence.RestrictionAvoidTermRepository;
import app.littlesteps.goals.persistence.RestrictionRepository;
import app.littlesteps.goals.persistence.Strategy;
import app.littlesteps.goals.persistence.StrategyRepository;
import app.littlesteps.shared.api.DemoSeed;
import app.littlesteps.shared.api.DemoSeedContributor;
import app.littlesteps.shared.api.DemoSeedFamily;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * The demo Goals (Story 25.5): a current Goal Period with Goals in different Domains (one Structured with a trials
 * Criterion, one Narrative, one parent-proposed), two Strategies and one Restriction with an avoid term. Invented and
 * generic content. The Care Team Member, Prompt Level and Caregiver are named by the slugs that the careteam and
 * family modules seed, so there is no module edge. Runs inside the Family's tenant scope and inserts only what is absent.
 */
@DemoSeed
class DemoGoalsSeed implements DemoSeedContributor {

	/** The demo Families' time zone (see DemoSeedRunner): the period dates are days in the Family's own zone. */
	private static final String FAMILY_ZONE = "Europe/Paris";

	private final GoalPeriodRepository periods;

	private final GoalRepository goals;

	private final StrategyRepository strategies;

	private final RestrictionRepository restrictions;

	private final RestrictionAvoidTermRepository avoidTerms;

	DemoGoalsSeed(GoalPeriodRepository periods, GoalRepository goals, StrategyRepository strategies,
			RestrictionRepository restrictions, RestrictionAvoidTermRepository avoidTerms) {
		this.periods = periods;
		this.goals = goals;
		this.strategies = strategies;
		this.restrictions = restrictions;
		this.avoidTerms = avoidTerms;
	}

	@Override
	public int order() {
		return 30;
	}

	@Override
	public void seed(DemoSeedFamily family) {
		UUID member = family.id("member-1");
		UUID period = family.id("goal-period-1");
		// Long enough to stay current for a year from the day the demo is seeded.
		LocalDate today = LocalDate.now(ZoneId.of(FAMILY_ZONE));
		insert(periods, period, () -> new GoalPeriod(period, member, today.minusMonths(1), today.plusMonths(13)));

		if (!family.isA()) {
			UUID goal = family.id("goal-1");
			insert(goals, goal, () -> Goal.prescribedNarrative(goal, period, "Joint attention",
					"Looks at a shared picture book with a caregiver", member, "at home"));
			return;
		}

		UUID requesting = family.id("goal-1");
		insert(goals, requesting, () -> Goal.prescribedStructured(requesting, period, "Speech and communication",
				"Asks for a favourite item using a word or a sign", member, "at the table during play", "trials", 4, 5,
				family.id("prompt-level-5"), "across two settings"));
		UUID sharing = family.id("goal-2");
		insert(goals, sharing, () -> Goal.prescribedNarrative(sharing, period, "Joint attention",
				"Shares attention with a caregiver during a picture book", member, "at home, once a day"));
		UUID copying = family.id("goal-3");
		insert(goals, copying, () -> Goal.parentProposed(copying, period, "Motor and imitation",
				"Copies simple actions during songs", family.id("caregiver-1"), member));

		UUID waiting = family.id("strategy-1");
		insert(strategies, waiting, () -> Strategy.prescribed(waiting, requesting, member,
				"Wait a few seconds before offering a prompt"));
		UUID faceToFace = family.id("strategy-2");
		insert(strategies, faceToFace, () -> Strategy.prescribed(faceToFace, sharing, member,
				"Sit face to face, at eye level"));

		UUID noHandOverHand = family.id("restriction-1");
		insert(restrictions, noHandOverHand, () -> Restriction.prescribed(noHandOverHand, null, member,
				"No hand-over-hand prompting"));
		UUID term = family.id("restriction-1-term-1");
		insert(avoidTerms, term, () -> new RestrictionAvoidTerm(term, noHandOverHand, 1, "hand over hand"));
	}

	private static <T> void insert(JpaRepository<T, UUID> repository, UUID id, Supplier<T> row) {
		if (!repository.existsById(id)) {
			repository.saveAndFlush(row.get());
		}
	}

}
