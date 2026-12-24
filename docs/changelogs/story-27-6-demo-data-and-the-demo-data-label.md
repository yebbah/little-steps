# Changelog: Story 27.6, Demo data and the "Demo data" label

| | |
|---|---|
| Story | 27.6, issue #216 |
| Epic | 27, Domain model on the device |
| Branch | feature/epic-27-issue-216-demo-data |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-24 |
| Security report | [story-27-6-demo-data-and-the-demo-data-label.md](../security-reports/story-27-6-demo-data-and-the-demo-data-label.md) |

## Summary

A Debug build launched with `-demo-data` fills an in-memory store with an invented demo Family through the real Stores, and shows a persistent "Demo data" label on every screen. `-screen data` opens a data screen that lists the demo records and the Guardrail result for every curated Activity per scope, plus one sample prescribed item that is kept with a flag. All of it is compiled out of Release builds.

## Added

- **Features/DemoData** (all inside `#if DEBUG`):
  - `DemoData.load(...)` builds the demo Family, Child Profile, Care Team, Goals, Strategies and Restrictions through the Stores. It returns what it loaded.
  - `DemoData.environment(for:)` picks the in-memory container and a throwaway `UserDefaults` suite. `makeDefaults()` stops the app rather than fall back to the standard defaults.
  - `DemoLabel` and the `.demoLabel()` modifier.
  - `DataScreen`, which says so when the Restrictions can't be read instead of showing everything as dropped.
- `LaunchOptions.demoData` (`-demo-data`), and `-screen data`.
- Catalog keys: `demo.label`, `data.*` and `data.unavailable`.
- The Epic 27 release note draft (`docs/release-notes/epic-27-domain-model-on-device.md`).

## Changed

- `LittleStepsApp` and `RootView` wire demo mode and the label.
- `deploy/tests/ios-project.test.sh`: the Debug-only folder rule now covers `Features/DemoData/` as well as `Features/Gallery/`, and a new rule checks that every demo reference outside the folder sits inside `#if DEBUG`. Each rule has a planted failure.
- READMEs: `ios/README.md` documents `-demo-data` and `-screen data` (what they do, that they are Debug only, how to run them and how to leave demo mode). `Features/README.md` lists `DemoData/`. The root `README.md` was reviewed and needs no change.

## Fixed

None (new code). The review fixes are listed in the spec's triage log.

## Removed or deprecated

None.

## Security

The secret scan passes on the staged change and on the whole history. Demo mode never opens the on-disk store or the real Caregiver ID. Details are in the [security report](../security-reports/story-27-6-demo-data-and-the-demo-data-label.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Launch a Debug build with `-demo-data` (and `-screen data`) to see the demo Family | `ios/README.md`, "Development aids" |
| Release | None; the demo code is compiled out | None |
| Deployment | None | None |
| CI | None | None |

## After you pull

`cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - the demo content: counts and kinds of every record;
  - the Guardrail outcomes: "Bubble watching" dropped under the Joint attention Goal, the sample prescribed item kept with the flag;
  - the label only shows in demo mode, through the `LaunchOptions` parse;
  - the app's choice of container and defaults for demo mode, through `DemoData.environment(for:)`.
- **New negative tests:**
  - demo mode never touches the on-disk store or the real defaults;
  - planted failures for both script rules.
- **Non-regression:**
  - 328 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the Release build has no warnings; `nm` finds no `DemoData` symbol and `strings` finds no `-demo-data`;
  - shell suite ios-project: 41 passed;
  - the tour (local, not in CI, #232): the demo data screen, the label on the gallery, and no label without `-demo-data` all passed.

## Deferred and known issues

None new. If loading the demo data fails partway, the in-memory store may hold part of it; a fault is logged and the label still shows. This is Debug only.
