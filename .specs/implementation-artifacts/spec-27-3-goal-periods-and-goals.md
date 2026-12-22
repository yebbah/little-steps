---
title: 'Story 27.3: Goal Periods and Goals'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: 'a67c38ea5648b874ad2f5907934c7e9aff3d6349'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-27-2-child-profile-and-care-team.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/LittleSteps/Services/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** Every core-loop screen needs Goals, and must show a Care Team Goal differently from a parent-proposed one and follow a Goal across Goal Periods. The schema has the Family, Child Profile and Care Team, but no Goal Periods or Goals. Issue #213.

**Approach:**
- Add `GoalPeriod`, `Goal` and `GoalRevision` to `LittleStepsSchemaV1`.
- Add `GoalStore` on the 27.1 write path. It creates Goals with the right Source, origin and Review Status, keeps `originalText` write-once, and changes Goal Periods with a lineage choice per Goal in one save (FR-4, FR-6, AD-5, AD-9).

## Boundaries & Constraints

**Always:**
- 27.1 and 27.2 rules carry over: AD-13 defaults and raw-string enums with typed accessors, `familyID` plus the optional `family` relationship with `.cascade` from `Family`, app-made `id`, one save per outermost `perform`, no writes outside `Services`, throwing fetches inside writes.
- **AD-5:** `Goal` is revisioned (`GoalRevision`, a full `Codable` snapshot of the editable fields). The model holds the current fields, and the latest snapshot equals them.
- **AD-9:**
  - Source is `careTeamMember(id)` or `caregiver(id)`, stored as `sourceKindRaw` plus `sourceID`.
  - A Care Team Goal has origin `prescribed` and Review Status `confirmed`.
  - A Caregiver's Goal has origin `parentProposed`, Review Status `proposed`, and `proposedTo` set to a Care Team Member.
  - `originalText` is set at creation and never changes. An edit writes `caregiverText`. An edit draft whose `originalText` differs from the stored one throws `StoreError.invalid`.
- **Goal Periods (FR-6):**
  - Each period belongs to one Care Team Member, and each member has at most one open period.
  - Dates are `LocalDate`s stored as ISO strings; `end` ≥ `start`.
  - A Goal belongs to an open period of the member it is from: its Source member, or `proposedTo` for a parent-proposed Goal.
- **Lineage:**
  - carried over: the same Goal moves to the new period and remembers the old one.
  - revised: a new Goal with `revisedFrom` set; the old one closes.
  - retired: the Goal closes with `retired` true.
  - new: a Goal with no predecessor.

  Closed Goals are read-only: edits throw `StoreError.invalid`. `lineage(of:)` follows `revisedFrom` back to the first Goal.
- **Review Status** moves forward only (`proposed` → `discussed` → `confirmed`), for parent-proposed Goals only.
- Audit events hold IDs and kinds only.

