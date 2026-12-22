---
name: 'LittleSteps v1 (iPhone)'
type: architecture-spine
purpose: build-substrate
altitude: feature
paradigm: 'layered SwiftUI app with a functional core (Finmo layout): pure Swift Domain, SwiftData Models, Services that own writes, Features per tab'
scope: 'LittleSteps v1 native iPhone app in ios/, FR-1 to FR-19 (P1 and P2), the whole system'
status: final
created: '2026-12-22'
updated: '2026-12-22'
binds: [FR-1, FR-2, FR-3, FR-4, FR-5, FR-6, FR-7, FR-8, FR-9, FR-10, FR-11, FR-12, FR-13, FR-14, FR-15, FR-16, FR-17, FR-18, FR-19]
sources:
  - ../../../specs/spec-little-steps/SPEC.md
  - ../../prds/prd-little-steps-2026-11-05/prd.md
  - ../../prds/prd-little-steps-2026-11-05/addendum.md
  - ../../sprint-change-proposal-2026-12-22.md
  - ../../ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md
  - ../../ux-designs/ux-little-steps-2026-11-05/DESIGN.md
companions: []
supersedes: ../architecture-little-steps-2026-11-05/ARCHITECTURE-SPINE.md
---

# Architecture Spine — LittleSteps v1 (iPhone)

Terms follow the PRD glossary (§3). FR and § references point to the PRD. This spine replaces the web spine of 2026-11-05, which is kept as a record; its decisions do not bind the iPhone app. AD numbers here are new. The last section maps the old numbers to the new ones.

## Design Paradigm

**One SwiftUI app, laid out like Finmo, with a functional core.** Rules that decide something (the Guardrail, measures, Plan generation, calendar bucketing, Summary drafting) are plain Swift in `Domain`, with no SwiftUI or SwiftData, and are unit-tested without a store. `Models` holds the SwiftData schema. `Services` hold the only code that writes to the store and the only code that touches Apple frameworks with side effects (AI, notifications, files, PDF, text recognition). `Features` are SwiftUI screens, one folder per tab or flow.

| Layer | Folder (`ios/LittleSteps/`) | Holds |
| --- | --- | --- |
| App | `App/` | `LittleStepsApp`, the `ModelContainer`, the root tab view, launch arguments, `DemoData` (Debug only) |
| Domain | `Domain/` | Value types, enums, `Guardrail`, `FamilyCalendar`, measures, Plan and Summary drafting, AI task input/output shapes |
| Models | `Models/` | `@Model` classes, the `VersionedSchema` list and the migration plan |
| Services | `Services/` | One `Store` per aggregate (the write path), `OnDeviceAI`, `ReminderScheduler`, `BackupService`, `CloudBackup`, `SummaryRenderer`, `TextReader` (P2), `ContentLibrary` |
| Features | `Features/<Area>/` | SwiftUI views and their view state |
| Shared | `Shared/` | Design tokens (`Theme`), shared components, the copy helpers |

```mermaid
graph TD
  App --> Features
  App --> Services
  App --> Models
  Features --> Services
  Features --> Domain
  Features --> Models
  Features --> Shared
  Services --> Domain
  Services --> Models
  Models --> Domain
  Shared --> Domain
```

An arrow means "may reference". `Domain` references only Foundation. One feature folder never references another; what two features share moves to `Shared`, `Services` or `Domain`.

## Invariants & Rules

### AD-1 — Layers and their dependency direction are closed

- **Binds:** all app code
- **Prevents:** domain rules that need SwiftUI or a store to test, and features that reach into each other's views and state.
- **Rule:**
  - References follow the diagram above and nothing else. `Domain` imports only Foundation. Only `Services` import side-effecting Apple frameworks (`FoundationModels`, `UserNotifications`, `Vision`, `PDFKit`/`UIGraphicsPDFRenderer`).
  - A unit test (`ArchitectureTests`) reads the source tree and fails on an import or a type reference that breaks the rule, including one feature folder naming a type declared in another. Adding a layer or an edge means amending this AD.

