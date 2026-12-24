---
title: 'Story 27.6: Demo data and the "Demo data" label'
type: 'feature'
created: '2026-12-23'
status: 'done'
baseline_commit: '95911699156ba7d0bdd83496770218407fa105e4'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-27-5-curated-content-in-the-app.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The core loop (Epics 7 to 12) has to be built and tried before first launch and the setup screens exist. Today there is no way to see a believable Family, its Goals and the Guardrail at work without writing records by hand. Issue #216.

**Approach:**
- A Debug-only `-demo-data` launch argument builds an in-memory store and fills it through the real Stores (`DemoData.load`), reusing the Epic 25 demo content.
- A persistent "Demo data" label shows on every screen in demo mode.
- A Debug-only `-screen data` screen lists the records and the Guardrail result for the curated Activities. `LittleStepsTour` checks a dropped item and a flagged item on it.
- All of it is compiled out of Release, and a test proves it.
- This story closes Epic 27: README and release note.

## Boundaries & Constraints

**Always:**
- **Debug only:** `DemoData`, the data screen, the label view and the argument reads sit inside `#if DEBUG`. They live in a folder of Debug-only files that open with `#if DEBUG` and close with its `#endif`, the same rule `deploy/tests/ios-project.test.sh` applies to `Features/Gallery/`. That test is extended to the new folder, with a planted negative case.
- **Demo isolation:**
  - With `-demo-data` the container is in memory, and the on-disk store is never opened.
  - `StoreContext` gets a throwaway `UserDefaults` suite, so the real `localCaregiverID` is never read or written.
  - A test proves both: the container configuration is in-memory, and the standard defaults are untouched after `DemoData.load`.
- **`DemoData.load(...)` writes only through the Stores** (`FamilyStore`, `ChildStore`, `CareTeamStore`, `GoalStore`):
  - **Family and Caregiver:** one Family and one Caregiver, "Demo caregiver", consent version "1".
  - **Child Profile:** nickname "Sunny", age band "5 to 6 years", interests, materials, engagement notes, and two sensitivities: "Loud sudden noises" with avoid, and "Prefers soft lighting" without.
  - **Care Team:** two members.
    - A speech and language therapist (`slp`, clinic), Status Vocabulary Not started / Emerging / Practising / Achieved, with Prompt Level mappings "Show them first" for model and "Word or hint" for verbal.
    - An early years teacher (`earlyInterventionTeacher`, school), Status Vocabulary Introduced / With support / On their own / Mastered.

    The terms replace the copied defaults by retiring them and adding these.
  - **Goals:** a Goal Period for the therapist, with three Goals in different Domains.
    - A Structured Goal: Communication, "Asks for a favourite item using a word or a sign", trials 4 of 5 at the verbal level.
    - A Narrative Goal: Joint attention, "Shares attention with a caregiver during a picture book".
    - A parent-proposed Goal: Motor and imitation, "Copies simple actions during songs", proposed to the therapist.
  - **Strategies:** "Wait a few seconds before offering a prompt" and "Sit face to face, at eye level".
  - **Restrictions:**
    - Family-level: "No hand-over-hand prompting", with avoid term "hand over hand".
    - Goal Restriction on the Joint attention Goal: "No bubbles".
- **Everything is invented and generic.** No real people, children, families, places or dates of birth.
- **Label:** a persistent text label "Demo data" from the String Catalog (through `Copy`), on every screen including the tabs, the data screen and the gallery. It is not colour alone, VoiceOver reads it, and it passes the tone check.
- **Data screen (`-screen data`):**
  - Lists the Child Profile (nickname, sensitivities with avoid), the Care Team (roles and terms), the Goals (`displayText`, Domain, Source, Review Status), the Strategies and the Restrictions.
  - Then the Guardrail section, with one block per scope (Family, and each Goal):
    - each curated Activity with keep or drop;
    - one sample prescribed Activity, "Blow bubbles together", built in `DemoData` as a `GuardrailItem` and never stored. It shows `restrictionConflict` for the Joint attention Goal.
  - Every row has a stable accessibility identifier.
  - Strings shown to the user come from the catalog; record text comes from the data.
- `LittleStepsTour` gains a test that launches with `-demo-data -screen data` and finds the "Demo data" label, a dropped curated Activity ("Bubble watching" under the Joint attention Goal), and the flagged prescribed item.

