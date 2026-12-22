---
title: 'Story 26.4: Core controls with VoiceOver semantics'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '26918fb'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md'
  - '{project-root}/ios/LittleSteps/Shared/README.md'
  - '{project-root}/ios/LittleSteps/Resources/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** No shared controls exist yet. Every screen would build its own buttons, chips and steppers, and drift from DESIGN.md › Components and the VoiceOver and Dynamic Type rules in EXPERIENCE.md › Accessibility Floor. Issue #206.

**Approach:** Build the core controls once in `ios/LittleSteps/Shared/Controls/` from the Theme tokens and catalog copy:
- four button styles;
- single- and multi-select choice chips;
- the Stepper, single and paired;
- the Helpful, Favourite and Hide toggles;
- the labelled text field;
- the disclosure row.

Each control carries its accessibility label, trait and value, reflows at accessibility text sizes, and changes state without animation under Reduce Motion. The state logic is pure and unit-tested. The rendered size and wrapping are measured in unit tests through `UIHostingController.sizeThatFits`.

## Boundaries & Constraints

**Always:**

- **Buttons.** `ButtonStyle`s `.lsPrimary`, `.lsSecondary`, `.lsQuiet` and `.lsDanger`, with colours, borders and radius exactly as in DESIGN.md `button-*`:
  - Label type is `label`, through `.themeFont(.label)`.
  - Minimum height is `Theme.target.button` (52pt); the quiet style uses `Theme.target.min` (48pt).
  - Full width is optional.
  - Labels wrap and never truncate (`lineLimit(nil)`, `fixedSize(horizontal: false, vertical: true)`).
  - The pressed state uses the `pressed` token for secondary and quiet, and opacity for the filled styles. The pressed change is instant under Reduce Motion.
- **Choice chips.** `ChoiceChips` takes a legend key, the options (id plus label key, with an optional gloss key shown under the label in `meta`), and a selection binding. Single-select uses a `Hashable?` selection; multi-select uses a `Set`.
  - Visuals follow DESIGN.md `choice-chip`: `selected` wash, a 1pt `action` border, a mandatory leading `checkmark` glyph when selected, label weight 600 at rest and 800 when selected, and a height of at least 48pt that grows with the text.
  - The chips wrap onto lines with a custom `Layout` (flow), so nothing truncates.
  - VoiceOver: the group is `accessibilityElement(children: .contain)`, labelled by the legend.
  - Single-select: each chip has the button trait, and the selected chip adds `.isSelected`. Tapping the selected chip keeps it selected.
  - Multi-select: each chip has the `.isToggle` trait, with "On"/"Off" state through the toggle trait.
- **Stepper.**
  - **Pure model** `StepperRules` (Foundation only, in `Shared/Controls/`):
    - `decrement(_:min:)` and `increment(_:max:)` clamp at `min` (default 0) and an optional `max`.
    - `pairedViolation(succeeded:tried:)` returns `true` when Succeeded > Tried.
  - **`StepperField`** (single) has a visible label and a value, plus "−" and "+" buttons. The buttons are named by the field through catalog keys `stepper.fewer` "Fewer %@" and `stepper.more` "More %@", where the argument is the unit's plural noun key, e.g. "minutes".
    - At the minimum, "−" does nothing and its accessibility label reads `stepper.minimum` ("%lld, minimum"), e.g. "0, minimum". At the maximum, "+" reads `stepper.maximum`.
    - The whole control is one adjustable element (`accessibilityAdjustableAction`) whose label is the field label and whose value is the number.
    - Visuals follow DESIGN.md `stepper`: card fill, 1pt `outline-strong` border and dividers, `md` radius, at least 48pt high, with the value growing with its text.
  - **`PairedStepper`** is a group labelled `stepper.trials` ("Trials") with two `StepperField`s, `stepper.succeeded` ("Succeeded") and `stepper.tried` ("Tried").
    - Succeeded cannot pass Tried: "+" on Succeeded at Tried does nothing.
    - Lowering Tried below Succeeded is refused, and the inline message `stepper.exceedsTried` ("Can't be more than %lld tried") shows under the pair in ink with a leading glyph, never colour alone. The message is announced.
  - **Reflow:** at accessibility sizes (`dynamicTypeSize.isAccessibilitySize`) the label stacks above the control. At standard sizes they share one row.
