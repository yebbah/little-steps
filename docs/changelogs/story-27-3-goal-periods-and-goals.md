# Changelog: Story 27.3, Goal Periods and Goals

| | |
|---|---|
| Story | 27.3, issue #213 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-213-goal-periods-goals |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-27-3-goal-periods-and-goals.md](../security-reports/story-27-3-goal-periods-and-goals.md) |

## Summary

The data model now holds Goal Periods and Goals.

- **Source and Review Status:** each Goal keeps where it came from. A Care Team Member's Goal is confirmed. A Caregiver's Goal is proposed to a named Care Team Member, and its Review Status only moves forward.
- **Wording:** the original wording of a Goal never changes. Caregiver edits are kept beside it.
- **New Goal Period:** starting one applies a choice to every Goal in a single save: carried over, revised, retired, or new.
- **History:** a revised Goal can be followed back through every earlier version.

There are no screens yet.

## Added

- **Models** (in `LittleStepsSchemaV1`, which has not shipped): `GoalPeriod`, `Goal` and `GoalRevision`. Deleting the Family deletes them.
- **`GoalStore`:**
  - `startFirstPeriod` and `startPeriod`, which takes a lineage choice per Goal and adds new Goals;
  - `createGoal`, `editGoal` and `setReviewStatus`;
  - reads: the open period, a member's periods, the Goals in a period (current and past), a Goal by ID, and `lineage(of:)`.
- **Domain:** `GoalOrigin`, `SourceKind`, `GoalType`, `CriterionKind`, `ReviewStatus`, `Lineage`, `PeriodStatus` and five new `AuditKind` cases.

## Changed

- `LittleStepsApp` puts `GoalStore` in the environment.
- The `Domain`, `Models` and `Services` READMEs list the new files. `ios/README.md` and the root `README.md` were reviewed and need no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. Audit events hold IDs, kinds and timestamps only. Details are in the [security report](../security-reports/story-27-3-goal-periods-and-goals.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Write Goals and Goal Periods only through `GoalStore` | `ios/LittleSteps/Services/README.md` |
| Release | None | None |
| Deployment | The data store gains the Goal tables | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - a Care Team Goal is prescribed and confirmed;
  - a Caregiver's Goal is proposed to a member;
  - an edit keeps the original wording;
  - Review Status moves forward, and may go straight to confirmed;
  - a Criterion keeps its Prompt Level ordinal after the level is renamed or retired;
  - a period change applies every choice in one save;
  - an earlier period that overlaps the new one is shortened;
  - lineage is followed over three periods;
  - past periods still list their Goals;
  - deleting the Family leaves nothing.
- **New negative tests:** each of the following writes nothing:
  - bad dates;
  - a second open period;
  - a closed or wrong period;
  - a missing Criterion or `proposedTo`;
  - an unknown source, member or parent;
  - a parent loop;
  - a changed original wording;
  - a backward Review Status;
  - editing a closed Goal;
  - missing, extra or invalid lineage choices.
- **Non-regression:**
  - 231 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings;
  - shell suite ios-project 29.

## Deferred and known issues

None.
