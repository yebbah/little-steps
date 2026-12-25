---
title: 'Story 3.2: Create the Family and your display name'
type: 'feature'
created: '2026-12-24'
status: 'done'
baseline_commit: '2f181a4341ca8735ceec0fab2380a12b4df6f3dc'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-03-first-launch-consent.md'
  - '{project-root}/.specs/implementation-artifacts/epic-3-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-3-1-consent-cards.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** After "I agree" there is nowhere to go: a fresh install still opens the tabs with no Family, and nothing is attributed to anyone. A Caregiver who has agreed must create the Family with the name they'd like shown, and be able to change that name and the week start later. Issue #220.

**Approach:**
- The Family step comes after the cards on a fresh install. It asks only for a display name, and "Continue" creates the Family and Caregiver in one save with the held consent. The app then opens Today, which shows its first-run state.
- Settings gains the display name and the week start.
- The gate learns the fresh-install path. Story 3.3 folds it into `LaunchRoute` and adds the tour.

## Boundaries & Constraints

**Always:**
- **Gate:** `ConsentGate.decide(_ read: ConsentRead, held: HeldConsent?)` gains a `familyStep` case:
  - `noFamily` with no held consent → `consent`; `noFamily` with a held consent → `familyStep`;
  - `version(current)` → `tabs`; `version(old)` → `consent`;
  - `unreadable` → `consent`, whatever is held.

  It stays pure and in `Domain`. `RootView` keeps the held consent in `@State`, in memory only for this launch. `onHeld` stores it and re-decides the route; nothing goes to `UserDefaults` or the store. A killed app loses it, so the next launch starts at the cards (the 3.1 flag was cleared on agree).
- **Family step screen** (`Features/Consent/FamilyStepView.swift` with a small testable `FamilyStepModel`):
  - title "Your name" (header, takes VoiceOver focus on appear);
  - one `LabeledTextField` labelled "Your name, as your family will see it", with the hint "A first name, or Mum or Dad, is fine.";
  - a primary "Continue".

  No email, no surname field, no week-start field. The name is trimmed. It is required and at most 40 characters. Empty shows the field error "Add a name to continue."; over 40 shows "Use 40 characters or fewer." In both cases nothing is saved.
- **Continue** calls `FamilyStore.createFamily(displayName:consent:)`, a new overload taking the `HeldConsent`. The existing `createFamily(displayName:consentVersion:)` keeps working for demo data and tests. In one save it:
  - creates the Family (week start Monday) and the Caregiver;
  - sets `consentVersion` and `consentedAt` from the held consent (`agreedAt`);
  - writes `AuditEvent`s `consentGiven` and `familyCreated` (same save, same time);
  - remembers the local Caregiver ID.

  Both overloads now write `consentGiven`. On success the route re-decides to `tabs`. On a throw (including `familyExists`) the step stays, with the error status line "Couldn't create your family just now. Nothing was kept. Try again.", and the store holds no Family or Caregiver.
- **Today first run:** `TodayScreen` shows "Let's add your first goal." (the existing `empty.firstGoal` key) when the Family has no Goals, and its current intro otherwise. The decision is a tested function, not inline in the view.
- **Settings:** above the theme choice, two new sections:
  - **Display name:** a `LabeledTextField` prefilled with the current Caregiver's name, and "Save name". `FamilyStore.setDisplayName(_:)` trims and validates with the same rules and errors, updates `Caregiver.displayName` in place in one save, and records the new `AuditKind.displayNameChanged`. An unchanged name saves nothing. After saving, the status line shows "Name saved." Records keep the Caregiver ID, so every attribution shows the new name; a test proves an older audit event resolves to the new name through the ID.
  - **Week starts on:** `ChoiceChips` with Monday and Sunday, plus the stored day if it is another one. Choosing calls the existing `FamilyStore.setWeekStart`, and the status line shows "Your week will start on %@ from next week."
- **Store-side rules:** both `createFamily` overloads validate the name with `DisplayName.validate`, the same rules as the step and Settings. `createFamily(displayName:consent:)` refuses a held consent whose version is not current. `DisplayName.validate` turns internal newlines and runs of whitespace into single spaces, and treats a name with no visible characters as empty.
- **Already created:** if Continue gets `familyExists`, the route is decided again instead of leaving the person stuck on the step.
- **Settings logic in a model:** the prefill, the week-start options (Monday, Sunday, and the day stored when the screen opened), the week-start change, and which status line to post are in a small testable model or pure functions. "Name saved." is posted only when something was saved. The name section is hidden when this phone has no Caregiver. Choosing a day is compared with the stored value, so an unknown stored value can be repaired.
- **Copy:** all from the String Catalog through `Copy`, passing the tone check. `CatalogTests` keys are updated.
- **Demo:** `-demo-data` still opens the tabs, because the demo Family is current. With demo data, Settings shows "Demo caregiver".

