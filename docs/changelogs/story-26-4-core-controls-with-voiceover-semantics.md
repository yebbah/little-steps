# Changelog: Story 26.4, Core controls with VoiceOver semantics

| | |
|---|---|
| Story | 26.4, issue #206 |
| Epic | 26, iPhone foundation |
| Branch | feature/epic-26-issue-206-core-controls-voiceover |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-26-4-core-controls-with-voiceover-semantics.md](../security-reports/story-26-4-core-controls-with-voiceover-semantics.md) |

## Summary

The iPhone app now has its core controls, built once in `Shared/Controls/` from the theme tokens and catalog copy. They are the buttons, choice chips, the Stepper (single and paired), the Helpful, Favourite and Hide toggles, the labelled text field and the disclosure row. Each one is named, carries its trait and value for VoiceOver and Voice Control, and never shows state by colour alone. Each wraps instead of truncating at the largest text sizes, and changes state without animation under Reduce Motion.

## Added

- **Button styles:** `.lsPrimary`, `.lsSecondary`, `.lsQuiet` and `.lsDanger`.
- **`ChoiceChips`:**
  - single-select, with the button and selected traits;
  - multi-select, as system toggles;
  - a mandatory check glyph and bold label when selected;
  - wrapping through a flow layout.
- **`StepperField`:**
  - an adjustable value, with named "−" and "+" buttons ("Fewer minutes");
  - it clamps at 0 and reads "0, minimum";
  - the label stacks above the control at accessibility sizes.
- **`PairedStepper` ("Trials"):** Succeeded can never exceed Tried. A refused change shows "Can't be more than N tried", which is also announced.
- **`HelpfulToggle`, `FavouriteToggle`, `HideToggle`:** system toggle semantics, visible on-text ("Favourite ✓", "Hidden ✓"), and labels that include the subject.
- **`LabeledTextField`:**
  - a visible label above the field;
  - an error shown with a glyph and announced;
  - a tap anywhere in the box focuses the field.
- **`DisclosureRow`:** expanded or collapsed as its value.
- **Motion:** `Motion` and `.lsAnimation`, with no animation under Reduce Motion.
- **Catalog:** 16 catalog keys for the controls.
- **Tests:**
  - `ControlsTests`: the rules, the VoiceOver strings and Reduce Motion.
  - `ControlSizeTests`: hosted sizes at the default size and at AX5.

## Changed

- **`Theme`:** gains `spacing.none` and `motion.pressedOpacity` / `motion.duration`. These are documented as press and motion values; they are not DESIGN.md tokens.
- **`ThemeUsageTests`:** also fails on `.animation(` or `withAnimation` in `Shared/Controls/` outside `Motion.swift`.
- **`ios/LittleSteps/Shared/README.md`:** lists the controls. The root `README.md` was reviewed and needs no change.

## Fixed

- None.

## Removed or deprecated

- None.

## Security

Secret scan PASS on the staged change and the whole history. No packages, permissions or stored data. Details in the [security report](../security-reports/story-26-4-core-controls-with-voiceover-semantics.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Screens use the shared controls | `ios/LittleSteps/Shared/README.md` (controls list) |
| Release | None | None |
| Deployment | None | None |
| CI | None; new tests run in the existing iOS job | None |

## After you pull

1. `cd ios && xcodegen generate`.

## Tests

- New positive tests:
  - Stepper and paired rules, including the I/O matrix rows;
  - every control's VoiceOver label and value strings;
  - Reduce Motion;
  - each control meets its target height at the default size;
  - each grows taller at AX5 with a long label and stays within 390pt;
  - the Stepper stacks at AX5.
- New negative tests:
  - "−" at the minimum and "+" at the maximum do nothing;
  - a refused Tried decrease;
  - out-of-range values never step the wrong way;
  - a planted animation outside the Motion helper fails the source scan.
- Non-regression:
  - 100 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2), and the tour passed;
  - `ios-project.test.sh` 19 passed;
  - shellcheck clean.

## Deferred and known issues

- #228: the on-device pass of the controls (VoiceOver announcements, Reduce Motion wiring, AX5 shape, right-to-left), with the Story 26.6 gallery. Target 2027-01-21.
