package app.littlesteps;

import static org.assertj.core.api.Assertions.assertThat;

import java.util.List;
import java.util.Map;
import java.util.UUID;

import javax.sql.DataSource;

import app.littlesteps.ai.api.Guardrail;
import app.littlesteps.ai.api.GuardrailDecision.Outcome;
import app.littlesteps.ai.api.GuardrailItem;
import app.littlesteps.ai.api.GuardrailItem.Kind;
import app.littlesteps.ai.api.GuardrailItem.Origin;
import app.littlesteps.ai.api.GuardrailScope;
import app.littlesteps.family.domain.DemoSeedRunner;
import app.littlesteps.shared.api.DemoSeedFamily;
import app.littlesteps.shared.domain.Uuids;
import app.littlesteps.shared.persistence.TenantContext;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.resttestclient.autoconfigure.AutoConfigureRestTestClient;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.context.SpringBootTest.WebEnvironment;
import org.springframework.core.ParameterizedTypeReference;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.test.web.servlet.client.RestTestClient;

/**
 * Story 25.5: the demo seed through the real runner, the real tables and the real read APIs. The seed is off at
 * start in the test profile; each test deletes the seeded rows and seeds them itself, so it depends on nothing a
 * previous test left.
 */
@SpringBootTest(webEnvironment = WebEnvironment.RANDOM_PORT, properties = "littlesteps.demo.enabled=true")
@AutoConfigureRestTestClient
class DemoSeedTests extends IntegrationTest {

	private static final ParameterizedTypeReference<List<Map<String, Object>>> LIST = new ParameterizedTypeReference<>() {
	};

	private static final ParameterizedTypeReference<Map<String, Object>> MAP = new ParameterizedTypeReference<>() {
	};

	private static final UUID FAMILY_A = Uuids.named("demo-family-a");

	private static final UUID FAMILY_B = Uuids.named("demo-family-b");

	private static final UUID DEMO_A = DemoSeedFamily.A.id("caregiver-1");

	private static final UUID DEMO_B = DemoSeedFamily.A.id("caregiver-2");

	private static final UUID DEMO_C = DemoSeedFamily.B.id("caregiver-1");

	private static final List<String> FAMILY_TABLES = List.of("child_profile", "child_sensitivity", "care_team_member",
			"prompt_level", "status_vocabulary_item", "care_team_member_prompt_level", "goal_period", "goal", "strategy",
			"restriction", "restriction_avoid_term");

	@Autowired
	private RestTestClient client;

	@Autowired
	private DataSource dataSource;

	@Autowired
	private DemoSeedRunner runner;

	@Autowired
	private Guardrail guardrail;

	private JdbcTemplate jdbc;

	@BeforeEach
	void emptyThenSeed() {
		jdbc = new JdbcTemplate(dataSource);
		new DemoFixtures(jdbc).reset();
		runner.seed();
	}

	@Test
	void firstStartSeedsBothFamiliesAndTheSessionListsTheCaregivers() {
		Map<String, Object> session = get(null, "/api/v1/session", MAP);
		assertThat(session).containsEntry("sub", "demo-a")
			.containsEntry("caregiverId", DEMO_A.toString())
			.containsEntry("familyId", FAMILY_A.toString())
			.containsEntry("demo", true);
		assertThat(maps(session.get("caregivers"))).extracting(c -> c.get("id"))
			.containsExactly(DEMO_A.toString(), DEMO_B.toString(), DEMO_C.toString());
		assertThat(jdbc.queryForList("select sub from caregivers order by created_at, id", String.class))
			.containsExactly("demo-a", "demo-b", "demo-c");
		assertThat(get(DEMO_B, "/api/v1/session", MAP)).containsEntry("sub", "demo-b")
			.containsEntry("familyId", FAMILY_A.toString());
		assertThat(get(DEMO_C, "/api/v1/session", MAP)).containsEntry("sub", "demo-c")
			.containsEntry("familyId", FAMILY_B.toString());
	}

	@Test
	void idsAreUuidV5OfStableSlugs() {
		assertThat(jdbc.queryForList("select id from families", UUID.class)).containsExactlyInAnyOrder(FAMILY_A, FAMILY_B);
		assertThat(FAMILY_A.version()).isEqualTo(5);
		assertThat(jdbc.queryForObject("select count(*) from caregivers where id in (?, ?, ?)", Integer.class, DEMO_A,
				DEMO_B, DEMO_C)).isEqualTo(3);
		assertThat(jdbc.queryForObject("select count(*) from goal where id = ?", Integer.class,
				DemoSeedFamily.A.id("goal-1"))).isEqualTo(1);
	}