**Never:**
- No screens, no Strategies or Restrictions (27.4), no Observations or progress (later epics), no `-demo-data` (27.6).
- No deleting Goals or Goal Periods.
- No personal data in tests; use invented text.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| First period | member, no open period, 2027-01-04…2027-03-28 | one open `GoalPeriod`, audit | second open period: `invalid` |
| Bad dates | end before start | nothing written | `invalid` |
| Care Team Goal | source member M, M's open period | origin `prescribed`, `confirmed`, `created` revision, audit | N/A |
| Parent-proposed Goal | source caregiver, `proposedTo` M | origin `parentProposed`, `proposed`, `proposedTo` = M | no `proposedTo`: `invalid` |
| Wrong period | period closed, or another member's | nothing written | `invalid` |
| Structured, no Criterion | type structured, criterion kind missing or target ≤ 0 | nothing written | `invalid` |
| Criterion Prompt Level | an active level | its ID and current ordinal stored; renaming or retiring the level later leaves the snapshot | retired level: `invalid` |
| Edit | `caregiverText` "B" | `edited` revision `basedOn` the previous; `originalText` unchanged | changed `originalText`: `invalid`, nothing written |
| Review Status | proposed → discussed → confirmed | each a revision and audit | backwards, or on a Care Team Goal: `invalid` |
| Start period | open goals A (carried), B (revised to "B2"), C (retired), plus new D | A moves (knows the old period), B closed, B2 with `revisedFrom` B, C closed and retired, D new, old period closed, new period open; one save | a missing or extra choice, or one for a closed Goal: `invalid`, nothing written |
| Lineage | B revised twice over 3 periods | `lineage(of: B3)` = [B3, B2, B] | N/A |
| Goals in a period | after the change | the old period still lists A, B and C; the new one lists A, B2, D | N/A |
| Delete Family | periods, Goals, revisions | none left | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Services/ChildStore.swift`, `CareTeamStore.swift` -- the patterns to copy: drafts that are also snapshots, `requireFamily` before `perform`, `RevisionLog.append` then setting `familyID`/`family` on the revision, throwing fetches inside writes and `try?` only in public reads, and an audit per write.
- `ios/LittleSteps/Services/Revisions.swift` -- reuse as is.
- `ios/LittleSteps/Domain/LocalDate.swift` -- ISO string form and `Comparable`. Use it for period dates. No `Calendar` (the `ArchitectureTests` rule).
- `ios/LittleSteps/Models/PromptLevel.swift` -- `ordinal`, `retiredAt`. Read through a fetch inside the write (reading another Store's records is allowed; writing is not).
- `ios/LittleSteps/Models/Family.swift`, `Schema.swift`, `Domain/AuditKind.swift`, `App/LittleStepsApp.swift` -- add relationships, V1 models, audit kinds and the injected `GoalStore`.
- Tests: copy the `ChildStoreTests` helper (own `UserDefaults` suite, containers kept in `StoreContextTests.keptContainers`, a save counter through `saveAction`). Create a member through `CareTeamStore` to own periods.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Domain/` -- `GoalOrigin` (`prescribed`, `curated`, `aiSuggested`, `parentProposed`), `SourceKind` (`careTeamMember`, `caregiver`), `GoalType` (`structured`, `narrative`), `CriterionKind` (`trials`, `duration`, `newItemsCount`, `frequency`), `ReviewStatus` (`proposed`, `discussed`, `confirmed`, `Comparable` by that order), `Lineage` (`new`, `carriedOver`, `revised`), `PeriodStatus` (`open`, `closed`). `AuditKind` gains `goalPeriodStarted`, `goalCreated`, `goalEdited`, `goalReviewStatusChanged`, `goalClosed`.
- [x] `ios/LittleSteps/Models/`:
  - `GoalPeriod`: `id`, `familyID`, `family?`, `memberID`, `startDate`/`endDate` (ISO strings), `label`, `statusRaw`, `createdAt`.
  - `Goal`: `id`, `familyID`, `family?`, `domain`, `originalText`, `caregiverText` (`""` = none), `sourceKindRaw`, `sourceID`, `originRaw`, `typeRaw`, `parentGoalID?`, `criterionKindRaw` (`""` = none), `criterionTarget`, `criterionOutOf` (trials only, else 0), `criterionPromptLevelID?`, `criterionPromptLevelOrdinal`, `context`, `periodID`, `pastPeriodIDs: [UUID]`, `baseline`, `reviewStatusRaw`, `revisedFrom?`, `proposedTo?`, `lineageRaw`, `retired`, `closedAt?`, `latestRevisionID?`, `createdAt`. A computed `displayText` returns `caregiverText`, or `originalText` when that is blank.
  - `GoalRevision` (the `RevisionModel` fields plus `familyID`, `family?`).
  - `Family` gets the `.cascade` relationships.
