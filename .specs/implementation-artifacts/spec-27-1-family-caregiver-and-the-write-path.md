---
title: 'Story 27.1: Family, Caregiver and the write path'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: 'c3708124bea379d3e32146fb04e29845c92669fa'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** `LittleStepsSchemaV1` is empty. Nothing defines the Family root, who made a change, or how a save keeps history. Every later Epic 27 model (Child Profile, Care Team, Goals, Restrictions) needs one write path to build on, and needs it before any of them exists. Issue #211.

**Approach:**
- Add `Family`, `Caregiver` and `AuditEvent` to the V1 schema.
- Add one shared `StoreContext` that owns the main `ModelContext`, nesting, attribution and the single save, and a `FamilyStore` on top of it.
- Add a generic revision helper, proved with a test-only aggregate.
- Add `Domain.FamilyCalendar` for all bucketing.
- Add two `ArchitectureTests` rules: no direct writes to saved models outside `Services`, and no `Calendar` bucketing outside `FamilyCalendar`.

## Boundaries & Constraints

**Always:**
- **AD-13:**
  - Every stored property has a default. Enums are stored as raw `String`s with a typed computed accessor; an unknown raw value reads as `nil` and the raw value is kept.
  - `Family` relationships use `.cascade`.
  - Models go in `LittleStepsSchemaV1`. It has not shipped, so this edits V1 and adds no V2.
- **AD-2, AD-3:**
  - Every Family-owned record stores `familyID: UUID` (non-optional, the stable reference used by backups) and has the optional SwiftData relationship to `Family` that the cascade needs. Stores always set both.
  - `id: UUID` is set at creation and never reassigned.
- **AD-4:**
  - `StoreContext` turns autosave off on its context.
  - `perform { attribution in … }` nests. Only the outermost call saves, once.
  - A throw at any depth, even if an outer body catches it, rolls the context back at the outermost call, and the outermost call rethrows the first error.
  - `Attribution` (`caregiverID`, `recordedAt`) is fixed once per outermost call, from an injected clock.
- **Caregiver:** the phone's Caregiver is identified by an ID kept on the device in `UserDefaults` (`Prefs.localCaregiverID`; the `UserDefaults` is injected so tests use their own suite), not by counting Caregivers.
- **AuditEvent:** holds IDs, raw enum strings and timestamps only.
- **AD-7:**
  - `FamilyCalendar` works on local dates: an instant plus the time zone identifier stored with it. An unknown identifier falls back to GMT.
  - The Gregorian calendar is used inside `FamilyCalendar` only.