### AD-2 — One Family per phone, and every record hangs off it with attribution [ADOPTED]

- **Binds:** all Models; FR-1; Epic 28
- **Prevents:** records with no owner, which would make sharing a Family later a change of meaning rather than a sync job.
- **Rule:**
  - The store holds exactly one `Family` once consent is given. Every Family-owned `@Model` has a non-optional relationship (or `familyID`) to it.
  - Every record a person creates or changes stores `caregiverID` and `recordedAt`. In v1 that is always the phone's one Caregiver; code never assumes it.
  - Until consent is recorded, the app shows only first launch (FR-1). No Family data is written before it. Consent stores the version of the consent text; a new version asks again.

### AD-3 — IDs come from the app and never change

- **Binds:** every `@Model`; backups (AD-14); curated content (AD-15)
- **Prevents:** duplicate records after a restore, and curated IDs that change between builds.
- **Rule:**
  - Every `@Model` has `id: UUID`, set at creation, never reassigned. Relationships in backups are by ID.
  - A curated item's ID is a UUIDv5 of its `slug` under one fixed namespace UUID declared in `Domain`. Records that capture shown content (a Cue or tip that helped, tips displayed) also store its `contentVersion`.

### AD-4 — One write path: Stores apply commands, and write revisions and audit events in the same save

- **Binds:** all writes; FR-4, FR-6, FR-14, FR-18; §5 audit log
- **Prevents:** a screen that edits a saved record in place and skips history, attribution or the audit log, and two screens with different save rules for the same record.
- **Rule:**
  - Views never set properties on a saved `@Model`. They edit a draft value (a `Domain` struct) and hand it to the aggregate's `Store` (`GoalStore`, `PracticeStore`, …). Views may read with `@Query`.
  - A `Store` method validates, applies the change, writes the revision (AD-5) and any `AuditEvent`, then calls `save()` once. Either all of it is saved or none of it.
  - Each aggregate has exactly one `Store`. Ownership is in AD-8.
  - All Stores share the main `ModelContext`. When one operation spans aggregates (completing a session updates Library ranking; Appointment Feedback changes a Goal), the outer Store calls the other Store's method, which does not save; only the outermost method calls `save()`.

### AD-5 — Content records are revisioned; set-state records are not

- **Binds:** Goal, Strategy, Restriction, Child Profile, Care Team Member, Observation, Inventory item, Appointment Feedback, Summary draft; FR-4, FR-14
- **Prevents:** one builder updating in place while another expects history.
- **Rule:**
  - Each revisioned aggregate has its own `<Aggregate>Revision` model holding a full snapshot of the editable fields (not a diff). An edit appends one (`caregiverID`, `recordedAt`, `basedOnRevisionID`). Revisions are never changed or deleted, except by "delete everything" (AD-14). The current state is the latest revision.
  - Undo of a saved Observation appends a `voided` revision.
  - `basedOnRevisionID` is kept although v1 has one Caregiver, so a shared Family can mark concurrent edits later (Epic 28).
  - Plan items, Activity preferences (favourite, hidden) and reminder preferences are set-state records, updated in place.
  - `AuditEvent` is insert-only and holds IDs, enums and timestamps only.

### AD-6 — A Practice Session is a saved draft until the Review is saved

- **Binds:** FR-10, FR-12, FR-14; SPEC Resilience
- **Prevents:** a session lost when iOS kills the app, and Marks and the Review saved by different paths.
- **Rule:**
  - Starting a session creates a `PracticeSessionDraft` record. Its Marks, timer start, adapt and skip events, the tips shown and Helpful toggles are written to the draft as they happen.
  - `PracticeStore.completeSession` turns the draft into the Practice Session, its child records and the Review Observation in one save, and deletes the draft. "Not attempted" uses the same method. "Close without review" deletes the draft.
  - On launch, a draft older than 12 hours raises the stale-session prompt (UX).

### AD-7 — Time is stored as instants and bucketed only through FamilyCalendar

