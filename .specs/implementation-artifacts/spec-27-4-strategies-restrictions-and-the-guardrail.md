---
title: 'Story 27.4: Strategies, Restrictions and the Guardrail'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '6bc19f5f4061535589c82dddea73cead72db2f24'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-27-3-goal-periods-and-goals.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/LittleStepsTests/Guardrails/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** Nothing the app shows can be checked against what the care team said to avoid yet. Strategies and Restrictions have no models, the Child Profile's "avoid" sensitivities are not read by anything, and the guardrail cases moved in Story 26.1 do not run. Every later screen that shows Activities, Plan items, Prep cards or Coach Tips depends on this check. Issue #214.

**Approach:**
- Add revisioned `Strategy` and `Restriction` models, written by `GoalStore`. Every Restriction change bumps `Family.restrictionSetVersion`.
- Add `GoalStore.restrictionSet()`, which reads Restrictions and "avoid" sensitivities live.
- Add the pure `Domain.Guardrail`, ported from the archived web version (`archive/web-stack`), and run every case in `LittleStepsTests/Guardrails/` as Swift tests (AD-10, AD-18).

## Boundaries & Constraints

**Always:**
- 27.1–27.3 rules carry over: AD-13 defaults and raw-string enums, `familyID` plus `family` with `.cascade`, app-made IDs, one save per outermost `perform`, writes only in `Services`, throwing fetches inside writes, validation before `perform`, an audit per write.
- **AD-5, AD-9:**
  - `Strategy` and `Restriction` are revisioned and carry `originalText` (write-once, trimmed comparison), `caregiverText`, Source and origin.
  - A Strategy is attached to one or more Goals. A Restriction is attached to Goals, or is Family-level (no Goals).
  - A Restriction's Source is a Care Team Member, with origin `prescribed`. A Strategy's Source is a Care Team Member (`prescribed`) or a Caregiver (`parentProposed`).
  - Attached Goals must exist and be open when attached.
- **Restriction extras (from the cases):** `avoidTerms: [String]` (optional extra phrases to match), and retire-only with `retiredAt`. A retired Restriction is not in the set.
- **AD-10 version:** creating, editing (any text, avoid term or Goal change) or retiring a Restriction increments `restrictionSetVersion` by exactly 1 in the same save. Strategy writes never do.
- **`restrictionSet()`:**
  - Reads at call time, with no copies or caching. It returns `RestrictionSet(version, entries)`.
  - Each entry has an ID, kind (`restriction` or `sensitivity`), texts (original and caregiver text; for a sensitivity, its text), avoid terms, and Goal IDs (empty = Family-level).
  - It throws if a fetch fails, and callers then pass "unavailable" to the Guardrail.
- **Guardrail (pure, Foundation only):**
  - `check(items, restrictions: RestrictionSet?, scope) -> [GuardrailDecision]`, where `nil` means the lookup is unavailable.
  - The deterministic match runs first. In scope are Family-level entries plus the entries of the scope's Goal; every sensitivity is Family-level.
  - curated: dropped on a match or when unavailable.
  - aiSuggested: dropped on a match, when unavailable, and by the scope step, which fails closed until Epic 13.
  - prescribed: never dropped; flagged `restrictionConflict` on a match and `checkUnavailable` when unavailable.
  - Decisions list the matched entry IDs.
  - A `GuardrailResult` remembers the version it was computed for and is valid only for that version.
- **Copy:** the flag text "conflicts with a recorded Restriction — check with your therapist" goes in the String Catalog through the existing `Copy` pattern and passes the tone check.

