---
title: 'Story 3.1: Consent cards'
type: 'feature'
created: '2026-12-24'
status: 'done'
baseline_commit: 'e54581eb7469d9daab482554a72d6c0f6981f3b1'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-03-first-launch-consent.md'
  - '{project-root}/.specs/implementation-artifacts/epic-3-context.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The app has no consent step. A Caregiver must read, in plain words, what is kept on this phone, how on-device AI uses it and how sharing a Summary works, and agree before anything is kept. A new consent version must ask again. Issue #219.

**Approach:**
- Add the consent flow:
  - three cards and "I agree";
  - the "Consent not given" state;
  - a held, in-memory consent for the Family step (Story 3.2);
  - `FamilyStore.recordConsent(version:)` for re-consent.
- The flow's logic sits in a small testable model, not in the views.
- Story 3.1 wires only the re-consent path into the app. A Family with an old consent version sees the cards before the tabs. The fresh-install path (cards, then the Family step) is wired by Story 3.2. Story 3.3 moves the decision into `LaunchRoute`. Until 3.2, a fresh install opens the tabs as it does today.

## Boundaries & Constraints

**Always:**
- **Consent version:** `Consent.currentVersion` is a single constant in `Domain`, set to `"1"`, which matches the demo Family. A Family is current when `family.consentVersion == Consent.currentVersion`. Any other value, including empty, is old.
- **The cards:** three cards, shown one at a time, each full width, with:
  - "n of 3";
  - a heading and a body, both from the String Catalog through `Copy`, each card readable on its own;
  - no checkboxes and nothing pre-ticked.

  Card 1 and 2 have "Next". Card 2 and 3 have "Back". Card 3 has the primary "I agree". The copy:
  1. **What's kept on this phone.** "LittleSteps keeps your family's goals, plans and notes on this iPhone. Nothing is sent to a server, and there is no account to make. Only what you add is kept."
  2. **How on-device AI uses it.** "On iPhones that support it, some suggestions are made by AI that runs on this iPhone itself. Your information isn't sent anywhere for this. Every suggestion is labelled, and nothing is kept until you choose it."
  3. **How sharing a Summary works.** "You can make a Summary to share with your care team. You see it before it goes, and it's only shared when you choose to send it."
- **Accessibility:** VoiceOver focus moves to the card's heading each time a card shows, and the heading has the header trait. "Back" returns to the previous card. "n of 3" is read with the heading. The layout scrolls at AX5, so no text is cut off. It uses the Epic 26 controls, `ScreenTitle` focus pattern and theme tokens.
- **"I agree" with no Family:** the flow returns a `HeldConsent(version, agreedAt)` value through a callback. Nothing is written to the store, and nothing about the Family goes to `UserDefaults`.
- **"I agree" with a Family whose consent is old:** calls `FamilyStore.recordConsent(version:)`. It sets `consentVersion` and `consentedAt` in one save through `StoreContext.perform` and records an `AuditEvent` of the new kind `consentGiven`. No other Family data changes. It refuses with `StoreError.noFamily` when there is no Family, and with `StoreError.invalid("consentVersion")` for an empty version. Recording the version that is already current saves nothing.
- **"Consent not given":** the flow shows it at start when the cards were shown before on this phone but no consent was given. Its copy: "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready." It has a "Read the cards" button that opens card 1.
  - The only thing kept is a device flag, `consentCardsShown` in the `StoreContext` defaults. It is set when card 1 first shows (on appear, never in an initializer) and holds no Family data.
  - A successful "I agree" (held or recorded) clears the flag. So a later new consent version, or a relaunch after the app was killed holding an unsaved consent, starts at card 1, not at "Consent not given".
  - In demo mode it lives in the throwaway suite.
- **Wiring for this story:** `RootView` shows the consent flow instead of the tabs when a Family exists with an old consent version. After `recordConsent` it shows the tabs. Demo mode is unaffected, because the demo Family is current.
- **Save failure:** if `recordConsent` throws, the flow stays on card 3 and the Epic 26 status line shows "Couldn't save your agreement just now. Nothing was kept. Try again."
- **Fail closed:** if the Family cannot be read, the gate shows the cards (it never falls through to the tabs), and "I agree" reports a save failure instead of handing out a held consent.
- **The gate is a pure function:** `RootView` asks one testable decision function whether to show the consent flow or the tabs. It reads the store again after `recordConsent`, without a refresh counter.
- **Copy:** all copy in the catalog passes the tone check, and `CatalogTests` keys are updated.
- `AuditKind.consentGiven` is added. `FamilyStore.createFamily` is unchanged in this story; Story 3.2 adds its `consentGiven` event.

