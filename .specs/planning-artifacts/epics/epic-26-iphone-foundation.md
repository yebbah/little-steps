---
epic: 26
title: iPhone foundation
status: planned
phase: P1
build-order: 1
---

# Epic 26: iPhone foundation

A developer generates, tests and installs the LittleSteps iPhone app the same way as Finmo. The app opens to a five-tab shell in the Playroom look, with the shared SwiftUI components every feature screen uses and a copy catalog with a tone check. The web and Java stack leaves `main`. Feature epics then only assemble parts.

Added by the sprint change of 2026-12-22 ([proposal](../sprint-change-proposal-2026-12-22.md)). It replaces Epics 1 and 2, which are superseded and kept under the tag `archive/web-stack`. Epic issue #194. Stories are below for review; their sub-issues are created when the epic is approved.

**Done when:**
- `xcodegen generate` and one `xcodebuild test` command build and test the app on a simulator, and CI runs them on every pull request.
- A Release build installs on the maintainer's iPhone with the commands in `ios/README.md`, with `DEVELOPMENT_TEAM` from the environment.
- The app opens to the five tabs (Today, Goals, Activities, Share, Family) with placeholder screens, and Settings opens from Family with the theme choice.
- The component gallery (Debug only, launch argument `-screen gallery`) shows every Epic 26 component in light and dark, at the default text size and at the largest accessibility size. A test checks that a Release build has no gallery.
- `backend/`, `frontend/`, `deploy/` (except the scripts CI still uses), `content/`, `eval/`, `security/exceptions.yaml` and their docs are gone from `main`.
- The Definition of done in the index is met (secret scan clean, full test suite passing, release note).

## Requirements covered

- **FRs:** FR-19 (build and install).
- **NFRs:** NFR-8 (tone), NFR-14 (accessibility), NFR-15 (language), NFR-20 (supply chain: secret scan, no unvetted packages), NFR-22 (release notes). NFR-9, NFR-10 (PWA, browsers) and NFR-21 (hardened images) are retired.
- **Architecture (iPhone spine):** AD-1 (layers and `ArchitectureTests`), AD-13 (the empty `LittleStepsSchemaV1` and the one `ModelContainer`), AD-15 (String Catalog, tone check), AD-16 (`Logger`, redacted text types), AD-18 (test targets), AD-19 (XcodeGen, targets, signing, CI, Debug-only aids), AD-20 (secret scan, package policy), AD-21 (release notes from `xcodebuild` results).
- **UX:** DESIGN.md tokens, colours, type (Dynamic Type mapping), spacing, radii, flat rule, Domain tints and icons, tab bar; EXPERIENCE.md Interaction Primitives, Accessibility Floor, Voice and Tone, and the shared components (Status line, Banner, sheets, chips, Stepper, toggles, Destructive confirm, Source badge, AI label). These were UX-DR1–14, UX-DR16–29, UX-DR110–124 and UX-DR135–137, read through the 2026-12-22 UX changes.
- **Carried over as content, not code:** the token values, the copy catalog and the tone-check word list from Epic 2 (under the archive tag).
- **Not in this epic:**
  - Data models, demo data and the `Guardrail` (Epic 27).
  - First launch and consent (Epic 3).
  - Feature components such as the Today card, Prep card, Mark button and Review form come with their feature epics.
  - Local notification permission (Epic 16) and the share sheet (Epic 14).
  - The manual VoiceOver pass (Epic 24, P2).

## Build order

- 26.1 first; it is the base for everything else.
- 26.2 and 26.3 need 26.1 and can run together.
- 26.4 and 26.5 need 26.2 and 26.3 and can run together.
- 26.6 needs 26.4 and 26.5.

## Stories

### Story 26.1: The iPhone project, CI, and the web stack removed

As a developer,
I want an iPhone project set up exactly like Finmo, tested in CI, with the retired web stack gone,
So that every later story starts from one clean, reproducible base.

**Acceptance Criteria:**

**Given** a Mac with Xcode 27 and XcodeGen
**When** the developer runs `xcodegen generate` in `ios/`
**Then** it produces `LittleSteps.xcodeproj` with the targets `LittleSteps`, `LittleStepsTests` and `LittleStepsTour`, each with its own scheme, from `ios/project.yml`. The project file is git-ignored (AD-19).
**And** the settings are Swift 6 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY: YES`, deployment target iOS 27.0, iPhone only, portrait, and `DEVELOPMENT_TEAM: "${DEVELOPMENT_TEAM}"`. A test in `deploy/tests/` fails if a team ID is ever committed in `project.yml`.
**And** the source folders are `App`, `Domain`, `Models`, `Services`, `Features`, `Shared` and `Resources` (AD-1).

**Given** the generated project
**When** the developer runs the one test command in `ios/README.md` (`xcodebuild test` on the `LittleSteps` scheme and a named simulator)
**Then** `LittleStepsTests` runs with Swift Testing and passes. It includes `ArchitectureTests` (AD-1): a test that fails when a file in `Domain` imports anything but Foundation, or a file in one `Features/<Area>` folder names a type declared in another. A negative test proves it fails on a planted violation.
**And** `LittleStepsTour` launches the app and finds the root view.

**Given** the app target
**When** it launches
**Then** `LittleStepsApp` makes one `ModelContainer` from `LittleStepsSchemaV1` (no models yet) with a `SchemaMigrationPlan`. `-inMemoryStore` makes it in memory, and every launch argument is read inside `#if DEBUG` (AD-13, AD-19).
**And** `Logger` categories exist with private-by-default values, and the types `CaregiverText` and `AIText` describe themselves as `[redacted]`, with a test (AD-16).

**Given** a pull request
**When** CI runs
**Then** a new job "iOS (xcodegen, xcodebuild test)" on a GitHub-hosted macOS runner generates the project and runs the unit tests, and fails the pull request if they fail. If no hosted runner has the iOS 27 SDK, the story records that and proposes a self-hosted runner before merging (spine Deferred).
**And** the job is added to branch protection with the two existing jobs.

**Given** the maintainer's iPhone and a free Apple account
**When** they follow `ios/README.md`
**Then** a Release build installs and opens. The README covers `export DEVELOPMENT_TEAM=…`, generating, testing, installing, the 7-day reinstall, and that data survives a reinstall.

**Given** the tag `archive/web-stack` exists on GitHub
**When** this story lands
**Then** `backend/`, `frontend/`, `content/` and `eval/` are deleted. From `deploy/` only `security-scan.sh` (secret scan and tool install), `check-actions.sh`, `check-records.sh`, `release-notes.sh` and their tests stay; everything else in it is deleted, as are `security/exceptions.yaml` and the image manifests. The curated content and guardrail cases are kept by moving them: `content/` to `ios/LittleSteps/Resources/Content/` (converted to JSON in Epic 27) and `eval/guardrails/` to `ios/LittleStepsTests/Guardrails/`.
**And** `security-scan.sh` keeps only `secrets` and `install-tools` (gitleaks only), and its tests pass.
**And** `AGENTS.md` (stack line), `docs/CONTRIBUTING.md` (CI, security gate, scan cadence, finishing a story or epic), the README (prerequisites, setup, development, layout, versions, CI), `docs/architecture.md` (redrawn from the spine), `docs/workflow.md` and the release-note template describe the iPhone app only.
**And** `release-notes.sh` reads the test counts from the `xcodebuild` result bundle instead of the Maven and Vitest reports (AD-21).

### Story 26.2: Design tokens, type and Domain tints in SwiftUI

As a developer,
I want the Playroom tokens as SwiftUI values,
So that every screen uses the same colours, type, spacing and shapes without hard-coding them.

**Acceptance Criteria:**

**Given** DESIGN.md's colour tokens
**When** `Shared/Theme` is built
**Then** every colour token is an asset-catalog colour with a light and a dark value, named after its token, and a unit test reads DESIGN.md and fails if a token is missing or its hex value differs.
**And** the app follows the system appearance, with a manual override (System, Light, Dark) stored in `Prefs` and applied at the root.

**Given** the type tokens
**When** a view uses one
**Then** it gets SF Pro at the token's weight, scaled with its Dynamic Type text style (`display` → Large Title, `title` → Title 1, `heading` → Title 3, `cue` → Title 3 semibold, `body` → Body, `label` → Callout bold, `body-sm` → Subheadline, `section-label` and `meta` → Footnote). A test checks the mapping against DESIGN.md.

**Given** the spacing, radius and target tokens
**When** a view lays out
**Then** it uses `Theme.spacing`, `Theme.radius` and `Theme.target` values in points, never literals. Nothing has a shadow; edges are 1pt (`outline`, `outline-strong`) (DESIGN.md › Elevation).

**Given** a Domain name
**When** `Theme.domainTint(for:)` is called
**Then** it returns its Domain family's tint (DESIGN.md mapping, unmapped → `domain-other`) and the family's line icon, and the Domain label always travels with it.

### Story 26.3: String Catalog and tone check

As a developer,
I want every user-facing sentence in one catalog with an automatic tone check,
So that copy stays warm and translatable, and no screen hard-codes text.

**Acceptance Criteria:**

**Given** the copy catalog from Epic 2 (archive tag)
**When** it is carried over
**Then** `Resources/Localizable.xcstrings` holds every carried key that still applies on the iPhone. Keys for sign-in, invites, sync, offline, browsers and security notices are not carried. The 2026-12-22 EXPERIENCE copy (first launch, cover review, backup, delete everything, Apple Intelligence unavailable) is added.

**Given** the catalog
**When** the unit tests run
**Then** a tone check fails on banned words and patterns (streaks, scores, "missed", "failed", exclamation-mark praise, countdowns), using the Epic 2 word list, and a negative test plants one and sees it fail (AD-15, NFR-8).
**And** a test fails if any SwiftUI `Text` in `Features` or `Shared` is built from a string literal instead of a catalog key (except the gallery's sample data, which is Debug only).

### Story 26.4: Core controls with VoiceOver semantics

As a Caregiver who may use VoiceOver or large text,
I want every control to be named, sized and announced correctly,
So that the app works one-handed, by voice and with a screen reader.

**Acceptance Criteria:**

**Given** the shared controls: primary, secondary, quiet and danger buttons; single- and multi-select choice chips; the Stepper (paired and single); Helpful, Favourite and Hide toggles; the text field; the disclosure row
**When** they are built in `Shared`
**Then** each matches DESIGN.md › Components and has the semantics in EXPERIENCE.md › Accessibility Floor: label, trait, value or state. Targets are at least 48pt (Marks 72pt).
**And** the Stepper clamps at 0, "−" at 0 does nothing and reads "0, minimum", Succeeded can't exceed Tried (with the inline message), and it is adjustable by swipe in VoiceOver.
**And** no state is shown by colour alone: selected chips and on toggles show a check glyph or text.

**Given** the largest accessibility text size
**When** the controls render
**Then** labels wrap, nothing truncates, and inline label-plus-control layouts stack (DESIGN.md › Reflow).

**Given** Reduce Motion is on
**When** a control changes state
**Then** it changes without animation.

### Story 26.5: Surfaces, feedback and labels

As a Caregiver,
I want confirmations, notices and confirm steps to behave the same everywhere,
So that I always know what happened and can undo it.

**Acceptance Criteria:**

**Given** an action that saves or changes something
**When** it completes
**Then** the Status line shows the message under the screen title, with Undo where the action is one tap, and VoiceOver announces it after the title is focused. It stays until the next action or navigation (EXPERIENCE.md › Status line).

**Given** a persistent notice
**When** a Banner is shown
**Then** it has at most one action, stacks newest first and never blocks the screen.

**Given** a sheet
**When** it opens
**Then** it uses system detents, has a visible Close, focuses its heading and returns focus to the control that opened it. Swiping is never the only way out.

**Given** the Destructive confirm in its plain and typed variants
**When** the typed variant's Danger button is pressed before the text matches
**Then** focus moves to the field and the instruction ("Type DELETE to confirm") shows inline; Cancel changes nothing.

**Given** a record with a Source or an AI origin
**When** it is shown
**Then** the Source badge and the AI label are text pills, never colour only.

### Story 26.6: The tab shell, Settings and the component gallery

As a Caregiver,
I want to open the app and reach every part of it in one tap,
So that the structure is there before any feature screen.

**Acceptance Criteria:**

**Given** the app launches
**When** the root view appears
**Then** the system tab bar shows Today, Goals, Activities, Share and Family with line icons and labels, styled per DESIGN.md › Tab bar, each opening a placeholder screen with its title. VoiceOver focus lands on the title after a tab change.
**And** Family → Settings opens Settings with the theme choice (System, Light, Dark) from Story 26.2.

**Given** a Debug build launched with `-screen gallery`
**When** the gallery opens
**Then** it shows every Epic 26 component in every state, and can switch light/dark and the text size. `LittleStepsTour` walks the five tabs, Settings and the gallery at the default size and at AX5.
**And** a test checks that the gallery and every development launch argument are compiled out of a Release build.

**Given** the epic is complete
**When** the release note is written
**Then** `docs/release-notes/epic-26-iphone-foundation.md` records the new tests and the full suite counts from `xcodebuild`, the secret scan, the absence of third-party packages, and the install steps.
