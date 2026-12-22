# Shared

Components, theme and helpers every feature uses (Epic 26 stories 26.2 to 26.6).

- `Theme/`: the DESIGN.md tokens. `Theme.color(_:)` (colours are asset-catalog colours with light and dark values), `.themeFont(_:)` (type that scales with Dynamic Type), `Theme.spacing`, `Theme.radius`, `Theme.target`, `Theme.line`, `Theme.domainTint(for:)` (the Domain's tint, line icon and label) and `Theme.Appearance`. The tests read DESIGN.md, so change a token there first. `ThemeUsageTests` fails on a shadow, or a spacing, radius, size or colour literal in feature code. Nothing has a shadow.
- `Copy.swift`, `Tone.swift`: `Copy.string(_:_:)` reads a sentence from the String Catalog; `Tone.bannedPhrases(in:)` is the tone check the tests run over it. See [Resources/README.md](../Resources/README.md).