- **Toggles.**
  - **`HelpfulToggle`** is a choice chip labelled `toggle.helpful` "Helpful", with the check glyph when on.
  - **`FavouriteToggle`** follows DESIGN.md `favourite-toggle`. Off shows the `heart` symbol and `toggle.favourite` "Favourite". On shows `heart.fill` and `toggle.favouriteOn` "Favourite ✓" in bold. The foreground is `action`.
  - **`HideToggle`** is quiet text. Off shows `toggle.hide` "Hide"; on shows `toggle.hidden` "Hidden ✓".
  - Each has the `.isToggle` trait, at least 48pt of height, and an accessibility label that includes its subject: `toggle.helpfulLabel` "Helpful: %@", `toggle.favouriteLabel` "Favourite %@", `toggle.hideLabel` "Hide %@".
- **`LabeledTextField`** follows DESIGN.md `text-field`.
  - The label key shows above the field in `label` type, and the placeholder is never the label.
  - It has a card fill, a 1pt `outline-strong` border, `md` radius, at least 48pt of height, and `body` type.
  - The optional error key shows below the field in ink with a leading `exclamationmark.circle` glyph. The error is part of the field's accessibility hint.
  - Multi-line is optional (`axis: .vertical`). Dictation is the system default.
- **`DisclosureRow`** follows DESIGN.md `disclosure-row`: card fill, 1pt `outline-strong` border, dashed by default and solid optional, `lg` radius, and a trailing chevron that turns.
  - It is a button whose value is `control.expanded` "Expanded" or `control.collapsed` "Collapsed".
  - Its content shows below when expanded.
- **Reduce Motion.** Every control's state change (selection, toggle, expand, stepper value, pressed) goes through one helper, `.lsAnimation(_:value:)` in `Shared/Controls/Motion.swift`. It applies the animation only when `accessibilityReduceMotion` is false, and none otherwise.
- **Copy.** All visible and accessibility text comes from catalog keys. The new keys are added to `Localizable.xcstrings` with exactly the text above. `toggle.favouriteOn` and `toggle.hidden` keep "✓". The `CatalogTests` added-key table, the exact key-set check and the tone check are extended to them. No `!`.
- **Theme.** Controls use `Theme` tokens only (`ThemeUsageTests` must pass, with no literals in `Shared/`) and no shadow. Any extra size a control needs, such as the checkmark size or chip padding, is added to `Theme` from an existing DESIGN.md value, never as a literal.
- **Tests (Swift Testing):**
  - `StepperRules`: clamping at 0 and at max, the paired violation, and the minimum and maximum labels.
  - Choice selection: single-select keeps a selection on re-tap; multi-select toggles.
  - The accessibility label and value strings each control produces, through small pure functions the views use, so the tests check exactly what VoiceOver gets.
  - Size tests hosting each control in a `UIHostingController` at width 390:
    - its fitted height is at least its target (48pt, buttons 52pt) at `.large`;
    - with a long label, the height at `.accessibility5` is greater than at `.large`, so it wraps and does not truncate;
    - `StepperField` at `.accessibility5` is taller than the sum of its row height at `.large` plus the label, so it stacks.
  - Reduce Motion: `Motion.animation(_:reduceMotion:)` returns nil when Reduce Motion is true.
- **README.** `ios/LittleSteps/Shared/README.md` lists the controls in one line each.

