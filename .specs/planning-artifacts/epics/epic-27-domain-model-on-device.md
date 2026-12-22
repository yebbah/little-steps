---
epic: 27
title: Domain model on the device
status: planned
phase: P1
build-order: 2
---

# Epic 27: Domain model on the device

The Family's data lives on the iPhone in SwiftData: the Family and its Caregiver, the Child Profile, the Care Team, Goal Periods, Goals, Strategies and Restrictions. Every change goes through one write path that keeps history and attribution. The `Guardrail` checks every item against the Restrictions, and the curated content ships in the app. A Debug launch with `-demo-data` fills an in-memory store with an invented demo Family, so the core loop (Epics 7 to 12) can be built and tried before first launch and the setup screens exist.

Added by the sprint change of 2026-12-22 ([proposal](../sprint-change-proposal-2026-12-22.md)). It rebuilds on the device what Epic 25 built on the server (kept under the tag `archive/web-stack`). Epic issue #195. Stories are below for review; their sub-issues are created when the epic is approved.

**Done when:**
- A Debug build launched with `-demo-data` shows the demo Family's Child Profile, Care Team, Goals, Strategies and Restrictions on a Debug-only data screen, with a visible "Demo data" label, and the real store is untouched.
- `Guardrail.check` drops a curated item that matches a demo Restriction and flags a prescribed Activity instead of dropping it.
- None of the demo code, data or launch arguments exist in a Release build, and a test proves it.
- The Definition of done in the index is met (secret scan clean, full test suite passing, release note).

## Requirements covered

- **FRs:** none directly. Foundations (model and write path, no screens) for FR-1 (Family and Caregiver records, attribution), FR-2, FR-3, FR-4, FR-6, FR-7 and FR-8 (curated content). Their owning epics stay as in the index.
- **NFRs:** NFR-15 (content kept apart from code), privacy (§5: no identifiers in the model, data only on the phone).
- **Architecture (iPhone spine):** AD-2 (Family root, attribution, consent version), AD-3 (UUIDs, UUIDv5 for curated content), AD-4 (Stores and the single save), AD-5 (revisions), AD-7 (`FamilyCalendar`), AD-8 (ownership), AD-9 (Source, origin, write-once wording), AD-10 (Restriction set, `restrictionSetVersion`, `Guardrail`), AD-13 (versioned schema, cascade delete), AD-15 (curated content files), AD-18 (guardrail cases as tests).
- **Not in this epic:**
  - First launch, consent screens and creating the real Family (Epic 3). This epic adds the records and the `FamilyStore` methods Epic 3 calls.
  - Forms and editing screens (Epics 4, 5, 6), Activities and the Plan (Epics 7, 8), Practice Sessions and Observations (Epic 9).
  - The AI scope rule (Epic 13): the `Guardrail`'s scope step is a no-op here and fails closed for AI items.
  - Backup, restore and delete everything (Epic 17).
  - A Caregiver switcher: v1 has one Caregiver per Family (sharing is Epic 28).

## Build order

- 27.1 first.
- 27.2 and 27.3 need 27.1 and can run together.
- 27.4 needs 27.2 and 27.3. 27.5 needs 27.4.
- 27.6 needs all of the above.

## Stories

### Story 27.1: Family, Caregiver and the write path

As a developer,
I want one Family root, attribution and history built into every save,
So that every later model is written the same way and is ready for sharing later.

**Acceptance Criteria:**

**Given** `LittleStepsSchemaV1`
**When** this story adds models
**Then** it holds `Family` (`id`, `weekStart` default Monday, `restrictionSetVersion`, `consentVersion`, `consentedAt`, `createdAt`), `Caregiver` (`id`, `displayName`, `createdAt`) and `AuditEvent` (`id`, `kind`, `subjectID`, `caregiverID`, `at`; IDs, enums and timestamps only). Every stored property has a default and enums are raw strings (AD-13).
**And** `Family` owns its records with the `.cascade` delete rule, and a test deletes a Family and finds no orphan.

