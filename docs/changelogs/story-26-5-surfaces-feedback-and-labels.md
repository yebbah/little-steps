# Changelog: Story 26.5, Surfaces, feedback and labels

| | |
|---|---|
| Story | 26.5, issue #207 |
| Epic | 26, iPhone foundation |
| Branch | feature/epic-26-issue-207-surfaces-feedback-labels |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-26-5-surfaces-feedback-and-labels.md](../security-reports/story-26-5-surfaces-feedback-and-labels.md) |

## Summary

The iPhone app now has its shared surfaces in `Shared/Surfaces/`:

- the Status line, which confirms an action, offers Undo, and is announced after the title;
- Banners, which stack newest first and never block the screen;
- a sheet modifier with a visible Close and focus moving in and back out;
- the Destructive confirm, in plain and typed versions;
- the Source badge and AI label, which are always text.

## Added

- **Status line:** `StatusLineState`, `StatusCenter`, `StatusLineView` and `.lsStatusLine`.
  - The message survives the navigation its own action caused, then clears on the next navigation or action. There is no timer.
  - Undo runs once.
  - The announcement is queued after other speech.
- **Banners:** `BannerView` allows at most one action and has a labelled Dismiss. `BannerStack` places banners in content, newest first, as a "Notices" group.
- **Sheet:** `.lsSheet` uses system detents and a visible Close. VoiceOver focus moves to the heading, then back to the opening control. Dark mode adds an edge.
- **Destructive confirm:** `DestructiveConfirm` and `.lsDestructiveConfirm`, plain and typed.
  - In the typed version, the Danger button looks disabled until "DELETE" is typed, but stays tappable.
  - Pressing it early moves focus to the field and shows and announces the instruction.
  - Confirm runs once. Cancel changes nothing.
- **Labels:** `SourceBadge` ("Care Team", "Proposed by you") and `AILabel` ("AI-suggested").
- **Copy:** the catalog key `confirm.cancel` "Cancel".
- **Tests:** `SurfacesTests` covers the rules and text. `SurfaceSizeTests` covers hosted sizes at the default text size and at AX5.

## Changed

- `.lsDanger` can draw the disabled look on a button that stays enabled (`looksDisabled`).
- `LabeledTextField` takes a focus trigger, a capitalisation setting and an autocorrection switch.
- `ios/LittleSteps/Shared/README.md` lists the surfaces. The root `README.md` was reviewed and needs no change.

## Fixed

- None.

## Removed or deprecated

- None.

## Security

Secret scan PASS on the staged change and the whole history. No packages, permissions or stored data. Details are in the [security report](../security-reports/story-26-5-surfaces-feedback-and-labels.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Screens use the shared surfaces | `ios/LittleSteps/Shared/README.md` (surfaces list) |
| Release | None | None |
| Deployment | None | None |
| CI | None; new tests run in the existing iOS job | None |

## After you pull

1. `cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - the Status line lifecycle (post, replace, navigation, action, Undo);
  - the queued announcement;
  - banner order and the dismiss label;
  - the typed match;
  - the confirm gate;
  - the badge text;
  - each surface grows at AX5 and stays within 390pt.
- **New negative tests:**
  - near-miss typed words ("delete", "DELET", "DELETE NOW", empty) do not match;
  - an early press never confirms;
  - a second confirm press does nothing;
  - empty banner text still gets a dismiss label.
- **Non-regression:**
  - 119 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2);
  - the tour passed;
  - `ios-project.test.sh` 19 passed;
  - shellcheck clean.

## Deferred and known issues

- #230: connect the Status line to navigation and actions, and check on a device the sheet focus, the announcement order and the typed confirm at view level, all with Story 26.6. Target 2027-01-21.