**Never:**
- No screens, no Activities or `LibraryStore` (prescribed Activities are stored in a later epic; here they are only Guardrail items), no on-device AI, no `-demo-data` (27.6).
- No deleting Strategies or Restrictions.
- No weakening a guardrail case's expectation to make it pass.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Restriction created | member Source, Goal A | `prescribed`, `created` revision, version +1, audit | no Goals and not Family-level is impossible: empty Goals = Family-level |
| Strategy created | Caregiver Source, Goals A, B | `parentProposed`, revision, version unchanged | no Goals: `invalid` |
| Bad attach | unknown or closed Goal | nothing written | `invalid` |
| Restriction Source | a Caregiver | nothing written | `invalid` |
| Edit | `caregiverText`, avoid terms or Goals change | `edited` revision; Restriction version +1 | changed `originalText`: `invalid` |
| Retire | a Restriction | `retiredAt` set; gone from the set; version +1 | twice: `invalid` |
| Set | Family and Goal Restrictions, sensitivities avoid and not | Restrictions plus avoid sensitivities only; current version | fetch failure: throws |
| Live read | toggle a sensitivity's avoid through `ChildStore` | next `restrictionSet()` reflects it with the new version | N/A |
| Cases | every case in `Guardrails/*.yaml` (converted to JSON if simpler) | every step's outcomes, flags and `versionChanged` as written; steps are applied through the real Stores so the version is real | a `needs-model` case is skipped and named in the output |
| Cache | result computed at version 3; set now version 4 | `isValid(for:)` false | N/A |
| Delete Family | Strategies, Restrictions, revisions | none left | N/A |

</frozen-after-approval>

## Code Map

- **Web original (read with `git show archive/web-stack:<path>`, port the logic, do not copy Java style):**
  - `backend/src/main/java/app/littlesteps/ai/domain/PhraseMatcher.java`: normalisation, "no/don't/avoid/never" lead-ins, list splitting, plural endings, short forms, descriptive sensitivities.
  - `backend/src/main/java/app/littlesteps/ai/domain/DefaultGuardrail.java`: outcomes and flags.
  - `ai/api/Guardrail*.java`: the item, scope and decision shapes.
  - `goals/domain/FamilyRestrictionLookup.java`, `child/api/AvoidSensitivities.java`: the set.
