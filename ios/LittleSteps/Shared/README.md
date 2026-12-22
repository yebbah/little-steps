# Shared

Components, theme and helpers every feature uses (Epic 26 stories 26.2 to 26.6).

- `Theme/`: the DESIGN.md tokens. `Theme.color(_:)` (colours are asset-catalog colours with light and dark values), `.themeFont(_:)` (type that scales with Dynamic Type), `Theme.spacing`, `Theme.radius`, `Theme.target`, `Theme.line`, `Theme.domainTint(for:)` (the Domain's tint, line icon and label) and `Theme.Appearance`. The tests read DESIGN.md, so change a token there first. `ThemeUsageTests` fails on a shadow, or a spacing, radius, size or colour literal in feature code. Nothing has a shadow.
- `Copy.swift`, `Tone.swift`: `Copy.string(_:_:)` reads a sentence from the String Catalog; `Tone.bannedPhrases(in:)` is the tone check the tests run over it. See [Resources/README.md](../Resources/README.md).
- `Controls/` (Story 26.4): the core controls, each with its VoiceOver label, trait and value, wrapping at accessibility text sizes and instant under Reduce Motion. `ControlText` holds the strings VoiceOver gets, `StepperRules` and `ChoiceRules` the logic.
  - `ButtonStyles.swift`: `.lsPrimary`, `.lsSecondary`, `.lsQuiet`, `.lsDanger` (each also with `fullWidth:`).
  - `ChoiceChips.swift`: `ChoiceChips` (single-select with `selection:`, multi-select with `selections:`) in a wrapping `FlowLayout`.
  - `StepperField.swift`, `PairedStepper.swift`, `StepperRules.swift`: the adjustable Stepper (clamps at 0, "0, minimum") and Succeeded/Tried with the inline "Can't be more than N tried" message.
  - `Toggles.swift`: `HelpfulToggle`, `FavouriteToggle` and `HideToggle`, each labelled with its subject.
  - `LabeledTextField.swift`: label above, optional error with a glyph, optional multi-line.
  - `DisclosureRow.swift`: dashed or solid row with a turning chevron, "Expanded"/"Collapsed".
  - `Motion.swift`: `.lsAnimation(_:value:)`, the one way a control animates (none under Reduce Motion).
- `Surfaces/` (Story 26.5): feedback, sheets and labels, with their rules in pure, tested functions.
  - `ScreenTitle.swift`: `ScreenTitle(textKey:area:)`, a screen's one heading (title type, header trait, `title.<area>`, takes VoiceOver focus when its tab is selected or the screen appears).
  - `StatusLine.swift`: `StatusLineState` (post, first navigation keeps it, then clears; a tap clears it only after `actionGrace`, 0.5s; no timer), `@Observable StatusCenter` (announces each post, queued after the title), `StatusLineView` and `.lsStatusLine(_:)` under the screen title.
  - `Banner.swift`: `BannerView` (at most one action, optional ×), `BannerStack` (newest first, in content, never an overlay) and `BannerRules`.
  - `Sheet.swift`: `.lsSheet(isPresented:headingKey:content:)` with system detents, a visible Close, heading focus in and focus back to the opener (attach it to the opening control itself, not a container).
  - `DestructiveConfirm.swift`: `.lsDestructiveConfirm(...)`, plain or typed (the Danger button stays tappable until the text matches, then moves focus to the field), and `ConfirmRules`.
  - `Badges.swift`: `SourceBadge(.careTeam / .parentProposed)` and `AILabel`, text pills that never rely on colour.
