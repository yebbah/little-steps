---
title: 'Story 27.5: Curated content in the app'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '6573a173340ac5845ad9dec072a37c2734382ee1'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-27-4-strategies-restrictions-and-the-guardrail.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/LittleSteps/Resources/Content/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** Prep and Coach Tips need Activities, Cues and Coach Tips on the phone, with no AI and no connection. `Resources/Content/` is empty: the web version never wrote curated content (its `content/` folder was a placeholder). Nothing loads content or checks it against the Restrictions. Issue #215.

**Approach:**
- Write an invented, generic starter library as JSON under `Resources/Content/`. It covers the six Domain families in DESIGN.md: joint attention, communication, motor and imitation, play, regulation, sensory.
- Add `ContentLibrary`, which reads the bundle once and returns only items that passed `Guardrail.check` against the current Restriction set (AD-3, AD-10, AD-15).
- A qualified professional reviews the library before v1 is used with real routines: deferred as #244 (FR-8).

## Boundaries & Constraints

**Always:**
- **Items (FR-8, PRD glossary):**
  - An **Activity** has `slug`, `contentVersion` (Int ≥ 1), `title`, `domain` (a Domain name that maps to its family through the existing `Theme` Domain mapping), `goalDomains` (≥ 1), `purpose`, `materials` (≥ 0), `minutes` (2–10), `steps` (≥ 2), `variations` (≥ 1), `cues` (2–3), `coachTipSlugs` (≥ 1, each an existing tip), and `observe` (what to watch for).
  - A **Cue** has `slug`, `contentVersion` and `text` (short, memorable).
  - A **Coach Tip** has `slug`, `contentVersion`, `text`, `goalDomains` (≥ 1) and `when` (`afterMark`, `ifItGetsHard`, or both).
- **IDs (AD-3):** `id` = UUIDv5 of the slug under one fixed namespace UUID declared in `Domain`. Slugs are unique across all item types, and lowercase kebab-case.
- **Content rules:**
  - Invented and generic: no real people, children, families, places, brands or dates of birth.
  - Play-based, with everyday household materials.
  - No medical, diagnostic or dietary instructions.
  - No food as material.
  - No hand-over-hand or physical prompting as a step.
  - Every text passes `Tone`.
  - Plain, warm, short sentences.
- **Library size:** at least 3 Activities per Domain family (≥ 18), and at least 12 Coach Tips.
- **`ContentLibrary`:**
  - Reads the bundle once (lazily, then cached in memory) and is read-only.
  - It is given a live Restriction source: a closure that returns `GoalStore.restrictionSet()`, called on every read. A throw means unavailable, so every curated item is dropped.
  - Each read takes a `GuardrailScope`.
  - An Activity is checked as one Guardrail item whose text joins its title, purpose, materials, steps, variations and Cue texts. A Coach Tip is checked on its own text. Both are origin `curated`.
  - Curated content is never written to SwiftData.
- **Content separate from code:** item text lives only in the JSON, not in the String Catalog or Swift.