**Never:**
- No Status line, Banner, sheet, Destructive confirm, badges or labels (Story 26.5). No gallery or tab shell (Story 26.6). No third-party package. No colour-only state. No custom font.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Stepper at 0 | value 0, tap "−" | stays 0; "−" label "0, minimum" | no-op |
| Stepper max | value = max, tap "+" | stays at max; "+" label "%lld, maximum" | no-op |
| Paired | Succeeded 3, Tried 3, "+" on Succeeded | stays 3 | no-op |
| Paired lower Tried | Succeeded 3, Tried 3, "−" on Tried | refused; message "Can't be more than 3 tried" | announced |
| Single chip re-tap | selected chip tapped | stays selected | N/A |
| Multi chip | tap a selected chip | deselected | N/A |
| Favourite label | subject "Storybook together", off then on | label "Favourite Storybook together"; visible "Favourite", then "Favourite ✓" | N/A |
| AX5 | long label in any control | taller than at `.large`; no truncation | N/A |
| Reduce Motion | on | no animation on any state change | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Shared/Theme/` (`Theme.swift`, `ThemeFont.swift`): tokens and `.themeFont`. Add any missing size here from DESIGN.md.
- `ios/LittleSteps/Shared/Copy.swift` and `ios/LittleSteps/Resources/Localizable.xcstrings`: keys go here. The carried `stepper.minimum`, `stepper.maximum` and `stepper.exceedsTried` exist already.
- `ios/LittleStepsTests/CatalogTests.swift`: the exact key-set and added-key tables must include the new keys.
- `ios/LittleStepsTests/ThemeUsageTests.swift` and `CopyUsageTests.swift`: source scans that the new code must pass. `Text("key")` literals must be catalog keys.
- `ios/LittleStepsTests/ArchitectureTests.swift`: `Shared` may import SwiftUI; `StepperRules` uses Foundation only.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Shared/Controls/`: `ButtonStyles.swift`, `ChoiceChips.swift` (with `FlowLayout`), `StepperRules.swift`, `StepperField.swift`, `PairedStepper.swift`, `Toggles.swift`, `LabeledTextField.swift`, `DisclosureRow.swift`, `Motion.swift`.
- [x] `Localizable.xcstrings` and `CatalogTests.swift`: the new keys.
- [x] `ios/LittleStepsTests/ControlsTests.swift` (logic and labels) and `ControlSizeTests.swift` (hosted sizes).
- [x] `ios/LittleSteps/Shared/README.md`: the controls list.

**Acceptance Criteria:**
- Given `xcodebuild test`, when it runs, then all tests pass with no Swift warnings, the tour still passes, and the source scans pass over the new controls.
- Given the size tests at AX5, when a control has a long label, then it grows taller and its fitted width stays within 390pt.

## Implementation Notes

- **Stepper unit:** added catalog key `unit.minutes` "minutes" (the "Fewer minutes" example). `StepperField` takes `unitKey` (a catalog key) for the "Fewer %@"/"More %@" argument. The paired fields pass no unit, so they use the field label in lower case ("Fewer tried", "More succeeded").
- **Added keys (16):** `stepper.fewer/more/trials/succeeded/tried`, `toggle.helpful/favourite/favouriteOn/hide/hidden/helpfulLabel/favouriteLabel/hideLabel`, `control.expanded/collapsed`, `unit.minutes`. `CatalogTests` key-set count is now 110.
- **Toggles and multi-select chips** use `Toggle` with a custom `ToggleStyle`, so the system keeps the On/Off state; `.isToggle` is also added explicitly.
- **Adjustable Stepper:** the number is the adjustable element (label, value, "0, minimum"/"N, maximum" at a limit); "−" and "+" stay separate labelled buttons in a `.contain` group. Toggles and multi-select chips use `.accessibilityRepresentation` with a system `Toggle` and `.accessibilityInputLabels`. `PairedStepperRules` holds the paired rules; `Theme.motion` holds the press opacity and duration.
- Extra file `Shared/Controls/ControlText.swift` holds the pure label and value functions the tests check. One `Theme` token added: `Theme.spacing.none` (0) for touching items (Stepper buttons and dividers), because `ThemeUsageTests` rejects a literal `spacing: 0`.

## Spec Change Log

- Review row 1. The frozen Stepper bullet says both "the whole control is one adjustable element" and that "−"/"+" are named buttons whose minimum label reads "0, minimum". Read together with EXPERIENCE.md › Accessibility Floor ("a labelled adjustable element, plus −/+ buttons named by the field"), the intent is that the **value** is the adjustable element and the buttons stay reachable. The code follows that reading. The known-bad state avoided is buttons hidden from Voice Control and Switch Control. Nothing else changed. KEEP: the clamping rules, the paired message, and the reflow.

## Review Triage Log