- **Binds:** FR-13, FR-14, FR-16, FR-17; the v1 success signal
- **Prevents:** screens that disagree about which day or week a record belongs to.
- **Rule:**
  - Records store `occurredAt: Date` and the time zone identifier in force when it happened. `recordedAt` is set by the Store.
  - All day, week and Goal Period bucketing goes through `Domain.FamilyCalendar`, built from the Family's `weekStart` (default Monday). No other code uses `Calendar` for bucketing.
  - A Plan is keyed by `weekStartDate`. Nothing is copied between weeks. A `weekStart` change takes effect from the next week.

### AD-8 — Ownership of shared domain concepts

- **Binds:** FR-3 to FR-8, FR-12 to FR-15, FR-17, FR-18
- **Prevents:** two Stores owning the same record.
- **Rule:**

  | Concept | Owning Store | Notes |
  | --- | --- | --- |
  | Family, Caregiver, consent | `FamilyStore` | |
  | Child Profile, sensitivities | `ChildStore` | A sensitivity marked "avoid" is read live by the Restriction lookup (AD-10), never copied. |
  | Care Team Member, Prompt Level list and mappings, Status Vocabulary | `CareTeamStore` | Levels and terms are retired, never deleted. Criteria and Observations store the level ID and a snapshot of its ordinal. |
  | Goal Period, Goal, Strategy, Restriction | `GoalStore` | A parent-proposed Goal names `proposedTo` (a Care Team Member). |
  | Activity (curated, prescribed, AI), Goal↔Activity links, favourite, hidden, engagement and tip ranking | `LibraryStore` | One ID space. Curated items are read from the bundle by `ContentLibrary`; only Family-specific records are stored. |
  | Practice Session, its draft, Observation, Inventory item | `PracticeStore` | An Inventory item is unique per (list, normalised text); a colliding create merges and the earliest `firstSeenAt` wins. |
  | Plan, reminder preferences | `PlanStore` | `ReminderScheduler` reads the Plan; it never writes it. |
  | Summary, Appointment Feedback | `SummaryStore` | Feedback changes Goals only through `GoalStore` methods (AD-12). |
  | Audit log | written by every Store, read by Settings | |

### AD-9 — Every record carries a typed Source and origin; Care Team wording is write-once [ADOPTED]

- **Binds:** FR-4, FR-5, FR-7, FR-9, FR-12, FR-17
- **Prevents:** AI or a Caregiver edit overwriting a therapist's wording.
- **Rule:**
  - Goal, Strategy, Restriction, Activity and Coach Tip carry `source` (`careTeamMember(id)` or `caregiver(id)`) and `origin` (`prescribed`, `curated`, `aiSuggested`, `parentProposed`).
  - `originalText` is write-once. A Caregiver edit or a simplification goes in `caregiverText`.
  - Prescribed Activities are never sent to AI.
  - Care Team Goals have Review Status `confirmed`; parent-proposed Goals start `proposed`.

### AD-10 — One Restriction lookup and one Guardrail, fail-closed [ADOPTED]

- **Binds:** FR-2, FR-7, FR-9, FR-11, FR-12, FR-13, FR-18; §5 clinical safety
- **Prevents:** sensitivities and Care Team Restrictions checked by different paths, and a therapist's Activity silently hidden.
- **Rule:**
  - `GoalStore.restrictionSet()` returns the Restrictions for the Family and its Goals plus the Child Profile sensitivities marked "avoid", with `Family.restrictionSetVersion`. Any Store that changes a Restriction or a sensitivity (`GoalStore`, `ChildStore`) increments it in the same save.
  - `Domain.Guardrail.check(items, restrictions, scope)` is pure: a deterministic Restriction match first, then the scope rule that can add "check with your therapist". It keeps the cases built in Epic 25.
  - Every path that shows Activities, Plan items, Prep cards or Coach Tips runs it, including curated content. A cached result is valid only for the same `version`.
  - Curated and AI items that fail, or can't be checked, are dropped. Prescribed Activities are never dropped: on a match they are shown with the "conflicts with a recorded Restriction — check with your therapist" flag.