- `ios/LittleStepsTests/Guardrails/` -- the three case files and their README (the format). Update the README to say the cases now run, and how.
- `ios/LittleSteps/Services/GoalStore.swift` -- extend it; reuse `GoalSource`, `requireFamily`, `appendRevision`, the trimmed `originalText` check and the throwing fetches. `ChildStore` keeps owning sensitivities: `restrictionSet()` only reads them.
- `ios/LittleSteps/Domain/GoalOrigin.swift` -- reuse for item origins. The case files' `ai_suggested` maps to `aiSuggested`.
- `ios/LittleSteps/Shared/Copy.swift`, `Resources/Localizable.xcstrings`, `ios/LittleStepsTests/CatalogTests.swift`, `ToneTests.swift` -- how copy keys are added and checked.
- `ios/project.yml` -- if the test target needs the case files as resources, add them there (XcodeGen), not in the generated project.
- Tests: copy the `GoalStoreTests` helper.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Domain/Guardrail.swift` (plus `PhraseMatcher.swift` if cleaner) -- `GuardrailItem` (id, kind: `activity`/`planItem`/`prepCard`/`coachTip`, origin, text), `GuardrailScope` (`family`, `goal(UUID)`), `RestrictionSet`/`RestrictionEntry`, `GuardrailDecision` (itemID, outcome `keep`/`drop`, flags, matchedEntryIDs), `GuardrailResult` (version, decisions, `isValid(for:)`), `Guardrail.check`.
- [x] `ios/LittleSteps/Models/Strategy.swift`, `Restriction.swift`, `StrategyRevision.swift`, `RestrictionRevision.swift`, then `Family` relationships and the V1 `models` list.
- [x] `ios/LittleSteps/Services/GoalStore.swift` -- `createStrategy`, `editStrategy`, `createRestriction`, `editRestriction`, `retireRestriction`, reads `strategies(for:)`, `restrictions(for:)` (a Goal, or Family-level), and `restrictionSet()`. `AuditKind` gains `strategySaved`, `restrictionSaved`, `restrictionRetired`.
- [x] `ios/LittleSteps/Shared/Copy.swift` and the catalog -- the conflict flag copy, plus a "check unavailable" line ("couldn't check this against your Restrictions — check with your therapist"), with tone and catalog tests passing.
- [x] `ios/LittleStepsTests/GuardrailCaseTests.swift` -- loads every case file and runs each case as a parameterised test. Each step builds its Restrictions and sensitivities through `GoalStore` and `ChildStore`, adding, editing or retiring relative to the previous step. It maps `goal: a/b` to two Goals and `lookup: throws` to `nil`, then asserts outcomes, flags and `versionChanged`.
- [x] `ios/LittleStepsTests/GuardrailTests.swift`, `RestrictionStoreTests.swift` -- the matrix rows not covered by the cases, plus pure `Guardrail` unit tests (scope filtering, prescribed never dropped, AI fail-closed, cache validity).
- [x] READMEs -- `Domain/`, `Models/`, `Services/`, `LittleStepsTests/Guardrails/README.md`.

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including every guardrail case, and `AppContainerTests` still sees one schema version.
- Given the real source tree, when `ArchitectureTests` runs, then it reports no violations (Guardrail in `Domain` imports only Foundation).
- Given a Release build, when it is built, then it succeeds with no warnings.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | edge, blind | singular and plural give different stems ("headaches"/"headache", "prizes"/"prize", "potatoes"/"potato", "knives"/"knife"), so a Restriction misses items | high | `PhraseMatcher.singular`: `ches`/`zes` drop `es`, the singular keeps its `e`; `oes` and `ves` are not handled. A missed match shows an item the care team said to avoid | patch |
| 2 | edge | `RestrictionEdit` defaults `goalIDs` and `avoidTerms` to `[]`, so a wording edit can silently make a Goal Restriction Family-level and drop its avoid terms | medium | `GoalStore.swift` `RestrictionEdit` has defaults and `editRestriction` writes them as given | patch |
| 3 | verification-gap | most `PhraseMatcher` lead-ins, descriptive lead-ins, semicolon/newline splits and curly apostrophes are untested | medium | only `singularEndings` and the 18 cases test matching; emptying `avoidBeforeNot` passes every test | patch |
| 4 | verification-gap, blind | edit-time Goal attach rules untested (closed or unknown Goal added; an already-attached Goal that closed) | low | only `create*` paths are tested | patch |
| 5 | verification-gap | `createRestriction` with an unknown member source untested | low | the only Restriction source test fails at the Caregiver guard | patch |
| 6 | edge, blind, verification-gap | `strategies(for:)`/`restrictions(for:)` turn a fetch error into "none" | medium | `try?`; the spec requires throwing fetches, and "none" is the unsafe reading | patch |
| 7 | edge, blind, edge-claim | `loadCases` drops an undecodable file; counts are hard-coded against the README | low | `try?` per file; `count == 18`; the README says adding a case needs no code change | patch |
| 8 | edge | unknown origin/kind/scope strings in a case fall back silently | low | `default:` branches return a value; a typo would pass for the wrong reason | patch |
| 9 | blind | nothing builds a `GuardrailResult`, so callers pair decisions and versions by hand | low | `check` returns decisions only; one helper removes the mismatch | patch |
| 10 | blind | Domain README stale; CONTRIBUTING names a `check-with-therapist` flag that does not exist | low | the lines are in the diff | patch |
| 11 | edge | the `ie` → `y` rule can join unrelated words ("tie"/"ty") | low | over-matching drops items, the safe direction; both sides use one function | reject |
| 12 | edge | "and"/"or" inside one noun phrase ("rock and roll") splits into words | low | over-dropping is the safe direction; an avoid term is the workaround (web behaviour) | reject |
| 13 | edge | irregular plurals ("children", "mice") | low | needs a word list; rare in Restrictions; over-matching avoid terms cover it | reject |
| 14 | edge | an entry with no phrases is silently unmatched | false | Restriction text is validated non-blank, and a text made only of avoid words keeps its words (case "never silently ignored") | reject |
| 15 | edge | the case runner's retired-slot logic cannot revive a retired Restriction | low | test harness only; no case does it | reject |
| 16 | blind | a `needs-model` case prints SKIPPED and passes | low | no case has the tag; the spec asks only that it is named | reject |
| 17 | blind | case files are found through `#filePath` | low | the same pattern as `CatalogFile`; tests run on the simulator from the source tree | reject |
| 18 | blind | retire writes an `edited` revision | low | the audit kind `restrictionRetired` is distinct; `RevisionKind` has no retire case and adding one changes 27.1 | reject |
| 19 | blind | a no-op `editRestriction` bumps the version | low | it only invalidates caches (the safe direction) | reject |
| 20 | blind | a thrown fetch inside `restrictionSet()` is untested | low | needs fault injection into SwiftData fetches; the throw is a plain `try` | reject |
| 21 | blind | no length or count limits on Restriction input | low | input limits belong to the forms (Epic 6) | reject |
| 22 | blind | the Family scope ignores Goal-level Restrictions | false | the frozen rule and the case "a Goal-level Restriction applies to its Goal only"; items tied to a Goal use that Goal's scope | reject |
| 23 | blind | no verification evidence in the spec | false | recorded in the changelog in the reporting step | reject |
| 24 | edge-claim | an avoid term "used as given" is still tokenised | low | tokenising is how both sides compare; the CONTRIBUTING line means "not split into a list" | reject |
| 25 | edge-claim | the 26.1 changelog still says the cases are not compiled | false | a historical record of that story | reject |