Three independent reviewer subagents ran in parallel: Blind Hunter [BH], Edge Case Hunter [EC] and Verification Gap [VG]. Patches went back to the implementation subagent.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | `children: .ignore` hides the Stepper's "−"/"+" from Voice Control, Switch Control and VoiceOver, so "0, minimum" is never read [BH, EC] | high | patch, fixed | the value is the adjustable element, the buttons are separate labelled buttons in a `.contain` group (Spec Change Log) |
| 2 | With an out-of-range value, "+" can lower it and "−" raise it [EC] | medium | patch, fixed | a step applies only in its own direction |
| 3 | The paired rule is re-implemented in the view; `decrementTried` is dead code; a caller-set invalid pair is never corrected; the wiring is untested [VG, BH, EC] | medium | patch, fixed | pure `PairedStepperRules` used by the view, normalised on appear and on a Tried change, tested with the I/O rows |
| 4 | Custom ToggleStyles return a `Button`, so the On/Off state may not be spoken [BH, EC] | medium | patch, fixed | `.accessibilityRepresentation` with a system `Toggle` |
| 5 | The Hide toggle's spoken name does not contain its visible "Hidden ✓" (Voice Control) [BH] | low | patch, fixed | `.accessibilityInputLabels` with the visible text on all three toggles |
| 6 | A text-field error appears only in the hint and is not announced; the box padding does not focus the field [BH, EC] | medium | patch, fixed | announcement on a new error; tap anywhere focuses the field |
| 7 | `ChoiceRules.select` ignores `current`, so its test is a tautology [BH] | low | patch, fixed | removed with its test |
| 8 | The size tests' long label for buttons and the disclosure row is the raw key [BH] | low | patch, fixed | every long label resolved through `Copy.string` |
| 9 | Literals `0.8` and `0.15` in `Shared/` [BH, EC] | low | patch, fixed | named `Theme` constants |
| 10 | Nothing stops a control animating outside the Reduce Motion helper [VG] | medium | patch, fixed | source scan for `.animation(` and `withAnimation` in `Shared/Controls/` except `Motion.swift`, with a planted negative |
| 11 | Traits, toggle state and the adjustable Stepper are untested in a rendered tree; Reduce Motion reaching the controls; capsule shape with wrapped text at AX5; RTL mirroring [VG, BH, EC] | medium | defer #228 | needs the running app; the gallery and tour arrive in Story 26.6 |
| 12 | Overflow at `Int.max`, or an inverted min/max [EC] | low | reject | counts are small and caller-set; a trap would be loud |
| 13 | A many-digit value with `.fixedSize()` can overflow at AX5 [EC] | low | reject | counts are small numbers; revisited in the #228 pass |
| 14 | Duplicate or empty chip options [EC] | low | reject | a caller bug; the options are static per screen |
| 15 | An empty subject reads "Hide " [EC] | low | reject | subjects are Activity or tip names, never empty |
| 16 | The disclosure dash pattern reuses a spacing token [BH] | low | reject | cosmetic; the value equals the intended 4pt dash |
| 17 | `.lowercased()` in "Fewer tried" assumes English [BH] | low | reject | the app is English-only now; a translation story will replace it with keys |
| 18 | Spec tasks unchecked, records missing [BH] | false | reject | completed at story finish |

## Design Notes

- **Rendering checks:** without third-party packages, the rendering checks use `UIHostingController(rootView:).sizeThatFits(in:)` with `.environment(\.dynamicTypeSize, …)`. On-device VoiceOver and the visual pass come with the Story 26.6 gallery, where the tour walks every control at the default size and at AX5.
- **`.isToggle` trait:** `AccessibilityTraits.isToggle` exists on iOS 17 and later, so the toggles keep the system "On"/"Off" announcement while showing their own visible text.

## Verification

**Commands:**
- From `ios/`: `rm -rf ../build/test-reports/LittleSteps.xcresult && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO`. Expected: TEST SUCCEEDED, with no Swift warnings.
- The same command with `-scheme LittleStepsTour`. Expected: TEST SUCCEEDED.
- `deploy/tests/ios-project.test.sh`. Expected: it passes.