**Never:**
- No demo code, strings used only by demo or launch arguments in Release (strings in the catalog are fine).
- No writing around the Stores. No real store file in demo mode. No setup screens. No change to the Guardrail.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Demo launch | Debug, `-demo-data` | in-memory container, throwaway defaults, the full demo Family through the Stores | a Store error: log a fault and show the label with an empty store (no crash) |
| Content | after load | 1 Family, 1 Caregiver, profile with 2 sensitivities (1 avoid), 2 members with different terms, 1 open period, 3 Goals (structured, narrative, parent-proposed), 2 Strategies, 1 Family and 1 Goal Restriction | N/A |
| Real store untouched | before and after demo load | standard `UserDefaults` `localCaregiverID` unchanged; container config `isStoredInMemoryOnly` | N/A |
| Guardrail | demo set | Family scope: activities matching "hand over hand" dropped; Joint attention Goal scope: "Bubble watching" dropped and "Blow bubbles together" (prescribed) kept with `restrictionConflict` | N/A |
| Label | demo mode | "Demo data" visible on tabs, data screen and gallery | N/A |
| No demo | Debug without `-demo-data` | no label, normal store | N/A |
| Release | Release build | `DemoData`, data screen, label view and argument reads compiled out; `ios-project.test.sh` folder rule passes and its planted negative fails; the Release binary contains no `DemoData` symbol | N/A |
| Tour | `LittleStepsTour`, demo + data screen | label, dropped and flagged items found | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/App/LaunchOptions.swift` -- add `demoData` (`-demo-data`) inside `#if DEBUG`, like `inMemoryStore`.
- `ios/LittleSteps/App/LittleStepsApp.swift` -- `makeContainer(inMemory:)` is the only container: pass `inMemory: options.inMemoryStore || options.demoData`. Build `StoreContext` with the throwaway defaults in demo mode, and call `DemoData.load` after the Stores exist (Debug only).
- `ios/LittleSteps/App/RootView.swift`, `AppShell.swift` -- the `-screen gallery` pattern; add `data`, and overlay the label in demo mode.
- `ios/LittleSteps/Features/Gallery/` -- the Debug-only folder pattern. Put the new files in `ios/LittleSteps/Features/DemoData/` (every file wrapped in `#if DEBUG`).
- `deploy/tests/ios-project.test.sh` -- the Gallery folder rule (lines ~88–110) and the planted-case style. Extend it to `Features/DemoData/` with one planted failure.
- `ios/LittleSteps/Shared/Copy.swift`, `Resources/Localizable.xcstrings`, `CatalogTests` (key count), `ToneTests`.
- Stores: `FamilyStore.createFamily`, `ChildStore.saveChildProfile`, `CareTeamStore.addMember/retireTerm/addTerm/setMapping`, `GoalStore.startFirstPeriod/createGoal/createStrategy/createRestriction`, `ContentLibrary`, `Guardrail.check`.
- `ios/LittleStepsTour/TourTests.swift` -- how the tour launches the app with arguments and finds elements.
- Epic 25 content (from `git show archive/web-stack:backend/src/main/java/app/littlesteps/{child,careteam,goals}/domain/Demo*Seed.java`) is already summarised in Boundaries. Use the Boundaries values.
- `docs/release-notes/epic-26-iphone-foundation.md` -- the release-note format for `docs/release-notes/epic-27-domain-model-on-device.md`.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Features/DemoData/DemoData.swift` -- `DemoData.load(family:child:careTeam:goals:)` through the Stores. `DemoData.prescribedSample` is the `GuardrailItem` for the flag. `DemoData.makeDefaults()` returns a fresh throwaway suite.
- [x] `ios/LittleSteps/Features/DemoData/DemoLabel.swift` -- the label view and an overlay modifier.
- [x] `ios/LittleSteps/Features/DemoData/DataScreen.swift` -- the data screen.
- [x] `LaunchOptions`, `LittleStepsApp`, `RootView`/`AppShell` -- the wiring. The gallery also shows the label in demo mode.
- [x] `Copy` and the catalog -- "Demo data" plus the data screen's headings and keep, drop and flag words.
- [x] `deploy/tests/ios-project.test.sh` -- the `Features/DemoData/` rule plus a planted failure.
- [x] `ios/LittleStepsTests/DemoDataTests.swift` -- every matrix row except Release and Tour: content counts and kinds, isolation, Guardrail outcomes, and the label only in demo mode (testing the `LaunchOptions` parse).
- [x] `ios/LittleStepsTour/TourTests.swift` -- the demo data screen test.
- [x] `ios/README.md` -- `-demo-data` and `-screen data` (what they do, that they are Debug only, and how to run them). `Features/README.md` lists `DemoData/`.
- [x] `docs/release-notes/epic-27-domain-model-on-device.md` -- the Epic 27 release note in the Epic 26 format (stories 27.1–27.6 with their PRs; deferred #236, #240, #244, #245; how to try it).

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including `DemoDataTests` and `ArchitectureTests`.
- Given `LittleStepsTour`, when it runs locally, then the demo data screen test passes.
- Given a Release build, when it is built, then it succeeds with no warnings, `ios-project.test.sh` passes, and `nm` on the Release binary finds no `DemoData`.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | verification-gap, blind, edge-claim | the isolation tests do not exercise `LittleStepsApp.init`'s choice of container and defaults | medium | the test re-types `inMemoryStore \|\| demoData`; the defaults test uses `StoreContextTests` defaults. Breaking `init` passes every test | patch |
| 2 | edge, blind | `makeDefaults()` falls back to `UserDefaults()` (the standard domain) if the suite cannot be made | medium | silent fallback would let demo write the real `localCaregiverID` | patch |
| 3 | blind, verification-gap | "Release has no demo code" relies on a manual `nm` | medium | only the folder rule is scripted; a stray `DemoData` reference from a non-Debug file would compile into Release unnoticed (it would fail to build, but a non-Debug file referencing the folder is not caught by a test) | patch |
| 4 | verification-gap, blind | the label is verified only by unrun tour tests | medium | the tour never reached a result in the build session | patch (run the tour; record the result) |
| 5 | edge, blind | the data screen shows a failed `restrictionSet()` read as "Dropped" | low | `try?` gives a nil set, and the Guardrail drops curated items when unavailable; the screen does not say why | patch |
| 6 | edge, blind | Guardrail block identifiers can collide for two Goals in one Domain | low | keyed by kebab Domain only | patch |
| 7 | edge | Prompt Levels found by label ("Model", "Verbal") | low | a renamed default makes load throw half-way; ordinal lookup is a direct correction | patch |
| 8 | blind | `criterionPromptLevelID ?? UUID()` | low | a direct correction | patch |
| 9 | edge, blind | the label sits on the root only; presented screens would miss it | low | no sheet or cover exists yet; a documented rule on `demoLabel()` covers future screens | patch (doc) |
| 10 | blind, edge-claim | the release note claims tour and Release checks as verified | medium | the tour was unrun when written | patch (doc, after the tour run) |
| 11 | blind | `ios-project.test.sh` header repeats a sentence; README does not say how to leave demo mode | low | direct corrections | patch |
| 12 | edge, blind | a partial demo load leaves partial records with no visible sign | low | the spec accepts a logged fault without crashing; Debug-only | reject |
| 13 | edge | `allGoals` includes closed periods; Strategies found through Goals only | low | every Strategy has at least one Goal; closed-period Goals are useful on a debug screen | reject |
| 14 | edge-claim | the Family scope drops nothing for "hand over hand" | false | correct: no curated Activity says it; the matrix row describes the rule, which holds | reject |
| 15 | edge-claim | `demoData` property exists in Release | low | always false, same as `inMemoryStore`; only the argument read must be compiled out | reject |
| 16 | blind | catalog tests skip format keys; tone checked only for the label | false | `ToneTests` runs over the whole catalog; missing keys fail `CatalogTests` | reject |
| 17 | blind | tests hard-code counts tied to defaults | low | deliberate: they pin the demo content | reject |
| 18 | blind | README uses a fixed bundle ID and DerivedData path | low | the bundle ID is the project's; the path matches the README's build command | reject |
| 19 | blind | spec tasks unticked, change log empty | false | ticked in this step; `load(today:)` is recorded in Implementation Notes | reject |

## Design Notes

Demo mode reuses every production path: the Stores, `ContentLibrary`, `Guardrail`. What the data screen shows is therefore what real screens will get, with only the source of the records changed.

The Joint attention Goal Restriction "No bubbles" is chosen so that one curated Activity is dropped and one prescribed item is flagged under the same scope, which is the pair the tour checks.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/r.xcresult` -- expected: all tests pass
- `cd ios && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleStepsTour -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/t.xcresult` -- expected: the tour passes, including the demo data screen test
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -derivedDataPath <scratch>/dd -quiet` then `nm <scratch>/dd/Build/Products/Release-iphonesimulator/LittleSteps.app/LittleSteps | grep -c DemoData` -- expected: build succeeds with no warnings; count 0
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass

## Implementation Notes

- **`LittleStepsTour` could not be run to a result in the implementation environment.** Three runs stopped before any test started, with the runner timing out ("Timed out while preparing execution worker", then "Timed out while loading Accessibility"). The two new tour tests (`testDemoDataScreenShowsTheLabelADroppedItemAndAFlaggedItem`, `testTheDemoLabelShowsOnTheGalleryAndNotWithoutDemoData`) compile but are unrun and need a local run.
- `DemoData.load` takes an optional `today:` (the Goal Period start) and returns the records it made (`DemoData.Loaded`), so tests can use them. It is not atomic across Stores: a failure partway leaves the records already saved, and the app logs a fault and carries on.
- The throwaway defaults suite is a uniquely named `UserDefaults(suiteName:)`, cleared when made. The system may leave a small empty preferences file for it on the simulator.
- The Debug-folder script rule is now `rule_debug_folder`, with `rule_gallery` and `rule_demodata` calling it.
- The label is a top safe-area inset on the whole root view, so it pushes content down instead of overlapping a title.
- Catalog: 40 new keys (`demo.label`, `data.*`); `CatalogTests` count is now 153. The release note was written by hand; `deploy/release-notes.sh check` still fails on the secret-scan summary (`build/security/summary.txt`) and the Commit line, which only exist after the PR merges.
