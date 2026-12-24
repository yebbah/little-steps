# Release note: Epic 27, Domain model on the device

<!--
Written by hand in the format of epic-26-iphone-foundation.md (the generated sections are filled from the
repository). The repository is public: no personal data, no absolute local paths, no secret values.
-->

| | |
|---|---|
| Epic | 27, Domain model on the device |
| Generated | 2026-12-23 |
| Commit | f1b0b99 |
| Compared with | tag `epic-26` |

Status: done

## Summary

The iPhone app now has its data foundation in SwiftData: the Family and its Caregiver, the Child Profile, the Care Team, Goal Periods, Goals, Strategies and Restrictions. Every change goes through one write path that keeps history and attribution. One Guardrail checks every shown item against the Restrictions, and an invented starter library of Activities, Cues and Coach Tips ships in the app. A Debug-only demo Family lets the core loop be built and tried before first launch and the setup screens exist.

There are still no setup or editing screens: first launch and consent (Epic 3) and the forms (Epics 4 to 6) call the Stores added here.

## New features

- **Story 27.1, Family, Caregiver and the write path** (#211, PR #237). The Family root, its Caregiver, the audit log and the one write path (`StoreContext`) that attributes and saves once. Days and weeks are worked out in one place from the Family's first day of the week.
- **Story 27.2, Child Profile and Care Team** (#212, PR #241). The Child Profile (nickname, optional age band, sensitivities with "avoid"), Care Team Members, and per-member Prompt Level wording and Status Vocabulary.
- **Story 27.3, Goal Periods and Goals** (#213, PR #242). Goal Periods per Care Team Member, structured and narrative Goals, parent-proposed Goals, and lineage when a new period starts.
- **Story 27.4, Strategies, Restrictions and the Guardrail** (#214, PR #243). Strategies and Restrictions, the live Restriction set, and the Guardrail that drops matching curated and AI items and flags matching prescribed ones.
- **Story 27.5, Curated content in the app** (#215, PR #246). 18 starter Activities with Cues and 15 Coach Tips, read once by `ContentLibrary`, every read checked by the Guardrail.
- **Story 27.6, Demo data and the "Demo data" label** (#216, PR #247). `-demo-data` fills an in-memory store with an invented demo Family through the real Stores, with a persistent "Demo data" label on every screen. `-screen data` opens a data screen that lists the records and the Guardrail result for every curated Activity, plus one sample prescribed item. All of it is Debug only, and a script test checks that the demo code sits inside `#if DEBUG`. The README documents both arguments.

Changelogs and security reports: `docs/changelogs/story-27-N-*.md` and `docs/security-reports/story-27-N-*.md` for each story.

## Changes

Commits since tag `epic-26`: the six story commits above.

For developers:

- New code goes through the Stores, never around them; `ArchitectureTests` checks it.
- `deploy/tests/ios-project.test.sh` now applies its Debug-only folder rule to `Features/DemoData/` as well as `Features/Gallery/`.

For users: nothing visible changes in a Release build. The app still opens to five placeholder tabs.

## Integration notes

### Data model versions

`LittleStepsSchemaV1` (`ios/LittleSteps/Models/Schema.swift`) gained its models during this epic, while unreleased, so no migration stage is needed.

### Project

`ios/project.yml` did not change. Run `xcodegen generate` after pulling, because files were added.

### Breaking changes and upgrade steps

None. No version has shipped yet, so no data exists on a phone to migrate.

### Try it

1. `cd ios && xcodegen generate`.
2. Build a Debug build for a simulator and launch it with `-demo-data -screen data` (the exact commands are in `ios/README.md`, "Development aids"), or add the two arguments to the Run scheme in Xcode.
3. The data screen lists the demo Child Profile, Care Team, Goals, Strategies and Restrictions, then the Guardrail result per scope. Under the Joint attention Goal "Bubble watching" is dropped and the sample "Blow bubbles together" is kept with the flag.
4. Close returns to the tabs; the "Demo data" label stays on every screen. Nothing is kept after the run.

## Security

- Secret scan result: PASS.
- Third-party Swift packages: None.
- Demo isolation: demo mode uses an in-memory container and a throwaway `UserDefaults` suite, so the on-disk store and the real Caregiver ID are never opened. A test proves it.
- Debug only: the demo code, label, data screen and the `-demo-data` argument sit inside `#if DEBUG`, and `deploy/tests/ios-project.test.sh` checks the folder and every reference outside it. To check a Release binary, build it and run `nm <Release LittleSteps binary> | grep -c DemoData` (expected 0).

## Code quality

| Check | Result |
|---|---|
| Build warnings (xcodebuild) | 0 Swift warnings in Debug and Release. The only toolchain note is Xcode's "AppIntents metadata extraction skipped". |
| Layer rules (ArchitectureTests, AD-1) | PASS |

UI review: [ui-review-checklist.md](../ui-review-checklist.md). The data screen is a Debug aid; it uses theme tokens, catalog copy and stable accessibility identifiers, and the "Demo data" label is text, not colour alone.

## Test results

| Suite | Tests | Failed | Skipped |
|---|---|---|---|
| Unit tests (xcodebuild, iPhone 18 Pro, iOS 27.2) | 328 | 0 | 0 |
| Shell: check-actions | 17 | 0 | 0 |
| Shell: check-records | 11 | 0 | 0 |
| Shell: ci-workflow | 33 | 0 | 0 |
| Shell: ios-project | 41 | 0 | 0 |
| Shell: release-notes | 85 | 0 | 0 |
| Shell: security-scan | 23 | 0 | 0 |
| **Full suite** | **538** | **0** | **0** |

New in Story 27.6: `DemoDataTests` (content, isolation, Guardrail outcomes, launch options), the extended `CatalogTests`, the `Features/DemoData/` planted cases in `ios-project.test.sh`, and three `LittleStepsTour` tests (the demo data screen, the label on the gallery, and no label without `-demo-data`). The three demo tour tests passed locally (the tour is not in CI, #232). The Release build was checked: `nm` finds no `DemoData` symbol and `strings` finds no `-demo-data`.

## Known issues

Deferred from this epic (the GitHub issue is the live status):

- #236  2027-02-18  Recover when this phone's Caregiver ID is lost  (origin #211, Story 27.1)
- #240  2027-03-01  Insert or reorder Prompt Levels in the Family list  (origin #212, Story 27.2)
- #244  2027-04-01  Professional review of the curated starter library  (origin #215, Story 27.5)
- #245  2027-02-15  Match a Goal's free-text Domain to curated Activities and tips  (origin #215, Story 27.5)

Limitations not tracked as issues:

- There are no screens to set up or edit the data yet; the demo Family is the only way to see it.
- If loading the demo data fails partway, the in-memory store may hold part of it; the label still shows and the app does not crash.