**Given** `FamilyStore`
**When** `createFamily(displayName:consentVersion:)` is called
**Then** it creates the one Family and its Caregiver in one save, and refuses a second Family (AD-2). `currentCaregiver` returns the phone's Caregiver; nothing else assumes there is only one.

**Given** the Store pattern (AD-4)
**When** a Store method changes data
**Then** it sets `caregiverID` and `recordedAt`, writes any revision and `AuditEvent`, and calls `save()` once. A nested call from another Store does not save; only the outermost does. A test proves that a failure inside a nested call saves nothing.
**And** a shared revision helper writes `<Aggregate>Revision` records as full snapshots with `basedOnRevisionID`, and a `voided` revision for undo (AD-5). Its tests use a test-only aggregate.

**Given** `Domain.FamilyCalendar`
**When** it buckets instants
**Then** day, week and date-range bucketing uses the Family's `weekStart` and the stored time zone identifier of each instant, and is the only code that buckets (AD-7). Tests cover a week start change (it takes effect the next week) and an instant near midnight in another time zone.

**Given** `ArchitectureTests`
**When** it runs
**Then** it also fails when a view sets a property on a saved `@Model` directly (a source scan for assignments on `@Model` types outside `Services` and draft structs).

### Story 27.2: Child Profile and Care Team

As a developer building the core loop,
I want the Child Profile and the Care Team stored the way the setup screens will write them,
So that Plan, Prep and Practice read the same data from day one.

**Acceptance Criteria:**