	@Test
	void familyAHasTheFullDemoContent() {
		assertThat(jdbc.queryForObject("select timezone from families where id = ?", String.class, FAMILY_A)).isNotBlank();
		Map<String, Object> child = get(DEMO_A, "/api/v1/child-profile", MAP);
		assertThat(child).containsEntry("nickname", "Sunny");
		assertThat(maps(child.get("sensitivities"))).extracting(s -> s.get("avoid")).containsExactly(true, false);

		assertThat(get(DEMO_A, "/api/v1/prompt-levels", LIST)).extracting(l -> l.get("label"))
			.containsExactly("Full physical", "Partial physical", "Model", "Gestural", "Verbal", "Independent");

		List<Map<String, Object>> members = get(DEMO_A, "/api/v1/care-team-members", LIST);
		assertThat(members).hasSize(2);
		assertThat(maps(members.get(0).get("statusVocabulary"))).extracting(w -> w.get("label"))
			.isNotEqualTo(maps(members.get(1).get("statusVocabulary")).stream().map(w -> w.get("label")).toList());

		List<Map<String, Object>> periods = get(DEMO_A, "/api/v1/goal-periods", LIST);
		assertThat(periods).hasSize(1).first().satisfies(p -> {
			assertThat(p).containsEntry("status", "current");
			java.time.LocalDate starts = java.time.LocalDate.parse((String) p.get("startsOn"));
			java.time.LocalDate ends = java.time.LocalDate.parse((String) p.get("endsOn"));
			// 14 months, starting a month back: current for 13 months from the day it is seeded, whatever the clock.
			assertThat(java.time.temporal.ChronoUnit.MONTHS.between(starts, ends)).isEqualTo(14);
			assertThat(java.time.LocalDate.now(java.time.ZoneId.of("Europe/Paris"))).isBetween(starts, ends);
		});

		List<Map<String, Object>> goals = get(DEMO_A, "/api/v1/goals", LIST);
		assertThat(goals).hasSize(3);
		assertThat(goals).extracting(g -> g.get("domain")).doesNotHaveDuplicates();
		assertThat(goals.get(0)).containsEntry("goalType", "structured")
			.containsEntry("criterionKind", "trials")
			.containsEntry("reviewStatus", "confirmed");
		assertThat(goals.get(1)).containsEntry("goalType", "narrative").containsEntry("origin", "prescribed");
		assertThat(goals.get(2)).containsEntry("origin", "parent_proposed").containsEntry("reviewStatus", "proposed");

		assertThat(get(DEMO_A, "/api/v1/strategies", LIST)).hasSize(2);
		List<Map<String, Object>> restrictions = get(DEMO_A, "/api/v1/restrictions", LIST);
		assertThat(restrictions).hasSize(1);
		assertThat(maps(restrictions.get(0).get("avoidTerms"))).isNotEmpty();
	}

	@Test
	void familyBHasAChildProfileAndOneGoalForIsolation() {
		assertThat(get(DEMO_C, "/api/v1/child-profile", MAP)).containsEntry("nickname", "Sprout");
		assertThat(get(DEMO_C, "/api/v1/goals", LIST)).hasSize(1);
	}

	@Test
	void aSecondRunChangesNothing() {
		Map<String, Object> before = snapshot();
		runner.seed();
		runner.seed();
		assertThat(snapshot()).isEqualTo(before);
		assertThat(before).hasSize(FAMILY_TABLES.size() + 3);
	}

	@Test
	void aSecondRunRestoresOnlyWhatIsMissing() {
		UUID goal = DemoSeedFamily.A.id("goal-3");
		jdbc.update("delete from goal where id = ?", goal);
		Map<String, Object> before = snapshot();
		runner.seed();
		assertThat(jdbc.queryForObject("select count(*) from goal where id = ?", Integer.class, goal)).isEqualTo(1);
		assertThat(jdbc.queryForObject("select count(*) from goal", Integer.class)).isEqualTo(4);
		assertThat(before.get("goal")).isNotEqualTo(snapshot().get("goal"));
	}