**Never:**
- No screens, no `LibraryStore` (favourites, hidden, Plan come later), no AI, no `-demo-data` (27.6).
- No content that reads as clinical advice, therapy instruction, or a diagnosis.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Load | the bundled files | every Activity, Cue and Tip decoded; IDs = UUIDv5(slug) | a decode failure in a test fails naming the file |
| UUIDv5 | the RFC 9562 example (DNS namespace, "www.example.com") | `2ed6657d-e927-568b-95e1-2665a8aea6a2` | N/A |
| Duplicate slug | two items share a slug (planted in a test) | validation reports it | test fails |
| Missing field / bounds | an Activity with 1 Cue, 0 steps, `minutes` 15, or an unknown tip slug (planted) | validation reports each | test fails |
| Tone | an item text with "Great job!" (planted) | validation reports it | test fails |
| Real library | the shipped files | validation reports nothing; ≥ 3 Activities per family, ≥ 12 tips | N/A |
| No Restrictions | empty set | all Activities returned for the scope | N/A |
| Restriction match | a Family Restriction "No bubbles" and an Activity whose materials include bubbles | that Activity is not returned; others are | N/A |
| Goal scope | a Goal Restriction for Goal A | dropped for `.goal(A)`, returned for `.goal(B)` | N/A |
| Unavailable | the source throws | no curated item returned | N/A |
| Read once | many reads | the bundle is parsed once | N/A |
| Store untouched | after reads | no SwiftData inserts | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Domain/Guardrail.swift` -- `GuardrailItem`, `GuardrailScope`, `RestrictionSet`, `Guardrail.check`. Reuse; do not change matching.
- `ios/LittleSteps/Services/GoalStore.swift` -- `restrictionSet()` throws. The app wires `ContentLibrary(restrictions: { try goalStore.restrictionSet() })`.
- `ios/LittleSteps/Shared/Tone.swift` -- the tone check used by `ToneTests`. Reuse it for content validation.
- `ios/LittleSteps/Shared/Theme/DomainTint.swift` -- the Domain name → family mapping. Each Activity `domain` must map to a family other than `other`; a test asserts it.
- `ios/project.yml` -- `Resources/Content/*.json` must be in the app bundle. Check how `Resources` is included now; add a build rule only if needed.
- `ios/LittleStepsTests/GuardrailCaseTests.swift` -- the pattern for loading JSON with a named failure.
- CryptoKit (`Insecure.SHA1`) is an Apple framework and allowed in `Services`. `Domain` keeps only Foundation, so the namespace constant lives in `Domain` and the hashing in `Services`.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Domain/ContentItems.swift` -- `CuratedActivity`, `CuratedCue`, `CoachTip` (Decodable, with computed `id`), `CoachTipWhen`, `ContentNamespace.uuid`, and a pure `ContentValidator.problems(in:) -> [String]` (every rule in Boundaries, taking a tone predicate so `Domain` stays Foundation-only).
- [x] `ios/LittleSteps/Services/ContentLibrary.swift`:
  - `UUIDv5.make(namespace:name:)` (CryptoKit).
  - `ContentLibrary` (`@MainActor`, `@Observable`): `init(bundle: Bundle = .main, restrictions: @escaping () throws -> RestrictionSet)`.
  - `activities(scope:)`, `activities(forGoalDomain:scope:)`, `coachTips(forGoalDomains:when:scope:)`, `activity(id:)` (also Guardrail-checked; nil when dropped), and `cues(of:)`.
- [x] `ios/LittleSteps/Resources/Content/activities.json`, `coach-tips.json` -- the starter library (Cues nested in their Activity with their own slug). Update the folder README: the item format, the content rules, how to add an item, and the professional-review note (#244).
- [x] `ios/LittleSteps/App/LittleStepsApp.swift` -- create and inject `ContentLibrary` with the live source.
- [x] `ios/LittleStepsTests/ContentLibraryTests.swift`, `ContentValidationTests.swift` -- every matrix row.
- [x] READMEs -- `Domain/`, `Services/`, `Resources/`.

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes and the shipped library validates with no problems.
- Given the real source tree, when `ArchitectureTests` runs, then it reports no violations.
- Given a Release build, when it is built, then it succeeds with no warnings, and the JSON files are in the app bundle.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | blind | no supervision or safety guidance on water, bubbles, a scarf near the face, small parts | medium | only one water step says "stay close"; the content goes in front of families | patch |
| 2 | blind, edge | `observe` is shown but not Guardrail-checked | medium | `guardrailText` omits it; a Restriction on its words would not drop the Activity | patch |
| 3 | edge | `cues(of:)` returns Cues of an Activity the Guardrail dropped | medium | it takes an Activity value and does not check it | patch |
| 4 | edge, blind | no Guardrail-checked way to resolve an Activity's linked Coach Tips | low | `coachTipSlugs` exist but no read resolves them | patch |
| 5 | edge, edge-claim | reads default to `.family`, silently skipping Goal Restrictions on a Goal screen | medium | `applies` ignores Goal entries for `.family`; a forgotten argument under-drops | patch |
| 6 | blind, edge | a load failure caches an empty library that looks like "everything restricted" | low | `content` caches the empty bundle; no flag | patch |
| 7 | blind, edge, edge-claim | `goalDomains` values are not validated | low | a typo silently hides an item from Domain lookups | patch |
| 8 | edge | duplicate `coachTipSlugs` or `goalDomains` pass | low | no set check; direct correction | patch |
| 9 | blind, edge, edge-claim | `sizeProblems` misses a family with no Activities | low | `perFamily` is built from existing Activities | patch |
| 10 | blind, edge, verification-gap, edge-claim | the food check is a substring match on materials only | low | "rice" matches "price"; food in steps passes | patch |
| 11 | blind, edge | banned phrases miss whitespace and hyphen variants and close wordings | low | exact `contains`; "take their hand" passes | patch |
| 12 | verification-gap | Goal scope untested for tips and `activity(id:)` | low | only `activities(scope:)` is scope-tested | patch |
| 13 | verification-gap | each `guardrailText` part is not pinned | medium | removing variations or Cues passes every test; under-dropping is the unsafe direction | patch |
| 14 | verification-gap | Coach Tip Domain filter half-asserted | low | the test checks `when` only | patch |
| 15 | verification-gap | the app's live Restriction wiring is untested | medium | returning an empty set from the app closure passes every test | patch |
| 16 | blind | the namespace UUID and shipped IDs are not pinned | low | a namespace edit would change every ID silently | patch |
| 17 | blind | Goal-domain lookups are exact text; "Speech and language" finds nothing | low | `Services` cannot use the `Theme` mapping; Epic 7 needs a family-level match | defer (#245) |
| 18 | blind | restriction tests depend on shipped slugs | low | they also prove the real library is filtered; the planted-loader tests cover the logic | reject |
| 19 | blind | several Coach Tips are generic; some Domain/`when` pairs have few tips | low | content quality is the professional review's job (#244) | reject |
| 20 | blind | the family key in a test uses `String(describing:)` | low | affects only a message; the counts use the enum | reject |
| 21 | blind | read-once not tested for re-entrant access | false | `@MainActor`, synchronous; no re-entry is possible | reject |
| 22 | edge | IDs are hashed on every read | low | 33 items; SHA-1 is microseconds | reject |
| 23 | edge | a test's error catch could give a vague message | low | it still fails | reject |
| 24 | blind | reports missing; simulator name hard-coded | false | reports come in the reporting step; the simulator is the documented local one | reject |

## Design Notes

An Activity is checked as a whole, so a Restriction that names a material drops the Activity even when the title does not mention it. Over-dropping is the safe direction.

The content is a starting point for families to try, not therapy. The professional review (#244) is the gate before real use.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/r.xcresult` -- expected: all tests pass (`xcrun xcresulttool get test-results summary`)
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` -- expected: succeeds with no warnings; the built `.app` contains `activities.json` and `coach-tips.json`
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass

## Implementation Notes

- `ContentValidator` has two functions: `problems(in:tone:domainFamily:)` (item rules) and `sizeProblems(in:domainFamily:)` (library size), so planted test bundles are not forced to meet the size rules. The optional `domainFamily` closure keeps `Domain` Foundation-only while tests apply the `Theme` mapping.
- `ContentLibrary` has a second internal `init(loader:restrictions:)` for tests (plant a loader, count parses); `init(bundle:restrictions:)` is as specified. `activity(id:)` and the other reads take a `GuardrailScope` defaulting to `.family`. `loadCount` and `unfilteredContent` are exposed for tests.
- Goal Domain lookups (`activities(forGoalDomain:)`, `coachTips(forGoalDomains:)`) compare Domain names case-insensitively. `Services` may not reference `Theme`, so they do not map free Goal text to a family; callers in Features should pass the family's Domain name (one of the six names the library uses). Epic 7 may need a richer match.
- The `id` of each item type is a computed property in an extension in `Services/ContentLibrary.swift` (hashing is CryptoKit); the types themselves are in `Domain/ContentItems.swift`.
- Content rule checks beyond the spec's list (banned-phrase and food-word lists, cue length 80) are heuristics; the professional review (#244) remains the real gate.
- Review round: Activities have an optional `safetyNote`; the validator requires one when the materials mention water, bubble, scarf, cloth, small or card (whole words, plural allowed). Eight shipped Activities have one.
- `guardrailText` now also joins `observe` and `safetyNote`, so a Restriction naming either drops the Activity (over-dropping is the safe direction).
- `cues(of:)` is now `cues(of: UUID, scope:)` and returns Cues only when `activity(id:scope:)` returns the Activity. New `coachTips(forSlugs:scope:)` (Guardrail-checked, given order, unknown or dropped slugs left out). Reads no longer default `scope`. `loadFailed` is true after a failed load.
- Validator: goal domains must map to a family and not repeat, coach tip slugs and `when` entries must not repeat, `sizeProblems` takes the family list and checks all six, food is a whole-word match over materials, steps and variations, and banned phrases are matched from a word start after whitespace and hyphens are normalised (new: take/move/hold hand and arm phrases, "cure").