### AD-11 — AI runs only on the device, through named tasks with allow-listed inputs

- **Binds:** FR-5, FR-9, FR-12, FR-16, FR-17; §5 privacy; SPEC Speed
- **Prevents:** child data sent off the phone, a feature prompting a model with whatever it holds, and tips that wait on a slow model.
- **Rule:**
  - Only `Services/OnDeviceAI` imports `FoundationModels`, and it uses only the on-device `SystemLanguageModel`. No cloud or third-party model provider is ever configured, although the framework supports them.
  - It exposes one function per named task: `extractDraftItems`, `suggestActivities`, `suggestCoachTips`, `describeProgress`, `draftSummaryText`, `suggestQuestions`. Each input is a `Domain` struct built only from allow-listed fields (the nickname or "the child", Goal, Strategy and Observation content), with no field for identifiers. Each output is a `@Generable` type.
  - Every output then passes AD-10 (suggestions, tips) or AD-12 (descriptive text) before it is shown.
  - Availability is checked first. When the model is unavailable, slow or fails, the product shows curated content or the app's own draft and says so. `suggestCoachTips` gives up after 1.5 seconds; curated tips are always shown first.

### AD-12 — AI text is cited and kept apart; only Appointment Feedback sets Goal status [ADOPTED]

- **Binds:** FR-16, FR-17, FR-18
- **Prevents:** a Summary sentence that cannot be traced to Observations, two implementations of the measures, and an AI-assigned "Achieved".
- **Rule:**
  - Per-Goal measures (consistency, performance, generalisation, Observation count, the "fewer than 5" flag) for a Goal lineage and date range are computed only by `Domain.GoalMeasures`. The Summary never aggregates Observations itself.
  - Each AI sentence carries at least one Observation ID from the requested scope; any sentence without one, or citing outside the scope, is dropped. AI sentences are stored apart from Caregiver-written text.
  - No AI output type has a status field. Goal status and Review Status change only through `GoalStore`, called from Appointment Feedback with a value the Caregiver picks.
  - Confirming a share freezes a snapshot of the Summary. `SummaryRenderer` makes the PDF from that snapshot on the phone, the share sheet opens with it, and the share is audited.

### AD-13 — Persistence is SwiftData with versioned schemas from the first release

- **Binds:** Models; every schema change
- **Prevents:** a schema change that breaks an installed store, and stores the app can't open after a 7-day reinstall.
- **Rule:**
  - The schema is declared as `LittleStepsSchemaV1: VersionedSchema` from Story 26.1 on, with a `SchemaMigrationPlan`. A change that needs more than a new defaulted property adds the next version and a stage.
  - Every stored property has a default value. Enums are stored as raw `String`s with a computed typed accessor (Finmo pattern).
  - Every Family-owned relationship from `Family` uses the `.cascade` delete rule, so deleting the Family deletes all its records.
  - There is one `ModelContainer`, made in `App`. Debug launch arguments `-inMemoryStore` and `-demo-data` make it in memory. Writes use the main context only (AD-4); no background context writes in v1.

### AD-14 — Backup, restore and "delete everything" have one owner and reach every record

- **Binds:** §5 export, deletion; FR-5 originals; Epic 17
- **Prevents:** a record type left out of the backup, and a restore that half-merges.
- **Rule:**
  - `BackupService` owns export, restore and wipe. The backup is a versioned `Codable` JSON document of DTOs, separate from the `@Model` types, with its own `version` (Finmo pattern). A unit test fails if an `@Model` type is neither in the backup nor listed as excluded (drafts, caches).
  - Restore replaces everything, keeping IDs (AD-3). It is audited.
  - `CloudBackup` writes the same file to an iCloud Drive folder the Caregiver picks once (a security-scoped bookmark), at most daily. It is a file, not iCloud sync.
  - "Delete everything" needs a typed confirmation, deletes the Family (cascading, AD-13) and any draft, and removes kept originals, the backup-folder bookmark and preferences.
  - Backup files are not encrypted; the UI says so where the file is made.