**Never:**
- No Family data written before "I agree". No checkbox, no pre-selection, no timer, no "skip".
- No new launch route outside `RootView` (Story 3.3 owns `LaunchRoute`). No Family step (Story 3.2).
- No hard-coded sentences in views.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| First show | flow model, flag unset | starts at card 1 and sets `consentCardsShown` | N/A |
| Navigate | card 1 → Next → card 2 → Back | back on card 1; Next on 3 is absent, "I agree" present only on 3 | Back on card 1 is absent |
| Left without agreeing | flag set, no consent | starts at "Consent not given"; "Read the cards" → card 1 | N/A |
| Agree, no Family | "I agree" on card 3 | callback gets `HeldConsent("1", now)`; store has 0 Family, 0 AuditEvent | N/A |
| Old version, flag set | Family `consentVersion` "0", `consentCardsShown` true from the first agreement | starts at card 1 (the flag was cleared on agree) | N/A |
| Agree clears the flag | held or recorded agree | `consentCardsShown` false afterwards | N/A |
| Fetch fails | the Family fetch throws | gate shows the cards; agree counts a failure, no held consent | N/A |
| Old version | Family `consentVersion` "0" | `needsConsent` true; agree → `recordConsent("1")` sets version and time, 1 `consentGiven` event, other Family fields and child data unchanged | `recordConsent` throws → the flow stays on card 3 and shows the Epic 26 error status line; nothing saved |
| Current version | Family `consentVersion` "1" | no cards; `recordConsent("1")` writes nothing | N/A |
| No Family | `recordConsent` | throws `noFamily`; nothing saved | N/A |
| Empty version | `recordConsent("  ")` | throws `invalid("consentVersion")` | N/A |
| Demo | Debug `-demo-data` | tabs, no cards | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Domain/` -- add `Consent.swift` (`Consent.currentVersion`, `Consent.isCurrent(_:)`). Foundation only. `AuditKind.swift` gains `consentGiven`.
- `ios/LittleSteps/Services/FamilyStore.swift` -- add `recordConsent(version:)` next to `setWeekStart`, using the same `store.perform` and `store.audit` pattern. Add `needsConsent` (a Family exists and its version is not current).
- `ios/LittleSteps/Services/StoreContext.swift` -- the `defaults` it holds. Add `consentCardsShown` next to `localCaregiverID`.
- `ios/LittleSteps/Features/Consent/` (new) -- `ConsentFlowModel.swift` (an `@Observable` model: step = card(n) or notGiven, `next`, `back`, `readAgain`, `agree`), `ConsentFlow.swift`, `ConsentCard.swift` and `ConsentNotGivenView.swift`.
- `ios/LittleSteps/App/RootView.swift` -- the re-consent gate before `AppShell`. Keep the Debug gallery, data screen and demo label behaviour.
- `ios/LittleSteps/Shared/Copy.swift`, `Resources/Localizable.xcstrings`, `CatalogTests`, `ToneTests`.
- `ios/LittleSteps/Shared/Surfaces/ScreenTitle.swift` and `StatusLine.swift` -- focus and error patterns.
- `ios/LittleStepsTests/FamilyStoreTests.swift` (or the existing test for FamilyStore) and `StoreContextTests.keptContainers` -- test helpers.
- `ios/LittleSteps/Features/README.md` -- list `Consent/`.

## Tasks & Acceptance

**Execution:**
- [x] `Domain/Consent.swift` and `AuditKind.consentGiven`.
- [x] `FamilyStore.recordConsent(version:)` and `needsConsent`. Add `StoreContext.consentCardsShown`.
- [x] `Features/Consent/`: the model and the views.
- [x] `RootView`: the re-consent gate.
- [x] Catalog and `Copy`: card headings and bodies, "n of 3" as a format key, Next, Back, I agree, the "Consent not given" text and "Read the cards".
- [x] `ios/LittleStepsTests/ConsentTests.swift`: every matrix row except Demo, which is tested through the `RootView` decision function if one is extracted, otherwise left to the 3.3 tour. Plus the store tests.
- [x] `Features/README.md` lists `Consent/`. `ios/README.md` reviewed.

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including `ConsentTests`, `CatalogTests`, `ToneTests` and `ArchitectureTests`.
- Given a Debug build with an existing Family whose consent version is old, when it launches, then the cards show before the tabs, and "I agree" opens the tabs. This is checked by unit tests on the gate, and the tour comes in 3.3.
- Given a Release build, when it is built, then it succeeds with no Swift warnings.

## Spec Change Log

- 2026-12-24, after review (rows 1, 2, 4, 5, 9, 10): the flag is cleared on a successful agree, which matches the epic rule that a killed app holding an unsaved consent starts at the cards and that a new version shows the cards. The flag is set on appear, not in an initializer. The gate fails closed and is a tested pure function. Card 2 no longer names a brand or assumes the phone supports on-device AI. The save-failure sentence is now in the spec. Four matrix rows were added. Approved by the maintainer's standing delegation ("take ownership").

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | edge, blind | the flag is never cleared, so re-consent after a version bump opens "Consent not given" | high | `ConsentFlowModel.init` checks only the flag; every Family that agreed after 3.2 would have it set | patch (spec + code) |
| 2 | builder, blind | killed after "I agree" shows "Consent not given", but the epic says start at the cards | medium | same one-way flag | patch (same fix) |
| 3 | blind, verification-gap, edge | the `RootView` gate has no test; the refresh counter is fragile | medium | no test references `RootView`; `family` is a computed fetch, not observed | patch (pure gate function + tests) |
| 4 | edge, blind, verification-gap | the flag is written in the model initializer, which SwiftUI may run more than once | medium | `State(initialValue:)` is evaluated on every `ConsentFlow.init` | patch (set on appear) |
| 5 | edge | a failed Family fetch reads as "no Family", so the gate is skipped and agree hands out a held consent | medium | `family` uses `try?` | patch (fail closed) |
| 6 | blind | `onHeld` and `onRecorded` default to no-ops | low | a forgotten callback silently drops the consent | patch (required) |
| 7 | blind | weak tests: a trivially-true assertion, `goalsBefore` counts Prompt Levels, an unused parameter | low | read in `ConsentTests.swift` | patch |
| 8 | blind | the epic context says the cards start again; the story persists a flag | low | the story's acceptance criteria ask for "Consent not given" on reopen; the flag is device state with no Family data. Epic context wording updated | patch (doc) |
| 9 | blind | card 2 names Apple Intelligence and assumes the phone supports it | medium | the app uses only the on-device model, but older iPhones have none | patch (copy) |
| 10 | blind | `consent.saveFailed` is not in the spec | low | added to the spec | patch (doc) |
| 11 | verification-gap, blind | the focus move and the error line are not verified | medium | view behaviour; needs the UI tour | defer (#249, Story 3.3 tour) |
| 12 | edge | Debug `-screen gallery`/`data` bypass the gate | low | development aids launched on purpose; Debug only | reject |
| 13 | edge | the flow is stranded when the Family is already current | false | `recordConsent` returns without throwing, then `isAgreed` and `onRecorded` run | reject |
| 14 | edge, verification-gap | `recordConsent` trims, `needsConsent` does not | low | the only caller passes the constant; a stored padded version is treated as old, which is safe | reject |
| 15 | blind | "delete everything" (Epic 17) does not reset the flag | false | after row 1 the flag is false once anyone has agreed | reject |
| 16 | blind | the combined element reads "n of 3" before the heading | low | the spec requires only that it be read with the heading | reject |
| 17 | blind | the new strings are not shown to pass the tone check | false | `ToneTests` runs over the whole catalog | reject |
| 18 | blind | no changelog, security report or triage yet | false | written in later workflow steps | reject |

## Design Notes

- The `consentCardsShown` flag is device state, not Family data. It holds no personal detail, and it is the only way to tell "first time" from "left without agreeing".
- Story 3.2 will call the flow with a `HeldConsent` and pass it to `createFamily`. Story 3.3 will route on `(family, needsConsent, heldConsent, cardsShown)`.
