# Epic 27 Context: Domain model on the device

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Build on the iPhone, in SwiftData, the data foundation of the core loop: the Family and its Caregiver, the Child Profile, the Care Team, Goal Periods, Goals, Strategies and Restrictions. Every change goes through one write path that keeps history and attribution. One `Guardrail` checks every shown item against the Restrictions, and the curated starter content ships in the app. A Debug-only `-demo-data` launch fills an in-memory store with an invented demo Family, so the core loop (Epics 7 to 12) can be built and tried before first launch and the setup screens exist. This epic rebuilds on the device what the retired server stack did (kept under the tag `archive/web-stack`).

## Stories

- Story 27.1: Family, Caregiver and the write path
- Story 27.2: Child Profile and Care Team
- Story 27.3: Goal Periods and Goals
- Story 27.4: Strategies, Restrictions and the Guardrail
- Story 27.5: Curated content in the app
- Story 27.6: Demo data and the "Demo data" label

## Requirements & Constraints

- Models and Stores only; no setup or editing screens. First launch and consent (Epic 3) call the `FamilyStore` methods added here; forms come in Epics 4 to 6; Activities and Plan in 7 and 8; Practice in 9; backup and delete-everything in 17; sharing in 28.
- Privacy: data stays on the phone. The Child Profile has no real name or date of birth (nickname, optional age band). Care Team Members need no name. `AuditEvent` holds IDs, enums and timestamps only. Child content is never logged.
- Care Team wording is never overwritten: `originalText` is write-once; Caregiver edits go in `caregiverText`.
- Safety: nothing shown may conflict with a recorded Restriction. A curated or AI item that matches, or can't be checked, is dropped. A therapist-prescribed Activity is never dropped; it is shown with the flag "conflicts with a recorded Restriction — check with your therapist".
- Curated content stays apart from code, and its text must pass the tone check (no streaks, scores, "missed").
- Demo content is invented and generic: no real people, children, families, places or dates of birth. The repo is public.
- None of the demo code, data, label or launch arguments may exist in a Release build, and a test proves it. The real store file is never opened in demo mode.
- Epic ends with the Definition of done: secret scan clean, full test suite passing, a release note, README updated (`-demo-data`, `-screen data`).

## Technical Decisions

- One `Family` root per phone; every Family-owned model has a non-optional relationship to it and `Family` uses the `.cascade` delete rule (test: delete a Family, no orphans). `FamilyStore.createFamily` creates the Family and Caregiver in one save and refuses a second Family. Code never assumes one Caregiver (`currentCaregiver` is the phone's).
- Every `@Model` has an app-made `id: UUID`, never reassigned. Curated item ID = UUIDv5 of its `slug` under one fixed namespace declared in `Domain`. Records that capture shown content also store its `contentVersion`.
- Schema: everything goes into `LittleStepsSchemaV1` (`VersionedSchema` with a migration plan). Every stored property has a default; enums are stored as raw strings with a typed computed accessor.
- Write path: views never set properties on a saved `@Model`; they edit a draft struct and hand it to the aggregate's Store. A Store method validates, sets `caregiverID` and `recordedAt`, writes the revision and any `AuditEvent`, and calls `save()` once. All Stores share the main context; a nested Store call does not save, only the outermost does (test: a failure inside a nested call saves nothing). `ArchitectureTests` also fails if a view assigns to a saved `@Model` property.
- Ownership: `FamilyStore` (Family, Caregiver, consent); `ChildStore` (Child Profile, sensitivities); `CareTeamStore` (Care Team Member, Prompt Levels and mappings, Status Vocabulary); `GoalStore` (Goal Period, Goal, Strategy, Restriction). One Store per aggregate.
- Revisions: content aggregates (Child Profile, Care Team Member, Goal, Strategy, Restriction) have their own `<Aggregate>Revision` as full snapshots with `caregiverID`, `recordedAt` and `basedOnRevisionID`; never edited or deleted. Undo appends a `voided` revision. Current state is the latest revision. Set-state records are updated in place.
- Source and origin: Goal, Strategy and Restriction carry `source` (care team member or caregiver) and `origin` (`prescribed`, `curated`, `aiSuggested`, `parentProposed`). Care Team Goals are `confirmed`; parent-proposed Goals start `proposed` with `proposedTo` set.
- Goal Periods: `GoalStore.startPeriod` takes a lineage choice per Goal (carried over, revised, new, retired) and applies it, closes the old period, all in one save. A revised Goal links by `revisedFrom`, and lineage must be traceable through every predecessor.
- Prompt Levels and Status Vocabulary terms are retire-only (kept for existing records, hidden from new choices); Criteria store the level ID plus an ordinal snapshot. A new Care Team Member copies the Family defaults.
- Restriction lookup: `GoalStore.restrictionSet()` returns Family and Goal Restrictions plus Child Profile sensitivities marked "avoid", read live (no copies), with `Family.restrictionSetVersion`. Any change to a Restriction or an "avoid" sensitivity increments the version in the same save. `Domain.Guardrail.check(items, restrictions, scope)` is pure: deterministic match first, then a scope step that is a no-op here and fails closed for AI items (Epic 13 fills it). A cached result is valid only for the same version.
- Time: instants plus the stored time zone identifier; `Domain.FamilyCalendar` (from the Family's `weekStart`, default Monday) is the only code that buckets days, weeks and ranges. A `weekStart` change takes effect from the next week.
- Curated content: JSON files under `Resources/Content/` (converted from the files moved in Story 26.1), each with `slug`, `contentVersion`, Domain and linked Goal Domains. `ContentLibrary` reads the bundle once, read-only, and every result passes `Guardrail.check` against the current set. Curated content is never stored; Family records reference it by ID and `contentVersion`. Tests fail on duplicate slug, missing field or failed tone check.
- Guardrail cases (moved in 26.1 to `LittleStepsTests/Guardrails/`) run as Swift tests: Restriction match, "avoid" sensitivity, prescribed flag, version change, unavailable check.
- Demo mode: Debug-only (`#if DEBUG`) `-demo-data` makes an in-memory container and `DemoData.load` writes through the Stores. `-screen data` opens a Debug-only data screen. `LittleStepsTour` opens it in demo mode and checks a dropped and a flagged item. Reuse the Epic 25 demo content where it fits.
- Tests use Swift Testing against an in-memory container; `Domain` imports only Foundation.

## UX & Interaction Patterns

- In demo mode a persistent "Demo data" label shows on every screen as text, not colour alone, with copy from the String Catalog (no hard-coded sentences).
- The Debug-only data screen lists the Child Profile, Care Team, Goals, Strategies, Restrictions and the Guardrail result for the starter Activities, with a visible "Demo data" label.
- The Care Team Member form defaults (copying the Family Status Vocabulary and Prompt Levels) are specified in EXPERIENCE.md.

## Cross-Story Dependencies

- Build order: 27.1 first; 27.2 and 27.3 need 27.1 and can run together; 27.4 needs 27.2 and 27.3; 27.5 needs 27.4; 27.6 needs all of them.
- Depends on Epic 26 (project, `LittleStepsSchemaV1` empty until now, String Catalog and tone check, `ArchitectureTests`, moved curated content and guardrail cases).
- Feeds Epic 3 (first launch and consent), Epics 4 to 6 (setup forms), Epics 7 to 12 (core loop), Epic 13 (AI scope rule), Epic 17 (backup) and Epic 28 (sharing).