### AD-15 — UI copy lives in a String Catalog; curated content lives in reviewed bundled files

- **Binds:** SPEC Language, Tone; FR-8, FR-11, FR-12
- **Prevents:** hard-coded sentences, and curated content changed without professional review.
- **Rule:**
  - All UI copy is in `Localizable.xcstrings`. A unit test runs the tone check (no streaks, scores or "missed") over the catalog.
  - Curated Activities, Cues and Coach Tips are JSON files under `Resources/Content/`, each with a `slug` and `contentVersion`. They are read-only at runtime and read through `ContentLibrary` only.

### AD-16 — Child content is never logged

- **Binds:** SPEC Observability; all code
- **Prevents:** a log line or crash message carrying Observation text, a nickname or a prompt.
- **Rule:**
  - Logging uses `os.Logger`. Values are interpolated with the default (private) privacy; `.public` is allowed only for IDs, enums, counts and durations.
  - Free text from the Caregiver or AI is held in types (`CaregiverText`, `AIText`) whose `description` is `[redacted]`. Prompts and model output are never logged.
  - Nothing is collected from users. AI evaluation figures come from the evaluation run (AD-18).

### AD-17 — Reminders are local notifications from one scheduler

- **Binds:** FR-13; EXPERIENCE reminder rules
- **Prevents:** duplicate or stale reminders, and reminders that mention missed practice.
- **Rule:**
  - `ReminderScheduler` is the only code that calls `UNUserNotificationCenter`. It rebuilds pending requests from the Plan and the reminder preferences when either changes and when the app comes to the foreground.
  - Request identifiers are derived from the Plan day, so a rebuild never duplicates. At most one reminder per Plan day, none on a day with no Plan item. Wording comes from the String Catalog.
  - Permission is asked in context, when the Caregiver turns reminders on, never at first launch.

### AD-18 — Tests: domain units, a scripted UI tour, and the guardrail evaluation set as a gate

- **Binds:** all stories; FR-9, FR-12; SPEC release notes
- **Prevents:** domain rules tested only through the UI, and AI features released without the evaluation set.
- **Rule:**
  - `LittleStepsTests` (Swift Testing) covers `Domain`, the Stores and `BackupService` against an in-memory container. `ArchitectureTests` (AD-1) lives there.
  - `LittleStepsTour` (UI tests) drives the app through launch arguments (`-demo-data`, `-screen`, `-tab`) and covers each story's flow.
  - The guardrail evaluation set (at least 30 cases) is data under `LittleStepsTests/Guardrails/`. CI runs it against the curated path and `Guardrail`. Before a release that ships an AI feature, it is also run against the on-device model on a supported iPhone, and the result is recorded in the release note.

### AD-19 — Build, sign and install like Finmo; nothing personal is committed [ADOPTED]

- **Binds:** FR-19; CI
- **Prevents:** a hand-edited Xcode project that drifts from `project.yml`, and a signing team committed to the repo.
- **Rule:**
  - `ios/project.yml` (XcodeGen) is the source of the project. The generated `.xcodeproj` is not committed.
  - Targets: `LittleSteps` (app), `LittleStepsTests`, `LittleStepsTour`, each with its own scheme, as in Finmo. Settings: Swift 6 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY: YES`, deployment target iOS 27.0, iPhone only, portrait.
  - `DEVELOPMENT_TEAM` comes from the environment (`${DEVELOPMENT_TEAM}`) and is never committed.
  - CI (GitHub Actions, macOS runner) runs `xcodegen generate`, then `xcodebuild test` for the `LittleSteps` scheme on a simulator, on every pull request.
  - `DemoData` and every development launch argument are inside `#if DEBUG`.

### AD-20 — Supply chain: a secrets scan on every commit, and packages only when pinned and checked

- **Binds:** NFR-20; all commits
- **Prevents:** a committed secret, and an unvetted dependency.
- **Rule:**
  - The pre-commit hook and CI run gitleaks on the change. A finding blocks.
  - Third-party Swift packages are avoided. One that is added is pinned to an exact version in `project.yml`, listed in the release note, and checked against published advisories before it is added and before each release; a KEV, High or Critical finding blocks.

