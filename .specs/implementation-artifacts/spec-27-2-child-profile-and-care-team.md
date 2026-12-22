---
title: 'Story 27.2: Child Profile and Care Team'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '3f9095b61457825a5abe1e3fbd20b9d44e1d8c50'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-27-domain-model-on-device.md'
  - '{project-root}/.specs/implementation-artifacts/epic-27-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-27-1-family-caregiver-and-the-write-path.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
  - '{project-root}/ios/LittleSteps/Services/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** Plan, Prep and Practice need the Child Profile and the Care Team, but the V1 schema holds only the Family, the Caregiver and audit events. Without models and Stores, every later screen would invent its own shape for the child's details, therapists, Prompt Levels and Status Vocabulary. Issue #212.

**Approach:**
- Add the Child Profile (with sensitivities) and the Care Team (members, the Family's Prompt Level list, per-member Prompt Level mappings, Status Vocabulary terms) to `LittleStepsSchemaV1`.
- Add `ChildStore` and `CareTeamStore` on the 27.1 write path (`StoreContext.perform`, `RevisionLog`, audit events).
- Seed the Family defaults (Prompt Level list, Status Vocabulary) when the Family is created; a new Care Team Member copies them.

## Boundaries & Constraints

**Always:**
- 27.1 rules carry over: AD-13 defaults and raw-string enums, `familyID` plus the optional `family` relationship with `.cascade` from `Family`, app-made `id`, one save per outermost `perform`, no writes outside `Services`.
- **AD-5:** `ChildProfile` and `CareTeamMember` are revisioned: `ChildProfileRevision` and `CareTeamMemberRevision` (conforming to `RevisionModel`) hold full `Codable` snapshots of the editable fields. The model also holds the current fields so `@Query` can read them; a Store writes both in the same `perform`, and the latest snapshot always equals the current fields.
- **Privacy (FR-2, FR-3):** the Child Profile has a nickname and no real name or date of birth; a Care Team Member needs no name. Audit events hold IDs and kinds only.
- **Defaults (PRD §3):**
  - Prompt Levels, most to least support: full physical, partial physical, model, gestural, verbal, independent.
  - Status Vocabulary: Achieved, Achieved in some Contexts, Partially achieved, Not yet observed.
  - Stored as data (records with labels), not as String Catalog keys. Later edits are the Caregiver's words.
- **Retire-only:** Prompt Levels and Status Vocabulary terms are never deleted. Retiring sets `retiredAt`; retired items stay readable by ID and are left out of "choices" reads.
- **AD-10:** any change to the set of sensitivities, a sensitivity's text or its "avoid" flag increments `Family.restrictionSetVersion` by exactly 1 in the same save. A Child Profile edit that leaves sensitivities unchanged does not.

**Never:**
- No screens, no `-demo-data` (27.6), no Restriction lookup or Guardrail (27.4), no Goals (27.3).
- No deleting a Care Team Member, Prompt Level or term in this story.
- No real names or personal data in tests; use invented values such as "Nickname A".

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|---|---|---|---|
| Family defaults | `createFamily` | 6 Prompt Levels (ordinals 0–5) and 4 Family-default terms, in the same single save | N/A |
| Save Child Profile first time | nickname "Nickname A", sensitivity "sticky textures" avoid | one `ChildProfile`, one `Sensitivity`, one `created` revision, `restrictionSetVersion` +1, `childProfileSaved` audit | N/A |
| Second profile | a profile exists, `saveChildProfile` again | edits the same profile: `edited` revision `basedOn` the previous | N/A |
| Blank nickname | nickname empty after trimming | nothing written | `StoreError.invalid` |
| Edit without sensitivity change | interests changed only | `edited` revision; version unchanged | N/A |
| Avoid flag toggled | same text, avoid false | version +1; same `Sensitivity.id` kept | N/A |
| Sensitivity removed | draft omits it | `Sensitivity` deleted, version +1 | N/A |
| Add Care Team Member | role `slp`, setting `clinic` | member, `created` revision, 4 terms copied (new IDs, `memberID` set), 6 mappings with blank labels, `careTeamMemberAdded` audit | N/A |
| Defaults changed later | a Family term retired, one added | members added afterwards copy only active defaults; existing members unchanged | N/A |
| Retire a Prompt Level | level in use | `retiredAt` set; `promptLevelChoices()` excludes it; `promptLevel(id:)` still returns it | retiring twice: `StoreError.invalid` |
| Other role, no text | role `other`, `customRole` blank | nothing written | `StoreError.invalid` |
| Delete Family | profile, sensitivities, members, levels, terms, mappings, revisions | none left | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Services/StoreContext.swift` -- `perform` nests and reuses the outer attribution, also inside `performBootstrap`; that is how `createFamily` seeds the defaults through `CareTeamStore` in one save. `audit(_:subjectID:family:attribution:)` writes audit events. Do not change its rules.
- `ios/LittleSteps/Services/Revisions.swift` -- `RevisionLog.append/void/latest/latestSnapshot`. Reuse as is. Revision models follow `TestAggregateRevision` in `ios/LittleStepsTests/RevisionTests.swift` (conformance in an extension, not the class clause).
- `ios/LittleSteps/Services/FamilyStore.swift` -- `createFamily` runs in `performBootstrap`; add the nested seeding call there. The `family` read pattern (throwing fetch) is the one to copy.
- `ios/LittleSteps/Models/Family.swift`, `Schema.swift` -- add `.cascade` relationships and the new types to the V1 `models` list (no V2, no stages).
- `ios/LittleSteps/Domain/AuditKind.swift` -- add cases.
- `ios/LittleSteps/App/LittleStepsApp.swift` -- create and inject `ChildStore` and `CareTeamStore` like `FamilyStore`.
- Tests: copy the helper pattern of `FamilyStoreTests` (own `UserDefaults` suite; keep containers in `StoreContextTests.keptContainers`, or SwiftData traps).
- `ios/LittleStepsTests/ArchitectureTests.swift` -- `modelWriteViolations` parses `Models/` automatically; new models need no rule change. The real-tree test must stay green.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Domain/` -- `CareRole` (`slp`, `ot`, `earlyInterventionTeacher`, `other`), `CareSetting` (`clinic`, `school`, `homeVisit`, `online`), `DefaultCareTerms` (the two default lists as English strings). `AuditKind` gains `childProfileSaved`, `careTeamMemberAdded`, `careTeamMemberEdited`, `promptLevelChanged`, `statusTermChanged`. Foundation only; `nonisolated … String, Codable, CaseIterable, Sendable`.
- [x] `ios/LittleSteps/Models/` (new files):
  - `ChildProfile`: `id`, `familyID`, `family?`, `nickname`, `ageBand` (`""` = none; free text, the chips come in Epic 4), `interests: [String]`, `materials: [String]`, `engagementNotes`, `latestRevisionID?`, `createdAt`; `.cascade` to `sensitivities`.
  - `Sensitivity`: `id`, `familyID`, `childProfileID`, `profile?`, `text`, `avoid: Bool`.
  - `CareTeamMember`: `id`, `familyID`, `family?`, `roleRaw`, `customRole`, `discipline`, `careSettingRaw`, `displayLabel` (`""` = use the role), `latestRevisionID?`, `createdAt`; typed accessors.
  - `PromptLevel`: `id`, `familyID`, `family?`, `label`, `ordinal`, `retiredAt: Date?`.
  - `PromptLevelMapping`: `id`, `familyID`, `family?`, `memberID`, `levelID`, `label` (`""` = the level's label).
  - `StatusVocabularyTerm`: `id`, `familyID`, `family?`, `memberID: UUID?` (`nil` = Family default), `label`, `ordinal`, `retiredAt: Date?`.
  - `ChildProfileRevision`, `CareTeamMemberRevision`: the `RevisionModel` fields plus `familyID` and `family?`.
  - `Family` gets `.cascade` to-many relationships to every type above that has `family`.
- [x] `ios/LittleSteps/Services/ChildStore.swift`:
  - `ChildProfileDraft` (Codable, Equatable): `nickname`, `ageBand`, `interests`, `materials`, `engagementNotes`, `sensitivities: [SensitivityDraft]` (`id: UUID?` — `nil` = new, `text`, `avoid`). It is also the revision snapshot, with every sensitivity ID filled in.
  - `profile: ChildProfile?`; `saveChildProfile(_:) throws -> ChildProfile`: trims (drops blank list entries and blank sensitivities), validates, creates or edits the one profile, reconciles sensitivities by ID, appends the revision, increments the version only on a sensitivity change, audits; throws `noFamily` before `perform` when there is no Family.
- [x] `ios/LittleSteps/Services/CareTeamStore.swift`:
  - `seedFamilyDefaults(for:attribution:)`: inserts the default levels and terms; called only nested, from `createFamily`.
  - `CareTeamMemberDraft` (role, customRole, discipline, careSetting, displayLabel; also the snapshot). `addMember(_:)` copies the active Family-default terms and adds one blank mapping per active level. `editMember(_:_:)` appends an `edited` revision.
  - Reads: `members`, `promptLevels(includeRetired:)`, `promptLevelChoices()`, `promptLevel(id:)`, `defaultTerms(includeRetired:)`, `terms(for:includeRetired:)`, `label(of level:for member:)` (mapping label or level label).
  - Writes: `addPromptLevel(label:)` (next ordinal), `renamePromptLevel`, `retirePromptLevel`, `setMapping(member:level:label:)`, `addTerm(label:member:)` (`nil` = Family default), `renameTerm`, `retireTerm`. Each validates a non-blank label, audits and saves once.
- [x] `FamilyStore.createFamily` -- nested `seedFamilyDefaults` inside the bootstrap. `LittleStepsApp` -- inject both Stores.
- [x] `ios/LittleStepsTests/` -- `ChildStoreTests`, `CareTeamStoreTests`: every matrix row, a revision chain on each aggregate, latest snapshot equals the current fields, the cascade delete. Update `FamilyStoreTests` for the seeded defaults.
- [x] READMEs -- `Models/`, `Services/`, `Domain/` contents lines; `ios/README.md` if it lists Stores.

**Acceptance Criteria:**
- Given the unit test scheme, when `xcodebuild test` runs, then every test passes, including the matrix rows, and `AppContainerTests` still sees one schema version.
- Given the real source tree, when `ArchitectureTests` runs, then it reports no violations.
- Given a Release build, when it is built, then it succeeds with no new warnings.

## Spec Change Log

## Review Triage Log

| # | Source | Finding | Verdict | Evidence | Route |
|---|---|---|---|---|---|
| 1 | verification-gap, blind | no test for a sensitivity text edit or a sensitivity added to an existing profile bumping the version | medium | dropping `text` from the key passes every test; AD-10 depends on it | patch |
| 2 | verification-gap | audit kinds for member edit, level, mapping and term writes never asserted | low | the kinds appear in no test | patch |
| 3 | verification-gap, blind | no test that a new member gets no mapping for a retired level | low | `addMemberCopiesTermsAndMappings` runs with every level active | patch |
| 4 | verification-gap | `seedFamilyDefaults` outside-`perform` guard untested | low | a guard against a misuse no caller makes; a test adds little | reject |
| 5 | verification-gap | "saves once" asserted only for `createFamily` and `saveChildProfile` | low | one counter test per Store write kind | patch |
| 6 | edge, blind | duplicate non-nil sensitivity IDs update one record twice, silently | low | `reconcile` matches by ID; one guard is a direct correction | patch |
| 7 | edge | `reconcile` throws after deleting, relying on rollback | false | AD-4: the outermost `perform` rolls back any throw; that is the design. The missing rollback test is row 25 | reject |
| 8 | edge | a blank edit of an existing sensitivity deletes it | false | the spec's task says blank sensitivities are dropped; removal is the intended reading | reject |
| 9 | edge | several Child Profiles would make edits land on an arbitrary one | false | only `ChildStore` creates a profile and it edits the existing one; no sync or import exists | reject |
| 10 | edge, edge-claim | `seedFamilyDefaults` twice duplicates levels and terms | false | its only caller is `createFamily`, which refuses a second Family | reject |
| 11 | edge | `setMapping` accepts a member or level of another Family, or a retired level | false | one Family per phone (AD-2); relabelling a retired level changes only labels | reject |
| 12 | edge | `addTerm` accepts a member that is not stored | false | callers pass stored members; no path builds one | reject |
| 13 | edge | a retired level or term can be renamed | low | relabelling is the Caregiver's words; a guard adds a branch nobody needs yet | reject |
| 14 | edge | an unchanged `editMember` appends a revision | low | history noise only; a guard adds a branch | reject |
| 15 | edge | retired levels have no mapping row for a new member | false | intended: `label(of:for:)` falls back, `setMapping` creates on demand | reject |
| 16 | edge, blind | `try?` reads inside writes turn a fetch error into "copy nothing" or a wrong ordinal | low | `addMember` and `addPromptLevel`/`addTerm` use the `try?` helpers | patch |
| 17 | edge | an unknown `roleRaw` becomes `other` on the next edit | low | the edit comes from a draft the user chose; AD-13 keeps the raw value until then | reject |
| 18 | edge-claim | tests miss an unknown-role edit and a stale sensitivity ID | low | the stale ID is covered by row 25; the unknown role by row 17 | reject |
| 19 | edge-claim | `setMapping` accepts a blank label | false | blank clears the mapping (EXPERIENCE.md: blank keeps the default) | reject |
| 20 | edge-claim | seeding can be called from any `perform` | low | internal API with one caller; enforcing it needs new surface | reject |
| 21 | blind | mappings and terms are not revisioned | false | AD-5 binds the Care Team Member; AD-8 makes levels and terms retire-only records | reject |
| 22 | blind | renaming a level or term rewrites its label for past use | low | records keep the level ID and ordinal (AD-8); wording is the Caregiver's | reject |
| 23 | blind | new Prompt Levels can only be appended; no reorder | medium | no insert-at or reorder; Settings will need it | defer (#240) |
| 24 | blind | sensitivity order is random between reads | medium | snapshot sorts by UUID string; no order field | patch |
| 25 | blind | no test that a throw inside `saveChildProfile` rolls back earlier deletions | low | the unknown-ID path is untested | patch |
| 26 | blind | untested: `setMapping` creating a mapping, `editMember` clearing `customRole` | low | no test calls them that way | patch |
| 27 | blind | `CareTeamMemberDraft` defaults to an invalid state | low | the form sets a role before saving; changing the default invents a role | reject |
| 28 | blind | reads fetch whole tables | low | tens of rows; same choice as `RevisionLog.latest` | reject |
| 29 | blind | `setMapping` audits the level, not the member | low | the audit kind is about the level list; joining is cheap | reject |
| 30 | blind | spec bookkeeping, changelog and reports missing | false | written in the reporting step of this workflow | reject |
| 31 | blind | `seedFamilyDefaults` has an unused `attribution` | low | harmless; keeps the nested-call signature uniform | reject |
| 32 | blind | no length limits or dedup on free text; free text could hold a real name | low | input rules belong to the forms (Epic 4); the nickname rule is UX copy | reject |

## Design Notes

Sensitivities are their own records (not only part of the snapshot) so the Restriction lookup in 27.4 can cite a stable ID and read "avoid" live (AD-8, AD-10). Equality for the version bump: compare the sorted `(id, text, avoid)` tuples before and after.

Prompt Level mappings are copied as blank rows so "a new member copies the Family list" is testable and the Care Team Member page (Epic 5) has one row per level to relabel; blank keeps the default (EXPERIENCE.md › Care Team Member page). A level added later has no mapping for existing members, and `label(of:for:)` falls back to the level's label.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath <scratch>/r.xcresult` -- expected: all tests pass (`xcrun xcresulttool get test-results summary`)
- `cd ios && xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' -quiet` -- expected: succeeds
- `bash deploy/tests/ios-project.test.sh` and `deploy/security-scan.sh secrets` -- expected: pass

## Implementation Notes

- `FamilyStore` creates its own `CareTeamStore` (same `StoreContext`) to call `seedFamilyDefaults` nested in `createFamily`, so `FamilyStore.init` is unchanged.
- `Sensitivity` has `profile` only, no `family` relationship (the spec lists none); it is deleted through the `ChildProfile` cascade.
- Revision models set `familyID`/`family` after `RevisionLog.append` in the Stores. `CareTeamStore.snapshot(of:)` and `ChildStore.snapshot(of:)` expose the current-fields snapshot (sensitivities sorted by ID).
- A removed sensitivity is also removed from `profile.sensitivities` before deletion so the snapshot excludes it.
- Editing a member with a role other than `other` clears `customRole`.
- Mapping and level changes (`setMapping`, add/rename/retire) all audit `promptLevelChanged`; the term writes audit `statusTermChanged`. `setMapping` creates the mapping if missing.