**Never:**
- No Family data before "Continue". No half-made Family or Caregiver after a failure. No email or surname.
- No `LaunchRoute` or tour changes (Story 3.3). No Child Profile or Goal steps (Epics 4 and 5).

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Fresh install | no Family, nothing held | gate `consent` | N/A |
| Agreed | no Family, held consent | gate `familyStep` | N/A |
| Continue | name "  Sam  ", held ("1", t) | 1 Family (Monday, version "1", consentedAt t), 1 Caregiver "Sam", local Caregiver ID set, events `consentGiven` then `familyCreated`; gate `tabs` | N/A |
| Empty name | "   " | field error "Add a name to continue."; store empty | N/A |
| Long name | 41 characters | field error "Use 40 characters or fewer."; store empty | N/A |
| Create fails | `createFamily` throws | step stays, status line shown; 0 Family, 0 Caregiver, 0 events | N/A |
| Killed after agree | relaunch, nothing held, flag cleared | gate `consent`, card 1 | N/A |
| Unreadable | fetch throws, held consent | gate `consent` | N/A |
| Today first run | Family, 0 Goals | "Let's add your first goal." | N/A |
| Today with Goals | demo Family | intro text | N/A |
| Rename | "Alex" after "Sam" | Caregiver "Alex", 1 `displayNameChanged`; an earlier event's caregiver ID resolves to "Alex" | empty or > 40: same errors, nothing saved; no Family: `noFamily` |
| Same name | "Sam" again | nothing saved, no event | N/A |
| Week start | choose Sunday | `setWeekStart(.sunday)`; pending from next week | N/A |
| Demo | `-demo-data` | tabs; Settings shows "Demo caregiver" | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Domain/Consent.swift` -- `ConsentGate.decide` gains `held:` and `familyStep`. Add `DisplayName.validate(_:) -> Result` (trim, empty, max 40) here or in its own `Domain` file, shared by the step and Settings.
- `ios/LittleSteps/Services/FamilyStore.swift` -- `createFamily(displayName:consent:)` and `setDisplayName(_:)`. Add `consentGiven` to the existing `createFamily` inside the same `performBootstrap`. `consentGate` takes the held consent.
- `ios/LittleSteps/Domain/AuditKind.swift` -- `displayNameChanged`.
- `ios/LittleSteps/App/RootView.swift` -- `@State heldConsent`, the `familyStep` branch, and re-deciding after `onHeld` and after create.
- `ios/LittleSteps/Features/Consent/` -- `FamilyStepView.swift` and `FamilyStepModel.swift`, following `ConsentFlowModel` (an explicit `start()`, required callbacks, `failureCount` for the status line).
- `ios/LittleSteps/Features/Today/TodayScreen.swift` -- the first-run line. `GoalStore` gives the Goal count; it is already in the environment.
- `ios/LittleSteps/Features/Family/SettingsScreen.swift` -- the two new sections. Use `LabeledTextField` (`errorKey`), `ChoiceChips`, and the `StatusCenter` post pattern already there.
- `ios/LittleSteps/Shared/Copy.swift`, `Resources/Localizable.xcstrings`, `CatalogTests`, `ToneTests`.
- `ios/LittleStepsTests/ConsentTests.swift`, `FamilyStoreTests.swift`, and `StoreContextTests.keptContainers` for test helpers. `ConsentTests` has the failable-save helper.

## Tasks & Acceptance

**Execution:**
- [x] Gate `familyStep` and `DisplayName` validation in `Domain`. Add `AuditKind.displayNameChanged`.
- [x] `FamilyStore`: `createFamily(displayName:consent:)`, `consentGiven` in both overloads, and `setDisplayName`.
- [x] Family step model and view, and the `RootView` wiring.
- [x] The Today first-run decision and line.
- [x] Settings: the display name and week start sections.
- [x] Catalog and `Copy` keys.
- [x] Tests: every matrix row, in `ConsentTests`, `FamilyStoreTests` and a new `FamilyStepTests`. Update any existing test that counts `createFamily`'s audit events.
- [x] READMEs: `Features/README.md` (the Family step under `Consent/`, Settings) and `ios/README.md` (a short "First launch" note: cards, then your name, then Today; and that `-inMemoryStore` gives a fresh install each run).

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including `ArchitectureTests`, `CatalogTests` and `ToneTests`.
- Given a Debug build on a fresh simulator (`-inMemoryStore`), when it launches, then it shows card 1. After "I agree" and a name, it opens Today with "Let's add your first goal.". This is checked by unit tests on the gate and models; the tour comes in 3.3.
- Given a Release build, when it is built, then it succeeds with no Swift warnings.

## Spec Change Log

- 2026-12-24, after review: the store validates names itself, a non-current held consent is refused, and names are normalised. `familyExists` decides the route again. Settings logic moved into a testable model, and the "Name saved." line is posted only after a real save. The two audit events are "same save, same time" instead of "then", because their order is not observable. Approved by the maintainer's standing delegation ("take ownership").

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | edge | `familyExists` leaves the person stuck on the step | medium | the model only bumps `failureCount`; nothing re-reads the gate | patch |
| 2 | edge, blind | the 40-character rule is not enforced by the store | medium | `create` checks only non-empty | patch |
| 3 | edge | a held consent with a non-current version is saved | low | the gate would then show the cards for a new Family | patch |
| 4 | edge, blind | "Name saved." is posted when nothing changed | low | `setDisplayName` returns early, `saveName` posts anyway | patch |
| 5 | edge, blind | Settings shows an empty field and a generic failure with no local Caregiver | low | `currentCaregiver` nil | patch (hide the section) |
| 6 | edge | an unknown stored week start can't be repaired by choosing Monday | low | the comparison is against the defaulted state | patch |
| 7 | edge | the stored other day disappears from the chips after a change | low | options are rebuilt from the new value | patch |
| 8 | edge | newlines or invisible characters pass name validation | low | only trimmed and checked for empty | patch |
| 9 | edge | a field error stays after editing | low | `errorKey` is cleared only on Continue | patch |
| 10 | verification-gap, blind | the Settings logic is untested and lives in view state | medium | no test references `SettingsScreen` | patch (model + tests) |
| 11 | blind | no rename-failure test; in-place rename may not roll back | medium | create has a rollback test, rename has none | patch (test) |
| 12 | verification-gap, blind | "killed after agree" test asserts nothing about card 1 | low | the gate never reads the flag | patch (assert `ConsentFlowModel` starts at card 1) |
| 13 | edge, blind | Today's `goalCount` is not observed | low | computed fetch; no Goals can be created until Epic 5 | patch (re-read on appear) |
| 14 | blind | no Return-key submit on the name field; `hasStarted` is dead | low | read in the diff | patch |
| 15 | blind | previews and other hosts of `TodayScreen` may lack `GoalStore` | low | the environment needs it | patch (check previews) |
| 16 | verification-gap | the order of `consentGiven` and `familyCreated` is not asserted | low | same save, same timestamp; order not observable | patch (doc: spec reworded) |
| 17 | verification-gap, blind | `RootView` routing has no test | medium | wiring only; Story 3.3 moves it into `LaunchRoute` and its tour walks cards → name → Today | defer (Story 3.3, #221) |
| 18 | verification-gap | the view's use of the Today first-run line is untested | low | the decision is tested; seeing it on screen is the 3.3 tour | defer (Story 3.3, #221) |
| 19 | blind | the "Your name" title's VoiceOver focus is unconfirmed | low | view behaviour | defer (#249) |
| 20 | edge | `goalCount` counts archived Goals and hides a fetch error | low | no Goals or archiving exist yet; Epic 5 defines what counts | reject |
| 21 | edge | an unreadable read right after create shows the cards | low | fail closed by design; agreeing again records the current version | reject |
| 22 | edge | a stale held consent after an unreadable read | low | a new agree replaces it | reject |
| 23 | edge | Settings loads once and could show a stale name | low | Settings is the only place that edits the name | reject |
| 24 | edge | hidden audit-count assertions in other suites | false | the full suite passes | reject |
| 25 | blind | `ToneTests` not in the diff | false | `ToneTests` runs over the whole catalog | reject |
| 26 | blind | "Mum or Dad" is locale-specific | low | the catalog is English; the copy comes from the UX | reject |
| 27 | blind | the legacy overload's new `consentGiven` was not decided in the spec | false | the spec says both overloads write it | reject |
| 28 | blind | no evidence of a warning-free Release build | false | verified in the review step | reject |

## Design Notes

- The held consent lives in `RootView` state only, which is what "for this launch only" means.
- Week-start choices are Monday and Sunday, the common ones. Any other stored day stays selectable so it is never hidden.