- [x] `ios/LittleSteps/Services/GoalStore.swift`:
  - `GoalDraft` (domain, text, source, type, parentGoalID, criterion, context, periodID, baseline, proposedTo). `GoalEdit` (originalText, caregiverText, domain, type, parentGoalID, criterion, context, baseline). `GoalSnapshot` (Codable).
  - `startFirstPeriod(for:start:end:label:)`.
  - `startPeriod(for:start:end:label:choices: [UUID: LineageChoice], newGoals: [GoalDraft])`, where `LineageChoice` is `.carriedOver`, `.revised(GoalDraft)` or `.retired`. It validates everything first: the new start is after the old start, and there is exactly one choice for each open Goal in the member's open period. New and revised drafts may leave `periodID` nil to mean the new period.
  - `createGoal(_:)`, `editGoal(_:_:)`, `setReviewStatus(_:_:)`.
  - Reads: `openPeriod(for:)`, `periods(for:)`, `goals(in:)` (current and past membership), `goal(id:)`, `lineage(of:) -> [Goal]`.
  - Every write validates before `perform` where it can, writes the revision, audits, and saves once.
- [x] `ios/LittleSteps/App/LittleStepsApp.swift` -- inject `GoalStore`.
- [x] `ios/LittleStepsTests/GoalStoreTests.swift` -- every matrix row, latest snapshot equals the current fields, save counts for `createGoal` and `startPeriod`.
- [x] READMEs -- `Domain/`, `Models/`, `Services/` contents lines.

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including the matrix rows, and `AppContainerTests` still sees one schema version.
- Given the real source tree, when `ArchitectureTests` runs, then it reports no violations.
- Given a Release build, when it is built, then it succeeds with no warnings.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | verification-gap, blind | `checkParent` never exercised | medium | no test sets `parentGoalID`; removing the calls passes every test | patch |
| 2 | verification-gap, blind | create/start guards untested (unknown source or `proposedTo`, blank domain, `startPeriod` bad dates or no open period, `periodID` set in a start draft, revised draft with a retired level or bad Criterion) | medium | grep finds no assertion for them | patch |
| 3 | verification-gap, blind | no test that a throw after mutation inside `startPeriod` rolls back | false | `StoreContext.perform` rolls back any throw at the outermost call; `StoreContextTests` covers a caught nested failure. The in-closure throws are unreachable after pre-validation | reject |
| 4 | verification-gap | a carried-over revised Goal's lineage becomes `carriedOver` | low | `lineage` records how it entered the current period; `revisedFrom` keeps the chain | reject |
| 5 | verification-gap, edge | `editGoal`/`setReviewStatus` accept a stale `Goal` object | false | no delete path exists; same pattern as 27.2 | reject |
| 6 | edge, blind | `startFirstPeriod`/`startPeriod` don't check the member still exists | false | members are never deleted | reject |
| 7 | edge, blind | the new period can overlap the closed one | medium | only `start > oldStart` is checked; a quarter started early leaves two periods covering the same days | patch |
| 8 | edge, blind | `startFirstPeriod` ignores earlier closed periods | false | `startPeriod` always leaves an open period and nothing else closes one, so a member with closed periods always has an open one | reject |
| 9 | edge, blind | `editGoal` can make a parent cycle A→B→A | medium | `checkParent` refuses only self; a later parent-chain walk would loop | patch |
| 10 | edge | children of a revised or retired Goal keep the closed parent | low | the long-term Goal link is history; screens decide how to show it | reject |
| 11 | edge, blind | a revised draft may change the Source | low | a therapist adopting a proposed Goal is a real revision; the new Goal gets its own origin and status | reject |
| 12 | edge | `originalText` compared untrimmed | low | stored text is trimmed; trimming the comparison is a direct correction | patch |
| 13 | edge | a no-op edit writes a revision | low | history noise only | reject |
| 14 | edge | a Narrative Goal's Criterion is dropped silently | low | a form toggling the type may still hold one; dropping it is the intended rule (Implementation Notes) | reject |
| 15 | edge | a kept Prompt Level reuses its stored ordinal after a reorder | false | no reorder exists; #240 will define it | reject |
| 16 | edge | `setReviewStatus` on a Goal outside an open period | false | `setReviewStatus` refuses closed Goals (`GoalStore.swift`), and an open Goal is always in an open period | reject |
| 17 | edge | a carried-over Goal may get a duplicate past period ID | false | a Goal in the open period cannot already list that period as past | reject |
| 18 | edge | several open periods for one member | false | both period writes enforce one open period | reject |
| 19 | edge | an invalid `LocalDate` can be stored | low | already rejected in 27.1 (row 18); no caller builds one | reject |
| 20 | edge, blind | a fixed test clock leaves ordering untested; Goals in one save sort by random ID | low | screens group by Domain; there is no user-defined order for Goals | reject |
| 21 | edge-claim, blind | Review Status may skip `discussed` | low | forward-only holds; the PRD lets Appointment Feedback set *discussed* or *confirmed*. Add a test | patch |
| 22 | edge-claim | `proposedTo` dropped on a Care Team Goal | false | AD-9 gives `proposedTo` to parent-proposed Goals only | reject |
| 23 | edge-claim, blind | a revised Goal does not keep `proposedTo` or past periods | false | `prepare` sets `proposedTo` from the period's member; past periods stay on the old Goal, reached through `lineage(of:)` | reject |
| 24 | blind | behaviours beyond the spec are not recorded | false | they are in Implementation Notes | reject |
| 25 | blind | carrying over a proposed Goal keeps its status | false | correct: Review Status changes only by `setReviewStatus` | reject |
| 26 | blind | tests missing: editing a retired Goal, status on a closed Goal, `outOf` 0 for non-trials, Narrative with no Criterion | low | no assertions exist | patch |
| 27 | blind | a lineage test mixes contexts; `openChoices` is circular | low | the asserts still check written state through a fresh context | reject |
| 28 | blind | reads fetch whole tables | low | same choice as 27.1 and 27.2; tens of rows | reject |
| 29 | blind | reports missing | false | written in the reporting step | reject |
| 30 | blind | enum cases formatted `case a,b,c` | low | inconsistent with `AuditKind`; direct correction | patch |
| 31 | blind | model ID defaults hide dangling references | false | the AD-13 default rule; Stores always set them | reject |

