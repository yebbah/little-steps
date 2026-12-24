# Changelog: Story 3.2, Create the Family and your display name

| | |
|---|---|
| Story | 3.2, issue #220 |
| Epic | 3, First launch, consent and the Family on this phone |
| Branch | feature/epic-3-issue-220-create-family |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-25 |
| Security report | [story-3-2-create-the-family-and-your-display-name.md](../security-reports/story-3-2-create-the-family-and-your-display-name.md) |

## Summary

A fresh install now goes from the consent cards to the Family step, then to Today:

1. The Family step asks only for a display name.
2. "Continue" creates the Family and the Caregiver in one save, using the consent held in memory.
3. Today shows "Let's add your first goal." until Goals exist.

Settings now lets the Caregiver change their display name and the week start.

If the app is closed before "Continue", nothing is kept, and the next launch starts at the cards.

## Added

- **Domain:**
  - The `familyStep` case in `ConsentGate.decide(_:held:)`.
  - `DisplayName.validate`, which:
    - trims the name and collapses whitespace;
    - drops invisible characters;
    - requires a name of at most 40 characters.
  - `AuditKind.displayNameChanged`.
- **Services:**
  - `FamilyStore.createFamily(displayName:consent:)`, which takes the held consent's version and time and refuses a version that is not current;
  - `FamilyStore.setDisplayName(_:)`, which returns whether it saved;
  - `FamilyStore.consentGate(held:)`;
  - `GoalStore.goalCount`.
- **Features:**
  - `FamilyStepModel` and `FamilyStepView`: "Your name", with field errors, submit on Return, and the status line when a save fails.
  - `SettingsModel`, which holds the Settings logic: the prefill, the week-start choices, the change handling, and which status line to post.
  - `TodayContent.introKey(goalCount:)`.
- **Catalog:** the Family step, the name errors, the Settings sections, the weekday names, and the save-failure lines.

## Changed

- **`createFamily`:** both overloads write `consentGiven` as well as `familyCreated`, and validate the name in the store.
- **`RootView`:**
  - holds the consent in memory for this launch only;
  - shows the Family step after "I agree";
  - decides the route again after a Family is created, including when one already exists.
- **Settings:** a display name section, hidden when this phone has no Caregiver, and a week start section with Monday and Sunday, plus the day stored when the screen opened.
- **READMEs:** `ios/README.md` has a "First launch" section, and `Features/README.md` covers the Family step, Today and Settings. The root `README.md` was reviewed and needs no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. The display name is the only personal detail asked for. Details are in the [security report](../security-reports/story-3-2-create-the-family-and-your-display-name.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Launch with `-inMemoryStore` to see first launch on every run | `ios/README.md`, "First launch" |
| Release | None | None |
| Deployment | None | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`. A simulator that already holds a store from an earlier run keeps it. Use `-inMemoryStore`, or delete the app, to see first launch.

## Tests

- **New positive tests:**
  - **Routing:** the gate covers every matrix row, and a relaunch without a held consent starts at card 1.
  - **Creating the Family:** Continue creates the Family, the Caregiver, the local Caregiver ID and both events, with the held consent time.
  - **Settings:**
    - the name is prefilled;
    - a rename writes the event, and an older event still finds the new name through the Caregiver ID;
    - the same name saves nothing and posts nothing;
    - the week start covers the change, the stored other day and an unknown stored value.
  - **Today:** the first-run line shows until Goals exist.
  - **Demo:** demo mode opens the tabs, with "Demo caregiver".
- **New negative tests:**
  - an empty, over-long or invisible name is refused at the step, in Settings and in the store;
  - a held consent whose version is not current is refused;
  - a failed create leaves nothing behind;
  - a failed rename keeps the old name and writes no event;
  - a Family that already exists routes on instead of failing;
  - Settings with no Caregiver hides the name section.
- **Non-regression:** 381 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2); the Release build has no Swift warnings; shell suite ios-project 41 passed.

## Deferred and known issues

- The Story 3.3 tour (#221) will check the first-launch path on screen: cards, then name, then Today with the first-run line.
- #249 will check VoiceOver focus on the "Your name" title.
