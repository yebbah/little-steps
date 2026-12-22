# Changelog: Story 27.1, Family, Caregiver and the write path

| | |
|---|---|
| Story | 27.1, issue #211 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-211-family-caregiver-write-path |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-27-1-family-caregiver-and-the-write-path.md](../security-reports/story-27-1-family-caregiver-and-the-write-path.md) |

## Summary

The data model has its first records: the Family, its Caregiver and the audit log. Every later model (Child Profile, Care Team, Goals, Restrictions) writes through the one path added here, which records who made a change and when, keeps history and saves once. Days and weeks are worked out in one place, which uses the Family's first day of the week. There are no screens yet; first launch (Epic 3) calls `FamilyStore.createFamily`.

## Added

- **Models** (in `LittleStepsSchemaV1`, which has not shipped): `Family`, `Caregiver` and `AuditEvent`. Every stored property has a default and enums are stored as raw strings. Deleting the Family deletes its Caregivers and audit events.
- **Write path** (`Services/StoreContext.swift`):
  - one shared `StoreContext` with autosave off;
  - `perform` nests, and only the outermost call saves;
  - a throw at any depth, even a caught one, rolls everything back;
  - `Attribution` (Caregiver and time) is fixed once per operation.
- **`FamilyStore`:** `createFamily(displayName:consentVersion:)` (one Family per phone), `currentCaregiver` (found by the ID kept on this phone), `setWeekStart` (takes effect the next week) and `calendar`.
- **Revisions** (`Services/Revisions.swift`): `RevisionLog` appends full-snapshot revisions with `basedOnRevisionID`, voids the latest, and reads the latest snapshot.
- **Domain:** `FamilyCalendar` (the only code that buckets days and weeks; each instant uses its own stored time zone), `LocalDate`, `Weekday`, `AuditKind`.
- **Architecture rules:** outside `Services` nothing writes a saved model, and nothing outside `FamilyCalendar` uses `Calendar`.

## Changed

- `LittleStepsApp` creates the one `StoreContext` and `FamilyStore` and puts them in the environment.
- `Prefs` gains `localCaregiverID`.
- The `Domain`, `Models` and `Services` READMEs and `ios/README.md` list the new files. `Services/README.md` states the write-path rule.
- The root `README.md` was reviewed and needs no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. The audit log holds IDs, enum strings and timestamps only. Nothing is logged about the Family. Details are in the [security report](../security-reports/story-27-1-family-caregiver-and-the-write-path.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Write data only through a Store and `StoreContext.perform` | `ios/LittleSteps/Services/README.md` |
| Release | None | None |
| Deployment | The data store now has the Family tables; an empty store from an earlier build opens without a migration | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - a first Family with its Caregiver and audit event in one save;
  - nested saves happen once;
  - attribution is fixed per operation;
  - a revision chain is built by create, edit and void;
  - a snapshot with a fractional-second date round-trips;
  - Monday and Sunday weeks;
  - a week-start change through `FamilyStore` gives the exact effective date, and a later change recomputes it;
  - a late-evening instant buckets to its own local date;
  - every day from 1900 to 2100 round-trips through `LocalDate`;
  - deleting the Family leaves no orphans.
- **New negative tests:**
  - a second Family, blank input, and a failed save (no Caregiver ID kept);
  - no Caregiver, and a week-start change with no Family;
  - a nested failure saves nothing, even when caught;
  - a revision outside `perform`, and voiding twice;
  - signed or non-digit ISO dates;
  - planted context writes, `@Bindable` models, `@Environment(\.modelContext)`, `self.`/`?.` assignments and `Calendar` uses are each caught.
- **Non-regression:**
  - 175 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings;
  - shell suite ios-project 29.

## Deferred and known issues

- #236: recover when this phone's Caregiver ID is lost (app killed mid-create, cleared preferences, or a restore). Target 2027-02-18.
