package app.littlesteps.careteam.domain;

import java.util.List;
import java.util.UUID;
import java.util.function.Supplier;

import app.littlesteps.careteam.persistence.CareTeamMember;
import app.littlesteps.careteam.persistence.CareTeamMemberRepository;
import app.littlesteps.careteam.persistence.MemberPromptLevel;
import app.littlesteps.careteam.persistence.MemberPromptLevelRepository;
import app.littlesteps.careteam.persistence.PromptLevel;
import app.littlesteps.careteam.persistence.PromptLevelRepository;
import app.littlesteps.careteam.persistence.StatusVocabularyItem;
import app.littlesteps.careteam.persistence.StatusVocabularyItemRepository;
import app.littlesteps.shared.api.DemoSeed;
import app.littlesteps.shared.api.DemoSeedContributor;
import app.littlesteps.shared.api.DemoSeedFamily;
import org.springframework.data.jpa.repository.JpaRepository;

/**
 * The demo Care Team (Story 25.5): the six default Prompt Levels, and Care Team Members with different Status
 * Vocabularies. Invented and generic content. Runs inside the Family's tenant scope and inserts only what is absent.
 * The goals module refers to these rows by the same slugs ({@code member-1}, {@code prompt-level-5}).
 */
@DemoSeed
class DemoCareTeamSeed implements DemoSeedContributor {

	/** The default Prompt Level list, most to least support (PRD section 3). */
	static final List<String> PROMPT_LEVELS = List.of("Full physical", "Partial physical", "Model", "Gestural", "Verbal",
			"Independent");

	private final PromptLevelRepository levels;

	private final CareTeamMemberRepository members;

	private final StatusVocabularyItemRepository words;

	private final MemberPromptLevelRepository mappings;

	DemoCareTeamSeed(PromptLevelRepository levels, CareTeamMemberRepository members, StatusVocabularyItemRepository words,
			MemberPromptLevelRepository mappings) {
		this.levels = levels;
		this.members = members;
		this.words = words;
		this.mappings = mappings;
	}

	@Override
	public int order() {
		return 20;
	}

	@Override
	public void seed(DemoSeedFamily family) {
		for (int i = 0; i < PROMPT_LEVELS.size(); i++) {
			UUID id = family.id("prompt-level-" + (i + 1));
			String label = PROMPT_LEVELS.get(i);
			int ordinal = i + 1;
			insert(levels, id, () -> new PromptLevel(id, ordinal, label));
		}
		UUID first = family.id("member-1");
		insert(members, first, () -> new CareTeamMember(first, "Speech and language therapist", "speech", "clinic"));
		vocabulary(family, "member-1", List.of("Not started", "Emerging", "Practising", "Achieved"));
		if (family.isA()) {
			// The first member names two of the Family's Prompt Levels in their own words (the optional mapping).
			insert(mappings, family.id("member-1-prompt-level-3"), () -> new MemberPromptLevel(
					family.id("member-1-prompt-level-3"), first, family.id("prompt-level-3"), "Show them first"));
			insert(mappings, family.id("member-1-prompt-level-5"), () -> new MemberPromptLevel(
					family.id("member-1-prompt-level-5"), first, family.id("prompt-level-5"), "Word or hint"));
			UUID second = family.id("member-2");
			insert(members, second, () -> new CareTeamMember(second, "Early years teacher", "education", "school"));
			vocabulary(family, "member-2", List.of("Introduced", "With support", "On their own", "Mastered"));
		}
	}

	private void vocabulary(DemoSeedFamily family, String owner, List<String> labels) {
		UUID memberId = family.id(owner);
		for (int i = 0; i < labels.size(); i++) {
			UUID id = family.id(owner + "-status-" + (i + 1));
			String label = labels.get(i);
			int ordinal = i + 1;
			insert(words, id, () -> new StatusVocabularyItem(id, memberId, ordinal, label));
		}
	}

	private static <T> void insert(JpaRepository<T, UUID> repository, UUID id, Supplier<T> row) {
		if (!repository.existsById(id)) {
			repository.saveAndFlush(row.get());
		}
	}

}