### AD-21 — Every completed epic ships a release note [ADOPTED]

- **Binds:** every epic; NFR-22
- **Prevents:** an epic closed without a record of what changed and its test evidence.
- **Rule:**
  - An epic closes only with `docs/release-notes/epic-NN-<slug>.md` from the template. Required sections stay: summary, new features, changes, integration notes (schema versions, backup format version, launch arguments), security (secrets scan, packages), code quality, test results (new tests and the full suite with counts), known issues.
  - The release-note tooling reads `xcodebuild` test results instead of the web reports.

## Consistency Conventions

| Concern | Convention |
| --- | --- |
| Naming | PRD glossary terms verbatim in types (`PracticeSession`, `CoachTip`, `GoalPeriod`, `CareTeamMember`). Stores are `<Aggregate>Store`. Files are named after their main type. |
| IDs | `UUID` (curated: UUIDv5 from slug), AD-3. |
| Dates | `Date` instants plus a time zone identifier; ISO 8601 in backups; bucketing via `FamilyCalendar` (AD-7). |
| Attribution | `caregiverID` and `recordedAt` set by the Store (AD-2, AD-4). |
| Units | Criterion kind ∈ {trials, durationMinutes, count, frequencyPerSession}. Observations store values in the Goal's Criterion kind. Prompt Level stored as ID plus ordinal snapshot. |
| Errors | Store methods `throw` typed `Domain` errors; views map them to String Catalog messages. No raw error text is shown. |
| Concurrency | Main-actor by default (build setting). Pure `Domain` types are `nonisolated` and `Sendable`. AI calls are `async` with a timeout. |
| Config | Build settings and launch arguments only. User preferences in `UserDefaults` through one `Prefs` key list. No secrets. |
| Design | Tokens and components in `Shared/Theme` from DESIGN.md (flat "Playroom", no shadows, thin borders). Dynamic Type and VoiceOver labels on every control. |

## Stack

Reality-checked on 2026-12-22 against the maintainer's Mac and the Finmo project. The code owns this section once Story 26.1 lands.

| Name | Version |
| --- | --- |
| Xcode | 27.2 (27B52) |
| Swift compiler / language mode | 6.4.2 / Swift 6 |
| iOS deployment target | 27.0 (simulator runtime 27.2) |
| SwiftUI, SwiftData, Foundation Models, UserNotifications, Vision, PDFKit | iOS 27 SDK |
| Swift Testing, XCTest (UI tour) | Xcode 27.2 |
| XcodeGen | 2.48.0 (Homebrew) |
| gitleaks | current release at Story 26.1, pinned in the hook and CI |
| Third-party Swift packages | none |

## Structural Seed

### Runtime

```mermaid
graph LR
  subgraph phone["iPhone (iOS 27)"]
    app["LittleSteps app"]
    store[("SwiftData store, iOS data protection")]
    fm["Apple Intelligence on-device model"]
    un["Local notifications"]
    app --> store
    app --> fm
    app --> un
  end
  drive[("iCloud Drive folder: backup file")]
  share["Share sheet: Summary PDF"]
  app -- "file, daily, Caregiver's choice" --> drive
  app -- "Caregiver confirms" --> share
  subgraph mac["Mac (development)"]
    xcode["Xcode + XcodeGen"]
  end
  xcode -- "free account install, every 7 days" --> app
  ci["GitHub Actions macOS runner: xcodebuild test"]
```

| | Development | v1 use | Later (paid program) |
| --- | --- | --- | --- |
| Build | `xcodegen generate`, Xcode | Release build from Xcode | Archive |
| Install | Simulator | Maintainer's iPhone, free account, 7-day reinstall | TestFlight, App Store |
| Data | In-memory with `-demo-data` | On the phone, backup file to iCloud Drive | Plus sharing (Epic 28) |
| AI | Curated fallback on the simulator | On-device model where available | Same |