**Never:**
- No screens.
- No Child, Care Team or Goal models (Stories 27.2 and 27.3).
- No `-demo-data` (Story 27.6).
- No consent UI (Epic 3).
- No background contexts.
- No third-party packages.
- No names or personal data in tests or logs. Use invented values such as "Caregiver A".

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| First Family | empty store; `createFamily(displayName: "Caregiver A", consentVersion: "1")` | one Family (`weekStart` monday, `consentedAt` = now, `restrictionSetVersion` 0), one Caregiver, one `familyCreated` AuditEvent; one save; `currentCaregiver` is that Caregiver | N/A |
| Second Family | a Family exists | nothing written | throws `StoreError.familyExists` |
| Blank input | `displayName` or `consentVersion` empty after trimming | nothing written | throws `StoreError.invalid` |
| Save fails during create | the save throws | rolled back; `localCaregiverID` not stored | rethrows |
| No caregiver | `perform` with no local Caregiver ID, or an ID with no record | nothing runs | throws `StoreError.noCaregiver` |
| Nested failure | outer inserts A, nested `perform` inserts B then throws, outer catches and returns | nothing saved (fresh context sees neither) | outermost rethrows the nested error |
| Revision chain | create, edit, void on the test aggregate | 3 revisions; each `basedOnRevisionID` = the previous; the last is `voided`; the aggregate's `latestRevisionID` = the last | N/A |
| Week start change | Monday weeks; on Wed 2027-01-06 set Sunday | week of Mon 01-04 unchanged (ends Sun 01-10); next week Mon 01-11 to Sat 01-16 (transition); then weeks start Sunday 01-17 | N/A |
| Near midnight | 2027-01-04T23:30 in `Pacific/Auckland` | bucketed to Auckland's local date, not the device's | unknown zone → GMT |
| Delete Family | Family with Caregiver and AuditEvents | no Caregiver or AuditEvent left | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Models/Schema.swift` -- V1 `models` list; add the new types. Keep the migration plan with no stages.
- `ios/LittleSteps/App/LittleStepsApp.swift` -- `makeContainer(inMemory:)` stays the only container. Create one `StoreContext(container.mainContext)` and a `FamilyStore`, and inject them into the environment.
- `ios/LittleSteps/App/Prefs.swift` -- add `localCaregiverID`.
- `ios/LittleStepsTests/AppContainerTests.swift` -- the schema test expects 1 schema, 0 stages. Keep it.
- `ios/LittleStepsTests/ArchitectureTests.swift` -- `ArchitectureRules` is the pattern: pure functions over `SourceFile`, a real-tree test plus planted negative tests, and `stripComments`. Reuse `swiftFiles(under:)`.
- Finmo (the reference app) style for models: `var kindRaw: String = X.default.rawValue` plus `var kind: X { get set }`; enums `nonisolated … String, Codable, CaseIterable, Sendable`.
- `ios/LittleSteps/Domain/`, `Services/`, `Models/` READMEs -- update the one-line contents lists.
- `ios/LittleStepsTests/Guardrails/` -- not touched (Story 27.4).

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Domain/Weekday.swift`, `LocalDate.swift`, `AuditKind.swift` -- `Weekday` (String raw `monday`…`sunday`, Gregorian weekday number); `LocalDate` (year, month, day; `Comparable`, ISO `yyyy-MM-dd` string form); `AuditKind` (`familyCreated`, `weekStartChanged`). Foundation only.
- [x] `ios/LittleSteps/Domain/FamilyCalendar.swift`:
  - `FamilyCalendar(weekStart:, previousWeekStart:, effectiveFrom: LocalDate?)`.
  - Methods: `day(of: Date, timeZoneID:) -> LocalDate`; `weekStart(containing: LocalDate) -> LocalDate`; `week(of:timeZoneID:)`; `contains(_ range: ClosedRange<LocalDate>, _ date: Date, timeZoneID:)`; `static effectiveFrom(changingOn: LocalDate, old: Weekday) -> LocalDate` (the day after the old rule's current week ends).
  - Before `effectiveFrom`, the old rule applies. The week starting at `effectiveFrom` runs to the day before the first new week-start day after it.
- [x] `ios/LittleSteps/Models/Family.swift`, `Caregiver.swift`, `AuditEvent.swift` -- the fields in the epic AC.
  - `Family` also has `previousWeekStartRaw` and `weekStartEffectiveFrom` (ISO string, `""` = none), and `.cascade` to-many to `caregivers` and `auditEvents`.
  - `Caregiver` and `AuditEvent` have `familyID` and the `family` relationship.
  - `AuditEvent`: `kindRaw`, `subjectID: UUID?`, `caregiverID`, `at`.
- [x] `ios/LittleSteps/Services/StoreContext.swift`:
  - `@MainActor final class StoreContext` with `context`, `localCaregiverID` (read from and written to the injected `UserDefaults`), injected `now: () -> Date`, `perform(_:)` (rules in Boundaries), `performBootstrap(_:)` (the same without needing a Caregiver; only `createFamily` uses it), and `audit(_:subjectID:family:attribution:)`.
  - `enum StoreError: Error, Equatable { familyExists, invalid(String), noCaregiver, noFamily }`.
- [x] `ios/LittleSteps/Services/Revisions.swift`:
  - Protocol `RevisionModel: PersistentModel` (`id`, `aggregateID`, `caregiverID`, `recordedAt`, `basedOnRevisionID: UUID?`, `kindRaw` with `RevisionKind` `created`/`edited`/`voided`, `snapshot: Data`) and protocol `Revisioned: AnyObject` (`id`, `latestRevisionID: UUID?`).
  - `RevisionLog.append(…)` encodes a `Codable` snapshot (JSON, sorted keys), sets `basedOnRevisionID` from `latestRevisionID`, inserts the revision, and moves `latestRevisionID`.
  - `void(…)` appends a `voided` revision carrying the last snapshot.
  - `latestSnapshot(…)` decodes the latest revision.
  - It must be called inside `perform` and never saves.
- [x] `ios/LittleSteps/Services/FamilyStore.swift`:
  - `createFamily(displayName:consentVersion:) throws -> Family`: trims, validates, refuses a second Family, makes the Family, the Caregiver and the audit event in one bootstrap save, then stores `localCaregiverID`.
  - `family: Family?`; `currentCaregiver: Caregiver?` (by local ID).
  - `setWeekStart(_:)`:
    - A no-op if unchanged.
    - Otherwise it sets the previous rule and the effective date from today's local date in `TimeZone.current`, and writes a `weekStartChanged` audit event.
    - A second change before the effective date replaces only the pending rule.
  - `calendar: FamilyCalendar`.
- [x] `ios/LittleSteps/App/LittleStepsApp.swift`, `Prefs.swift`, `Models/Schema.swift` -- wiring as in the Code Map.
- [x] `ios/LittleStepsTests/ArchitectureTests.swift` -- two new rules, each with a real-tree test and planted negative tests.
  - **(a) `modelWriteViolations`:**
    - Parse the `@Model` class names and their stored `var` names from `Models/`.
    - In `App/`, `Features/` and `Shared/`, flag `modelContext`/`context` lines calling `.insert(`, `.delete(`, `.save(` or `.rollback(`.
    - Flag `@Bindable var x: <ModelType>`.
    - Flag `x.<storedProp> =`, `+=`, `-=` or `.append(` where `x` is declared in that file with a `@Model` type (`let/var x: T`, `[T]` element through `for x in`). A draft struct with the same property name is not flagged.
  - **(b) `calendarViolations`:** `Calendar(`, `Calendar.current` and `.dateComponents(` outside `Domain/FamilyCalendar.swift`.
- [x] `ios/LittleStepsTests/` (new files):
  - `FamilyCalendarTests`: matrix rows, a range, a Sunday rule, a same-day change.
  - `StoreContextTests`: nested save, nested failure, autosave off, no caregiver, a fixed attribution in nested calls.
  - `FamilyStoreTests`: matrix rows, cascade delete, `currentCaregiver` with two Caregivers present.
  - `RevisionTests`: a test-only `@Model` aggregate and revision, declared in the test target, in its own in-memory container with the app models.
- [x] `ios/LittleSteps/{Domain,Services,Models}/README.md`, `ios/README.md` -- contents lines; the write path in one paragraph in `Services/README.md` (where the rule lives; others link).

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including the new negative tests, and `AppContainerTests` still sees one schema version.
- Given the real source tree, when `ArchitectureTests` runs, then both new rules report no violations.
- Given a Release build, when it is built, then it succeeds (nothing new is Debug-only in this story).

## Implementation Notes

- `StoreContext` and `FamilyStore` are `@Observable` so they can be injected with `.environment(_:)`; their stored properties are `@ObservationIgnored`.
- `StoreContext.init` has an extra `saveAction:` parameter (default `context.save()`), used by tests to make a save fail.
- `performBootstrap` gives the body an `Attribution` with a fresh caregiver ID, which `createFamily` uses as the new Caregiver's ID.
- `RevisionLog.latest` fetches all revisions of the type and filters by ID in memory (a `#Predicate` over a protocol-typed property does not compile for a generic model). Revision calls outside `perform` throw `StoreError.invalid`.
- Test-only models conform to `Revisioned`/`RevisionModel` in extensions; declaring the conformance in the class clause fails with a conformance-isolation error.
- Test helpers keep their containers alive in a static list: dropping the container from the helper's tuple freed it and trapped in SwiftData (this caused crash dialogs during development).
- `FamilyCalendar` also offers `week(containing:)`; `LocalDate` uses date arithmetic instead of `Calendar`. A week-start change back to the old rule before the effective date cancels the pending change.
- `modelWriteViolations` treats every `var` in a `@Model` class (computed ones too) as a property name.
- Review fixes (triage rows 1–35):
  - `FamilyStore.init` takes an injected `timeZone` (tests use GMT).
  - `setWeekStart` compares with the optional stored value, so an unknown raw value is repaired, not ignored.
  - `setWeekStart` throws `noFamily` before `perform`.
  - `@Environment(\.modelContext)` is flagged outside `Services`.
  - The calendar rule scans the whole app folder and exempts exactly `LittleSteps/Domain/FamilyCalendar.swift`.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | edge, edge-claim | `latestSnapshot` decodes with the default date strategy but snapshots are encoded `.iso8601` | high | `Revisions.swift`: encoder sets `.iso8601`, `JSONDecoder()` is default; any `Date` in a snapshot throws on read | patch |
| 2 | blind | ISO 8601 snapshot dates drop sub-second precision | low | `.iso8601` writes whole seconds; same root as 1, fixed by one date strategy on both sides | patch (with 1) |
| 3 | verification-gap | `setWeekStart` effective date and the change after the effective date are never asserted | medium | `weekStartChangeSetsAPendingRuleAndAudits` checks non-nil only; clock never advances | patch |
| 4 | blind | `setWeekStart` depends on the machine's time zone in tests | medium | it reads `TimeZone.current`; same root as 3, fixed by an injected time zone | patch (with 3) |
| 5 | verification-gap | audit and Caregiver attribution fields (`familyID`, `caregiverID`, `at`, `subjectID`) never asserted | medium | only `kind` and `displayName` are checked | patch |
| 6 | edge | `family` uses `try?`, so a fetch error reads as "no Family" and `createFamily` could add a second | low | `FamilyStore.family`; the `familyExists` guard runs on that value | patch |
| 7 | edge | check-then-act: two `createFamily` calls could interleave | false | `@MainActor`, synchronous; nothing can run between the check and the save. Moving the check into the bootstrap body (with 6) costs nothing | patch (with 6) |
| 8 | edge, edge-claim | `noFamily` is unreachable: `setWeekStart` without a Family throws `noCaregiver` | low | `perform` checks the Caregiver first; the test asserts `noCaregiver` | patch |
| 9 | edge | an unknown `weekStartRaw` is treated as Monday, so setting Monday is a silent no-op | low | `family.weekStart ?? .default` before the `!=` guard; direct correction | patch |
| 10 | edge, blind | effective date uses the device zone, not a Family zone | low | the Family stores no zone by design (AD-7: each instant carries its own); "today" on this phone is the device's local day | reject |
| 11 | blind | expired pending fields are never cleared, so the transition logic runs forever | false | keeping them is correct: weeks before `effectiveFrom` must keep the old rule, so history buckets the same way | reject |
| 12 | blind | a `noCaregiver` throw leaves `fixed`/`depth` stuck | false | `fixed = try makeAttribution()` throws before assignment and `depth` was not incremented; state is unchanged | reject |
| 13 | blind | `perform` is unsafe if a body ever suspends | low | true only if a Store becomes `async`; a doc comment is a direct fix | patch |
| 14 | edge | `void` twice adds a second `voided` revision | low | `void` does not look at the latest kind; one guard | patch |
| 15 | edge | `.created` with history, or `.edited` with none, is not refused | low | Stores choose the kind; extra checks add branches nobody calls wrongly yet | reject |
| 16 | edge, blind | `latest` fetches every revision (O(n)); a dangling `latestRevisionID` reads as none | low | recorded in Implementation Notes; a generic predicate does not compile; a dangling pointer is not reachable through `RevisionLog` | reject |
| 17 | edge, blind | `LocalDate(iso:)` accepts a signed year such as `+123-01-01` | low | `Int("+123")` parses; digits-only check is a direct correction | patch |
| 18 | edge, blind | the memberwise `LocalDate` init accepts month 13; `Weekday(number:)` falls back to Monday | low | no caller builds invalid dates; guards add complexity | reject |
| 19 | blind | `epochDay` round trip untested across leap years and before 1970 | low | custom date arithmetic with no wide-range test; test-only addition | patch |
| 20 | edge | `FamilyCalendar` init ignores a half-set transition | false | `FamilyStore.setWeekStart` always sets or clears both fields together | reject |
| 21 | edge | `day(of:)` defaults missing components to 1970-01-01 | false | Gregorian `dateComponents([.year,.month,.day])` always returns all three | reject |
| 22 | edge, verification-gap, blind | model-write rule misses `self.x.p =`, `x?.p =` and `modelContext` aliases | medium | the pattern rejects a leading `.` and has no `?`; flagging `@Environment(\.modelContext)` outside `Services` closes the alias gap cheaply (views read with `@Query`, AD-4) | patch |
| 23 | edge, blind | model-write rule misses unannotated variables (`let g = goals.first`, closure params) | low | regex cannot infer types; the cheap fixes in 22 cover the common forms | reject |
| 24 | edge, edge-claim | variables are keyed file-wide, so a draft with a model variable's name is flagged | low | a false positive is loud, not silent; scoping needs a parser | reject |
| 25 | edge | model property parsing picks up non-model or local `var`s | low | false positives only; loud | reject |
| 26 | edge, blind | calendar rule misses `Calendar.autoupdatingCurrent`, `NSCalendar`, `startOfDay`, `inSameDayAs` | medium | patterns list only `Calendar(`, `.current`, `.dateComponents(`; broaden to any `Calendar` token plus those calls | patch |
| 27 | edge | the calendar exemption matches any path ending `Domain/FamilyCalendar.swift` | low | `hasSuffix`; exact comparison is a direct correction | patch |
| 28 | edge | the outermost rollback discards unrelated pending edits on the main context | false | by AD-4 nothing else writes the context; `@Query` creates no changes | reject |
| 29 | edge | lost `localCaregiverID` (crash between save and write, or wiped defaults) leaves the app stuck | medium | `perform` throws `noCaregiver` and `createFamily` throws `familyExists`; recovery is a product rule for first launch and restore | defer (#236) |
| 30 | edge, edge-claim | an existing empty-V1 on-disk store crashes at launch | false | the simulator's `default.store` from 11:44 (empty V1) opened under the new schema at 16:34 during the test run | reject |
| 31 | blind, verification-gap | dead `saves` lines in `FamilyStoreTests.firstFamily` | low | leftover scaffolding; deletion | patch |
| 32 | blind | `aFailedSaveStoresNoCaregiverID` does not check `store.context` after rollback | low | one assertion | patch |
| 33 | blind | audit trail thin; `RevisionLog` writes no `AuditEvent` | false | AD-4: Stores write "any" audit event; which operations audit is each Store's call | reject |
| 34 | blind | `last_updated` moved backwards | low | an earlier value was written ahead of the clock; set to the current time | patch |
| 35 | blind | `Services/README.md` does not mention `performBootstrap` | low | one sentence | patch |
| 36 | blind | no changelog in the diff | false | written in the reporting step of this workflow | reject |
| 37 | blind | simulator name in Verification may not exist elsewhere | false | the documented local simulator (ios/README.md); CI uses its own destination | reject |

## Design Notes

Rollback and poisoning: `perform` keeps `depth` and a `failed` flag. On exit at depth 1: if the body threw or `failed` is set, `context.rollback()`, clear the flag, and rethrow the first error; otherwise `try context.save()` (a failed save also rolls back). A swallowed nested error must not let half a change through, since every Store shares the one context.

Transition week example (Monday rule → Sunday rule, changed Wed 2027-01-06): `effectiveFrom` = 2027-01-11. Weeks: 01-04…01-10 (old), 01-11…01-16 (transition, 6 days), 01-17… (Sunday weeks). If the new day equals the day after the old week ends, there is no transition week.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -quiet` -- expected: all tests pass
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` -- expected: build succeeds
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass
