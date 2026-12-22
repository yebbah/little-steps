# Epic 26 Context: iPhone foundation

<!-- Compiled from planning artifacts. Edit freely. Regenerate with compile-epic-context if planning docs change. -->

## Goal

Give LittleSteps a native iPhone base set up like the maintainer's other SwiftUI apps: a generated Xcode project, one test command, CI on every pull request, a Release build that installs on a personal iPhone with a free Apple account, and a five-tab shell in the Playroom look with the shared components and a copy catalog with a tone check. The retired web and Java stack leaves `main` (it stays under the tag `archive/web-stack`). Feature epics then only assemble parts.

## Stories

- Story 26.1: The iPhone project, CI, and the web stack removed
- Story 26.2: Design tokens, type and Domain tints in SwiftUI
- Story 26.3: String Catalog and tone check
- Story 26.4: Core controls with VoiceOver semantics
- Story 26.5: Surfaces, feedback and labels
- Story 26.6: The tab shell, Settings and the component gallery

## Requirements & Constraints

- Everything stays on the phone: no server, no account, no network calls, no third-party packages unless vetted and pinned.
- iPhone only, portrait, iOS 27; no paid Apple Developer Program (free-account builds expire after 7 days and are reinstalled; data survives a reinstall).
- The signing team ID comes from the environment (`DEVELOPMENT_TEAM`) and is never committed. The repo is public: no personal data, secret values or absolute local paths in any file.
- Secret scan (gitleaks through `deploy/security-scan.sh secrets`) runs in the pre-commit hook and in CI. Never bypass it.
- Copy is warm and plain: no streaks, scores, "missed", "failed", exclamation-mark praise or countdowns. Every user-facing sentence comes from the String Catalog.
- Accessibility: VoiceOver labels, traits and values on every control; targets at least 48pt (Marks 72pt); Dynamic Type up to the largest accessibility size with reflow, not truncation; Reduce Motion respected; no state shown by colour alone.
- Each epic ends with a release note that includes the `xcodebuild` test counts and the secret scan result.

## Technical Decisions

- Project (AD-19): XcodeGen `ios/project.yml` generates `LittleSteps.xcodeproj` (git-ignored). Targets `LittleSteps` (app), `LittleStepsTests` (Swift Testing unit tests) and `LittleStepsTour` (UI tests), each with a scheme. Swift 6 language mode, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY: YES`; the Tour target uses `nonisolated` default isolation.
- Layers (AD-1): folders `App`, `Domain`, `Models`, `Services`, `Features`, `Shared`, `Resources`. `Domain` imports only Foundation; one feature area never names another's types. `ArchitectureTests` enforces both, with a negative test.
- Persistence (AD-13): one `ModelContainer` built in `LittleStepsApp` from a `VersionedSchema` (`LittleStepsSchemaV1`, empty until Epic 27) with a `SchemaMigrationPlan`. Models get default values and store enums as raw strings.
- Debug-only aids (AD-19): launch arguments such as `-inMemoryStore`, `-demo-data` and `-screen gallery` are read only inside `#if DEBUG`; a Release build contains none of them.
- Logging (AD-16): `os.Logger` with categories, values private by default; `CaregiverText` and `AIText` wrap free text and print as `[redacted]`.
- Copy (AD-15): `Resources/Localizable.xcstrings` plus a unit-test tone check over it; a test rejects `Text` built from string literals in `Features` and `Shared`.
- Supply chain (AD-20): gitleaks on commit and in CI; GitHub Actions pinned by SHA (`check-actions.sh`); no Swift packages without review.
- Release notes (AD-21): `deploy/release-notes.sh` reads test counts from the `xcodebuild` result bundle.
- CI: existing jobs "Checks (action pinning, shellcheck, records)" and "Secret scan (commit history)" plus a new job "iOS (xcodegen, xcodebuild test)" on a GitHub-hosted macOS runner, all required by branch protection. If no hosted runner has the iOS 27 SDK, record it and propose a self-hosted runner.

## UX & Interaction Patterns

- Playroom tokens from DESIGN.md: colours as asset-catalog light/dark pairs named after tokens; px read as pt; type in SF Pro mapped to Dynamic Type text styles; spacing, radius and target tokens in points; flat (no shadows, 1pt outlines); Domain tints with line icons, always labelled.
- System tab bar with five tabs: Today, Goals, Activities, Share, Family; Settings opens from Family with the theme choice (System, Light, Dark).
- Shared components: buttons (primary, secondary, quiet, danger), choice chips, Stepper, Helpful/Favourite/Hide toggles, text field, disclosure row, Status line (with Undo), Banner, sheets with a visible Close, Destructive confirm (plain and typed), Source badge, AI label.
- A Debug-only component gallery shows every component in light and dark, at default and AX5 sizes.

## Cross-Story Dependencies

- 26.1 is the base for everything. 26.2 and 26.3 need 26.1; 26.4 and 26.5 need 26.2 and 26.3; 26.6 needs 26.4 and 26.5.
- Epic 27 (on-device domain model) adds the models to `LittleStepsSchemaV1` and the demo data; Epic 3 (first launch and consent) builds on the tab shell.
- Content carried as data, not code: curated content and guardrail cases move into `ios/` in 26.1 (JSON conversion in Epic 27); the token values, copy catalog and tone word list come from the archive tag.