## Design Notes

Matching uses both `originalText` and `caregiverText`, so a Caregiver's rewording can only add matches, never remove the therapist's.

The version is the cache key: any Restriction or "avoid" change moves it in the same save, so a result computed before the change can never be mistaken for a current one.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/r.xcresult` -- expected: all tests pass (`xcrun xcresulttool get test-results summary`)
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` -- expected: succeeds with no warnings
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass

## Implementation Notes

- **Cases converted to JSON.** The three YAML case files became JSON (same content, same names, `git rm` of the YAML) because Swift has no YAML reader without a package. No expectation was changed. `project.yml` keeps `Guardrails/**` excluded from the test target; `GuardrailCaseTests` reads the files from the repository by path, like `CatalogFile`, so nothing is bundled.
- **Restriction wording is write-once**, so a case step that changes a Restriction's text is run as retire plus create (the version still changes); steps that change only avoid terms or Goals run as `editRestriction`.
- **Copy** keys are `flag.restrictionConflict` and `flag.checkUnavailable`, capitalised at the start ("Conflicts with a recorded Restriction — check with your therapist", "Couldn't check this against your Restrictions — check with your therapist"). `GuardrailFlag.text` (in `Shared/Copy.swift`) reads them. `CatalogTests` counts went from 111 to 113 keys.
- `restrictions(for:)` returns retired Restrictions too (`isRetired`); `restrictionSet()` leaves them out. `editRestriction` always bumps the version by 1, even if nothing changed. Editing a retired Restriction is `invalid`.
- On edit, only newly attached Goals must be open; Goals already attached may have closed since. A Strategy edit with no Goals is `invalid`.
- An item with origin `parentProposed` is treated like `curated` (dropped on a match or when unavailable).
- `PhraseMatcher.singular` is a canonical stem, stricter than the web version: after the plural ending goes it drops a trailing "e" and turns a trailing "f" into "v", so "headaches"/"headache", "potatoes"/"potato", "knives"/"knife" and "leaves"/"leaf" agree. The lead-in word lists are reduced the same way. Stems are for comparison only and may make two words equal (safe direction).
- `restrictions(for:)` and `strategies(for:)` throw; `RestrictionEdit` has no defaults for `goalIDs` and `avoidTerms`; `Guardrail.result(items:restrictions:scope:)` builds a `GuardrailResult` (a `nil` set gives version -1, never valid).
- The web Guardrail's per-Family match cache and its `check-with-therapist` flag are not ported; the scope step is a fail-closed drop for AI items until Epic 13.