**Given** the schema
**When** this story adds models
**Then** it holds `ChildProfile` (nickname, optional age band, interests, materials and toys, sensitivities each with an "avoid" flag, engagement notes; no real name or date of birth, FR-2), `CareTeamMember` (role, discipline, Care Setting, optional display label; no name required, FR-3), `PromptLevel` (the Family's ordered list, retire-only) with per-member mappings, and `StatusVocabularyTerm` (per member, retire-only). Child Profile and Care Team Member are revisioned (AD-5).
**And** a new Care Team Member copies the Family default Status Vocabulary and Prompt Level list (EXPERIENCE.md › Care Team Member form).

**Given** `ChildStore` and `CareTeamStore`
**When** they save
**Then** they follow AD-4 and AD-8. Changing a sensitivity or its "avoid" flag increments `Family.restrictionSetVersion` in the same save (AD-10).
**And** retiring a Prompt Level or a Status Vocabulary term keeps it for existing records and hides it from new choices.

**Given** the read side
**When** a feature needs the data
**Then** it uses `@Query` or a Store read method; tests cover the default copy, retire-only rules, revisions and the version increment.

### Story 27.3: Goal Periods and Goals

As a developer building the core loop,
I want Goals with their Source, Review Status and lineage,
So that every screen shows a Care Team Goal and a parent-proposed Goal correctly.

**Acceptance Criteria:**

**Given** the schema
**When** this story adds models
**Then** it holds `GoalPeriod` (for a Care Team Member, start and end dates, optional label, status) and `Goal` (Domain, `originalText`, `caregiverText`, `source`, `origin`, type Structured or Narrative, optional parent long-term Goal, Criterion with kind, target, Prompt Level ID and ordinal snapshot, and Context, Goal Period, optional baseline, Review Status, `revisedFrom`, `proposedTo`, retired flag). Goals are revisioned (FR-4, FR-6, AD-5, AD-9).

**Given** `GoalStore`
**When** a Goal is created
**Then** a Care Team Goal is `confirmed` and a parent-proposed Goal is `proposed` with `proposedTo` set (AD-9).
**And** `originalText` can never change after creation; an edit writes `caregiverText`, and a test proves an attempt to change `originalText` throws.

**Given** a Goal Period change
**When** `GoalStore.startPeriod` runs with a lineage choice for each Goal (carried over, revised, new, retired)
**Then** carried-over Goals move, a revised Goal creates a new Goal linked by `revisedFrom` and closes the old one, retired Goals close read-only, and the old period closes, all in one save (FR-6). Lineage can be followed back through every predecessor.

### Story 27.4: Strategies, Restrictions and the Guardrail

As a Caregiver,
I want anything the app shows to be checked against what my care team told us to avoid,
So that nothing unsafe reaches Today, even before I can enter Restrictions myself.

**Acceptance Criteria:**

**Given** the schema
**When** this story adds models
**Then** it holds `Strategy` and `Restriction`, each with `originalText`, `caregiverText`, `source` and `origin`, attached to one or more Goals; a Restriction can also be Family-level. Both are revisioned (FR-7, AD-9).
**And** any `GoalStore` change to a Restriction increments `Family.restrictionSetVersion` in the same save.

**Given** `GoalStore.restrictionSet()`
**When** it is read
**Then** it returns the Family's and the Goals' Restrictions plus the Child Profile sensitivities marked "avoid", read live (no copies), with `restrictionSetVersion` (AD-10).

**Given** `Domain.Guardrail.check(items, restrictions, scope)`
**When** items are checked
**Then** the deterministic Restriction match runs first; an item that matches, or can't be checked, is dropped, and a prescribed Activity is kept with the flag "conflicts with a recorded Restriction — check with your therapist". The scope step is a no-op that fails closed for AI items (Epic 13 implements it).
**And** a cached result is valid only for the same `restrictionSetVersion`.
**And** the guardrail cases moved in Story 26.1 to `LittleStepsTests/Guardrails/` run as Swift tests, covering at least: a Restriction match, an "avoid" sensitivity match, a prescribed Activity flag, a version change, and an unavailable check (AD-18).

### Story 27.5: Curated content in the app

As a Caregiver,
I want the starter Activities, Cues and Coach Tips available on the phone,
So that Prep and Coach Tips never wait on AI or a connection.

**Acceptance Criteria:**

**Given** the curated content moved in Story 26.1 to `Resources/Content/`
**When** it is converted
**Then** each Activity, Cue and Coach Tip is a JSON item with a `slug`, `contentVersion`, Domain, linked Goal Domains and the fields DESIGN.md and FR-8 need, and its ID is the UUIDv5 of its slug under the namespace in `Domain` (AD-3).
**And** a test fails on a duplicate slug, a missing field, or an item whose text fails the tone check (AD-15).

**Given** `ContentLibrary`
**When** a feature asks for Activities or tips
**Then** it reads the bundle once, read-only, and every result has passed `Guardrail.check` against the current Restriction set (AD-10). Curated content is never written to the store; only Family-specific records reference it by ID and `contentVersion`.

### Story 27.6: Demo data and the "Demo data" label

As a developer or maintainer,
I want one launch argument to give me a believable demo Family,
So that I can build and try the core loop without any setup screens.

**Acceptance Criteria:**

**Given** a Debug build launched with `-demo-data`
**When** the app starts
**Then** the store is in memory, and `DemoData.load` writes through the Stores: one Family and Caregiver (consent given), a Child Profile with a nickname and two sensitivities (one "avoid"), two Care Team Members with different Status Vocabularies, a Goal Period with at least three Goals in different Domains (one Structured, one Narrative, one parent-proposed), Strategies, one Family-level Restriction and one Goal Restriction.
**And** all demo content is invented and generic: no real people, children, families, places or dates of birth. It reuses the Epic 25 demo content where it fits.
**And** the real store file is never opened in this mode, and a test checks it.

**Given** demo mode
**When** any screen is shown
**Then** a persistent "Demo data" label appears as text, not colour alone, with copy from the String Catalog.
**And** a Debug-only data screen (`-screen data`) lists the Child Profile, Care Team, Goals, Strategies and Restrictions, and the Guardrail result for the curated starter Activities. `LittleStepsTour` opens it in demo mode and checks a dropped and a flagged item.

**Given** a Release build
**When** it is inspected
**Then** `DemoData`, the data screen, the label and the launch arguments are absent (compiled out), and a test proves it.

**Given** the epic is complete
**When** it is closed
**Then** `ios/README.md` explains `-demo-data` and `-screen data`, and `docs/release-notes/epic-27-domain-model-on-device.md` is published.