### Core entities (names and relationships only)

```mermaid
erDiagram
  FAMILY ||--|{ CAREGIVER : has
  FAMILY ||--|| CHILD_PROFILE : has
  FAMILY ||--o{ CARE_TEAM_MEMBER : has
  FAMILY ||--o{ PROMPT_LEVEL : orders
  CARE_TEAM_MEMBER ||--o{ GOAL_PERIOD : "periods of"
  GOAL_PERIOD ||--o{ GOAL : contains
  GOAL ||--o| GOAL : "revised from"
  GOAL ||--o{ STRATEGY : has
  GOAL ||--o{ RESTRICTION : has
  FAMILY ||--o{ RESTRICTION : "family-level"
  GOAL }o--o{ ACTIVITY : "linked to"
  FAMILY ||--o{ PLAN : "one per week"
  PLAN ||--o{ PLAN_ITEM : holds
  FAMILY ||--o| PRACTICE_SESSION_DRAFT : "open session"
  PRACTICE_SESSION ||--o{ MARK : records
  PRACTICE_SESSION ||--o| OBSERVATION : "reviewed by"
  OBSERVATION ||--|{ OBSERVATION_REVISION : history
  OBSERVATION }o--|| GOAL : about
  OBSERVATION }o--o| INVENTORY_ITEM : notes
  FAMILY ||--o{ SUMMARY : drafts
  SUMMARY }o--|| CARE_TEAM_MEMBER : for
  FAMILY ||--o{ APPOINTMENT_FEEDBACK : records
  FAMILY ||--o{ IMPORT_DOCUMENT : "kept originals (P2)"
  FAMILY ||--o{ AUDIT_EVENT : logs
```

Curated Activities and Coach Tips are bundle content (AD-15), referenced by ID; only Family-specific Activities (prescribed, AI-suggested) are stored.

### Source tree

```text
ios/
  project.yml              # XcodeGen source of the project (AD-19)
  README.md                # generate, test, install (FR-19)
  Support/                 # Info.plist additions, launch screen
  LittleSteps/
    App/  Domain/  Models/  Services/  Features/<Area>/  Shared/
    Resources/             # Assets, Localizable.xcstrings, Content/ (curated JSON)
  LittleStepsTests/        # Swift Testing; Guardrails/ evaluation cases
  LittleStepsTour/         # UI tour
.githooks/                 # pre-commit: gitleaks (AD-20)
docs/release-notes/        # TEMPLATE.md + one note per epic (AD-21)
```

## Capability → Architecture Map

| Capability | Lives in | Governed by |
| --- | --- | --- |
| FR-1 Caregiver and Family on this iPhone | `Features/FirstLaunch`, `FamilyStore` | AD-2, AD-4 |
| FR-2 Child Profile | `ChildStore` | AD-5, AD-10 |
| FR-3 Care Team Members | `CareTeamStore` | AD-5, AD-8 |
| FR-4 Manual Goals | `GoalStore` | AD-5, AD-8, AD-9 |
| FR-5 Import (P2) | `TextReader`, `OnDeviceAI`, `Features/Import` | AD-9, AD-11, AD-14; Deferred |
| FR-6 Goal Periods and lineage | `GoalStore` | AD-7, AD-8 |
| FR-7 Strategies, Restrictions, prescribed Activities | `GoalStore`, `LibraryStore` | AD-8, AD-9, AD-10 |
| FR-8 Activity library | `ContentLibrary`, `LibraryStore` | AD-3, AD-8, AD-15 |
| FR-9 AI Activity suggestions (P2) | `OnDeviceAI`, `LibraryStore` | AD-10, AD-11, AD-18 |
| FR-10 Prep, activity, review | `Features/Practice`, `PracticeStore` | AD-6 |
| FR-11 Prep card | `Features/Practice`, `ContentLibrary` | AD-10, AD-15 |
| FR-12 Marks and Coach Tips | `PracticeStore`, `LibraryStore`, `OnDeviceAI` | AD-6, AD-10, AD-11 |
| FR-13 Weekly Plan and reminders | `PlanStore`, `ReminderScheduler`, `Domain` Plan drafting | AD-7, AD-10, AD-17 |
| FR-14 Review and Log a moment | `PracticeStore` | AD-3, AD-5, AD-6, AD-7 |
| FR-15 Inventory and tagged notes (P2) | `PracticeStore` | AD-5, AD-8 |
| FR-16 Progress view | `Domain.GoalMeasures`, `Features/Progress` | AD-7, AD-12 |
| FR-17 Period Summary, PDF, share | `SummaryStore`, `SummaryRenderer` | AD-12 |
| FR-18 Appointment Feedback | `SummaryStore` → `GoalStore` | AD-8, AD-12 |
| FR-19 Build and install | `ios/project.yml`, CI | AD-13, AD-18, AD-19 |
| §5 Backup, restore, delete, audit log | `BackupService`, `CloudBackup`, Stores | AD-4, AD-5, AD-14 |
| Supply chain, release notes | `.githooks/`, CI, `docs/release-notes/` | AD-20, AD-21 |

