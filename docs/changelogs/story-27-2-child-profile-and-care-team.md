# Changelog: Story 27.2, Child Profile and Care Team

| | |
|---|---|
| Story | 27.2, issue #212 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-212-child-profile-care-team |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-27-2-child-profile-and-care-team.md](../security-reports/story-27-2-child-profile-and-care-team.md) |

## Summary

The data model now holds the Child Profile and the Care Team, which is what Plan, Prep and Practice will read. The Child Profile has a nickname and no real name or date of birth. Each sensitivity has an "avoid" flag, and changing one raises the Restriction version that the safety check (Story 27.4) uses. Care Team Members need no name. The Family's Prompt Level list and Status Vocabulary are created with the Family, and each new Care Team Member gets a copy of the Status Vocabulary. Levels and terms are retired, never deleted. There are no screens yet.

## Added

- **Models** (in `LittleStepsSchemaV1`, which has not shipped):
  - `ChildProfile` and its `Sensitivity` records, plus `ChildProfileRevision`;
  - `CareTeamMember` and `CareTeamMemberRevision`;
  - `PromptLevel`, `PromptLevelMapping` and `StatusVocabularyTerm`.

  Deleting the Family deletes all of them.
- **`ChildStore`:**
  - `saveChildProfile` creates or edits the one profile, keeps a revision, and records an audit event.
  - Sensitivities keep their IDs and the order they were entered in.
  - The Restriction version goes up by one only when a sensitivity is added, removed, reworded or has its "avoid" flag changed.
- **`CareTeamStore`:**
  - members: add, which copies the active Family-default terms and adds one blank mapping per active level, and edit, which keeps a revision;
  - Prompt Levels: add, rename, retire, and set a member's wording for a level;
  - Status Vocabulary terms (Family default or per member): add, rename, retire;
  - reads that leave out retired items for new choices.
- **Domain:** `CareRole`, `CareSetting`, `DefaultCareTerms` (the PRD's default lists) and five new `AuditKind` cases.

## Changed

- `FamilyStore.createFamily` also creates the default Prompt Levels and Status Vocabulary, in the same single save.
- `LittleStepsApp` puts `ChildStore` and `CareTeamStore` in the environment.
- The `Domain`, `Models` and `Services` READMEs list the new files. `ios/README.md` and the root `README.md` were reviewed and need no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. Audit events hold IDs, kinds and timestamps only. Details are in the [security report](../security-reports/story-27-2-child-profile-and-care-team.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Write the Child Profile and Care Team only through `ChildStore` and `CareTeamStore` | `ios/LittleSteps/Services/README.md` |
| Release | None | None |
| Deployment | The data store gains the Child Profile and Care Team tables. A store made by an earlier build has a Family without default Prompt Levels or Status Vocabulary; delete the app from the simulator before testing | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - creating the Family seeds 6 Prompt Levels and 4 terms in one save;
  - a first and second Child Profile save chain revisions, and the latest snapshot equals the current fields;
  - the Restriction version goes up for a sensitivity added, removed, reworded or toggled, and stays the same for other edits and for reordering;
  - a new member copies only the active defaults; earlier members are unchanged;
  - retired levels and terms stay readable by ID but are not offered for new choices;
  - member and term audit events carry the right kind and subject;
  - deleting the Family leaves nothing.
- **New negative tests:**
  - a blank nickname, a blank label, and "Other" with no role text write nothing;
  - an unknown sensitivity ID rolls back the whole save;
  - duplicate sensitivity IDs are refused;
  - retiring twice is refused;
  - saving without a Family throws `noFamily`.
- **Non-regression:**
  - 205 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings;
  - shell suite ios-project 29.

## Deferred and known issues

- #240: insert or reorder Prompt Levels in the Family list. Target 2027-03-01.
