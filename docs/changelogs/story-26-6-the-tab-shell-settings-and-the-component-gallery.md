# Changelog: Story 26.6, The tab shell, Settings and the component gallery

| | |
|---|---|
| Story | 26.6, issue #208 |
| Epic | 26, iPhone foundation |
| Branch | feature/epic-26-issue-208-tab-shell-settings-gallery |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-26-6-the-tab-shell-settings-and-the-component-gallery.md](../security-reports/story-26-6-the-tab-shell-settings-and-the-component-gallery.md) |

## Summary

The app now opens to the system tab bar: Today, Goals, Activities, Share and Family. Each tab is a placeholder screen with its own focused title, and Family opens Settings with the System, Light or Dark theme choice. Moving between screens or tapping something now clears the Status line.

Debug builds also have a component gallery, opened with `-screen gallery`, that shows every Epic 26 component in every state. `LittleStepsTour` walks the tabs, Settings and the gallery at the default text size and at AX5. That covers the checks deferred by Stories 26.2 to 26.5 that can be automated.

## Added

- **Tab shell:** `AppShell` with five tabs (line icons, styled per DESIGN.md `tab-bar`) and one root `StatusCenter`.
- **Screens:** `ScreenTitle` takes focus when its tab is selected. There are five placeholder screens and `SettingsScreen`, which has the theme chips and posts "Theme set to …".
- **Status line rules:**
  - A tab change clears the message.
  - Back, or a content tap after a 0.5s grace, clears it.
  - The tap that posted a message never clears it.
- **Debug only:**
  - `-screen gallery`;
  - the gallery in `Features/Gallery/`, with appearance and text-size pickers and a confirm counter;
  - the `appearance-probe` element the tour reads.
- **Tests:**
  - `ShellTests`: launch options, the grace, tab order, Bold Text.
  - The tour, rewritten: tabs, Settings and theme, the gallery at the default size, the gallery and Settings at AX5.
  - `rule_gallery` in `ios-project.test.sh`: every gallery file must be wholly inside `#if DEBUG`.

## Changed

- `RootView` shows the shell, or the gallery in a Debug build.
- `LaunchOptions` gains `screen`.
- `CopyUsageTests` also scans `App/`.
- `docs/a11y-passes.md` has an iPhone (Epic 26) table.
- `ios/README.md` documents `-screen gallery`.
- `ios/LittleSteps/Features/README.md` lists the areas.
- The root `README.md` was reviewed and needs no change.

## Fixed

- The Back button did not clear the Status line, because it is a UIKit tap the root gesture never sees. It was found by the review, and Family now clears the line on a pop.

## Removed or deprecated

- The placeholder `RootView` text and its `root` identifier.

## Security

The secret scan passes on the staged change and on the whole history. The Release build contains no gallery identifier, `-screen`, `-inMemoryStore` or `appearance-probe`. Details are in the [security report](../security-reports/story-26-6-the-tab-shell-settings-and-the-component-gallery.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | `-screen gallery` opens the component gallery (Debug) | `ios/README.md` › Launch arguments |
| Release | None | None |
| Deployment | The installed app opens to the tab bar | None |
| CI | None; the tour stays a separate scheme (#232) | None |

## After you pull

1. `cd ios && xcodegen generate`.
2. To see the components, run the app with `-screen gallery` (Xcode › Scheme › Arguments).

## Tests

- **New positive tests:**
  - tab order and symbols;
  - launch options;
  - the grace on both sides;
  - Bold Text widens `body`, `body-sm`, `meta` and `cue`;
  - the tour walks the five tabs, Settings and theme, and each gallery control and surface at the default size and at AX5.
- **New negative tests:**
  - in the tour:
    - an early typed-confirm press and Cancel leave the count unchanged;
    - "−" at 0 stays at 0;
  - in the unit tests:
    - a `-screen` value that is a flag is ignored;
    - a backwards clock still clears;
    - a planted `App/` literal fails the copy scan;
  - five planted gallery-guard cases.
- **Non-regression:**
  - 130 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the tour's 4 tests passed;
  - the Release build has no Swift warnings;
  - shell suites: ios-project 29, release-notes 85, security-scan 23;
  - shellcheck is clean.

## Deferred and known issues

- #232: decide how `LittleStepsTour` runs before a merge (CI, nightly, or a required local step). Target 2027-02-04.
- #233: in the Epic 24 VoiceOver pass, check that VoiceOver activation clears the Status line, and check the Stepper's adjustable action. Target 2027-03-01.
- The automated parts of #224, #228 and #230 and the `App/` part of #226 are done here. The issues are updated when this merges.