## Deferred

- **Sharing a Family (Epic 28).** Needs the paid program and a choice between Core Data with `CKShare` and SwiftData with a custom `CKSyncEngine` sync. AD-2, AD-3 and AD-5 keep the model ready for either.
- **Backup encryption.** A passphrase-protected backup is decided in Epic 17. Until then AD-14's UI note stands.
- **Text recognition and covering details (FR-5, P2).** The gated sequence (read → cover → extract → review), the retention of originals (12 months, `retainUntil`) and the rule that nothing leaves the phone are fixed; the Vision API choice is made at the start of the FR-5 epic.
- **Apple's Evaluations framework.** It may replace the hand-run on-device evaluation in AD-18; evaluated when Epic 13 starts.
- **iPad and other platforms.** Out of v1. The layering keeps `Domain` portable.
- **Summary PDF layout.** Follows DESIGN.md; only on-device rendering from a snapshot is fixed (AD-12).
- **CI runner image.** AD-19 assumes a GitHub-hosted macOS runner with an Xcode that has the iOS 27 SDK; Story 26.1 confirms it or falls back to a self-hosted runner.
- **Therapist logins and more than one child (v2).** `source` and the Family root leave room for both.

## From the web spine

| Web AD | Fate | Here |
| --- | --- | --- |
| Paradigm, AD-1, AD-28 | Rewritten | Design Paradigm, AD-1 |
| AD-2 Tenancy | Retired | One Family per phone: AD-2 |
| AD-3 Keycloak | Retired | AD-2 (consent, no sign-in) |
| AD-4 IDs | Kept, adapted | AD-3 |
| AD-5 Outbox, AD-15 Offline snapshot, AD-17 Jobs | Retired | AD-4 write path, AD-17 reminders |
| AD-6 Revisions | Kept | AD-5 |
| AD-7 Session | Kept, simplified | AD-6 |
| AD-8 Time | Kept, simplified | AD-7 |
| AD-9 Ownership | Kept | AD-8 |
| AD-10 Source and origin | Kept | AD-9 |
| AD-11 Guardrail | Kept | AD-10 |
| AD-12 AI tasks | Rewritten | AD-11 |
| AD-13 Cited AI text | Kept | AD-12 |
| AD-14 Import | Rewritten | Deferred (FR-5), AD-11 |
| AD-16 Deletion, export | Rewritten | AD-14 |
| AD-18 Copy and content | Kept | AD-15 |
| AD-19 Logging | Kept | AD-16 |
| AD-20 API and migrations | Rewritten | AD-13 |
| AD-21 Encryption | Rewritten | AD-14 (iOS data protection, backup note) |
| AD-22 Deployable, AD-23 Client data layer | Rewritten | AD-19, AD-13 |
| AD-24 Tests | Rewritten | AD-18 |
| AD-25 Vulnerability gate, AD-26 Hardened images | Rewritten, retired | AD-20 |
| AD-27 Release notes | Kept | AD-21 |