## Design Notes

Carried-over Goals keep their identity, so Observations (later epics) stay attached. `pastPeriodIDs` keeps past periods viewable without copying Goals. A revised Goal is a new record because its wording and Criterion change; `revisedFrom` gives the chain the progress view follows (FR-16).

A parent-proposed Goal sits in the open period of `proposedTo`, because that is the Care Team Member who will discuss it.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/r.xcresult` -- expected: all tests pass (`xcrun xcresulttool get test-results summary`)
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` -- expected: succeeds with no warnings
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass

## Implementation Notes

- `GoalSource` (`careTeamMember(id)` / `caregiver(id)`), `GoalCriterion` (kind, target, `outOf`, optional Prompt Level ID) and `GoalSnapshot` live in `GoalStore.swift`. The snapshot holds every Goal field except identity and the revision pointer, as raw strings.
- A `trials` Criterion must have `outOf` ≥ `target`, else `invalid("criterion")` (the spec only names missing kind or target ≤ 0). `outOf` is 0 for other kinds. A Narrative Goal stores no Criterion.
- `createGoal` with `periodID` nil uses the owner's open period. `startPeriod` drafts must leave `periodID` nil (a set one throws `invalid("period")`) and must belong to the member being advanced (`invalid("member")`).
- A `proposedTo` on a Care Team Goal is ignored (stored nil). A Caregiver source must be an existing Caregiver.
- Editing a Goal whose Criterion keeps its Prompt Level keeps the stored ordinal even if the level was retired since; a changed or new level must be active.
- A carried-over Goal gets an `edited` revision and a `goalEdited` audit; a revised or retired one gets an `edited` revision (closed) and `goalClosed`; the new period gets `goalPeriodStarted`.
- `Goal.isClosed` (closed or retired) is the read-only test. `setReviewStatus` allows skipping `discussed` (proposed → confirmed).
- If the old period's end is on or after the new start, `startPeriod` sets the old end to the day before the new start (`LocalDate` arithmetic), so closed and new periods never overlap. An earlier old end is left unchanged.
- A parent Goal must exist and its parent chain (visited set) must not reach the Goal being edited, so cycles are refused (`invalid("parentGoalID")`). `editGoal` compares `originalText` after trimming, as the stored text is trimmed.