	@Test
	void aFamilyNeverReadsTheOthersRows() {
		Map<String, Object> a = get(DEMO_A, "/api/v1/child-profile", MAP);
		Map<String, Object> b = get(DEMO_C, "/api/v1/child-profile", MAP);
		assertThat(a.get("nickname")).isNotEqualTo(b.get("nickname"));
		for (String path : List.of("/api/v1/care-team-members", "/api/v1/prompt-levels", "/api/v1/goal-periods",
				"/api/v1/goals", "/api/v1/strategies", "/api/v1/restrictions")) {
			List<Object> idsA = get(DEMO_A, path, LIST).stream().map(r -> r.get("id")).toList();
			List<Object> idsB = get(DEMO_C, path, LIST).stream().map(r -> r.get("id")).toList();
			if (idsB.isEmpty()) {
				continue;
			}
			assertThat(idsA).as(path).isNotEmpty();
			assertThat(idsA).as(path).doesNotContainAnyElementsOf(idsB);
		}
		assertThat(get(DEMO_C, "/api/v1/restrictions", LIST)).isEmpty();
		assertThat(get(DEMO_C, "/api/v1/strategies", LIST)).isEmpty();
		assertThat(jdbc.queryForObject("select count(*) from goal where family_id = ?", Integer.class, FAMILY_B))
			.isEqualTo(1);
	}

	@Test
	void everySeededRowIsUnderItsOwnFamilyAndNeverTheRootTenant() {
		for (String table : FAMILY_TABLES) {
			assertThat(jdbc.queryForObject("select count(*) from " + table + " where family_id not in (?, ?)",
					Integer.class, FAMILY_A, FAMILY_B)).as(table).isZero();
			assertThat(jdbc.queryForObject("select count(*) from " + table, Integer.class)).as(table).isPositive();
		}
		assertThat(TenantContext.current()).isEmpty();
	}

	@Test
	void theSeededRestrictionBlocksAMatchingItem() {
		GuardrailItem item = new GuardrailItem(UUID.randomUUID(), Kind.ACTIVITY, Origin.CURATED,
				"Hand-over-hand prompting at the table");
		try (var scope = TenantContext.open(FAMILY_A)) {
			assertThat(guardrail.check(List.of(item), GuardrailScope.family()).get(0).outcome()).isEqualTo(Outcome.DROP);
		}
		try (var scope = TenantContext.open(FAMILY_B)) {
			assertThat(guardrail.check(List.of(item), GuardrailScope.family()).get(0).outcome())
				.isNotEqualTo(Outcome.DROP);
		}
	}

	@Test
	void resetDeletesOnlyTheSeededFamiliesAndSeedsThemAgain() {
		UUID other = UUID.randomUUID();
		new DemoFixtures(jdbc).family(other);
		jdbc.update("update goal set description = 'edited' where id = ?", DemoSeedFamily.A.id("goal-1"));
		jdbc.update("delete from strategy");

		runner.reset();
		assertThat(jdbc.queryForObject("select count(*) from families", Integer.class)).isEqualTo(1);
		assertThat(jdbc.queryForObject("select count(*) from caregivers", Integer.class)).isZero();
		for (String table : FAMILY_TABLES) {
			assertThat(jdbc.queryForObject("select count(*) from " + table, Integer.class)).as(table).isZero();
		}

		runner.seed();
		assertThat(jdbc.queryForObject("select description from goal where id = ?", String.class,
				DemoSeedFamily.A.id("goal-1"))).isNotEqualTo("edited");
		assertThat(jdbc.queryForObject("select count(*) from strategy", Integer.class)).isEqualTo(2);
		assertThat(jdbc.queryForObject("select count(*) from families where id = ?", Integer.class, other)).isEqualTo(1);
	}

	/** Per table: the row count and a digest of every row, so a changed or re-created row shows. */
	private Map<String, Object> snapshot() {
		Map<String, Object> result = new java.util.LinkedHashMap<>();
		for (String table : FAMILY_TABLES) {
			result.put(table, jdbc.queryForObject(
					"select count(*) || ':' || coalesce(md5(string_agg(t::text, ',' order by t.id)), '') from " + table
							+ " t", String.class));
		}
		for (String table : List.of("families", "caregivers", "caregiver_membership")) {
			result.put(table, jdbc.queryForObject(
					"select count(*) || ':' || coalesce(md5(string_agg(t.id::text, ',' order by t.id)), '') from " + table
							+ " t", String.class));
		}
		return result;
	}

	private <T> T get(UUID caregiver, String path, ParameterizedTypeReference<T> type) {
		var request = client.get().uri(path);
		if (caregiver != null) {
			request = request.header("X-Demo-Caregiver", caregiver.toString());
		}
		return request.exchange().expectStatus().isOk().expectBody(type).returnResult().getResponseBody();
	}

	@SuppressWarnings("unchecked")
	private static List<Map<String, Object>> maps(Object value) {
		return (List<Map<String, Object>>) value;
	}

}
