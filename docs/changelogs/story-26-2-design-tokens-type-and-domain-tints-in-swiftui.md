# Changelog: Story 26.2, Design tokens, type and Domain tints in SwiftUI

| | |
|---|---|
| Story | 26.2, issue #204 |
| Epic | 26, iPhone foundation |
| Branch | feature/epic-26-issue-204-design-tokens-type-domain-tints |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-26-2-design-tokens-type-and-domain-tints-in-swiftui.md](../security-reports/story-26-2-design-tokens-type-and-domain-tints-in-swiftui.md) |

## Summary

The iPhone app now has the Playroom design tokens from DESIGN.md in SwiftUI. That covers colours in light and dark, type that follows Dynamic Type, spacing, corner radii and tap targets. It also has the Domain → tint family rule with a line icon per family, and a System / Light / Dark appearance choice. Tests read DESIGN.md, so the code cannot drift from it, and a source scan stops hard-coded sizes, colours and shadows in feature code.

## Added

- 33 asset-catalog colours named after the DESIGN.md tokens, with the `-dark` twin as the dark appearance. `AccentColor` is `action`.
- `ios/LittleSteps/Shared/Theme/`:
  - `Theme` has colour tokens, type tokens, `spacing`, `radius`, `target`, `line` and `Appearance`.
  - `.themeFont(_:)` uses the system font at the token weight, scaled with the token's Dynamic Type text style, and never upper-cases text.
  - `Theme.domainTint(for:)` returns the family tint, the family's SF Symbol and the Domain text as the label.
- `App/Prefs.swift`: the `appearance` preference, applied at the root with `.preferredColorScheme`. The Settings screen that changes it comes in Story 26.6.
- Tests:
  - `ThemeTokenTests` checks colours, type, spacing, radius, targets and appearance against DESIGN.md.
  - `DomainTintTests` covers the keyword rule: whole words, longest wins, ties, case, hyphens and dashes, and blank text.
  - `ThemeUsageTests` is the source scan for shadows and literals, with a planted violation for each rule.

## Changed

- DESIGN.md: the typography comment that pointed at the retired web token test now says the iPhone tests read these values. No token changed.
- `ios/LittleSteps/Shared/README.md` describes Theme. `README.md`, `ios/README.md` and `docs/architecture.md` link to it.

## Fixed

- None.

## Removed or deprecated

- None.

## Security

Secret scan PASS on the staged change and the whole history. No packages, permissions or stored personal data. Details are in the [security report](../security-reports/story-26-2-design-tokens-type-and-domain-tints-in-swiftui.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | Feature code takes colours, type and sizes from `Theme`; change a token in DESIGN.md first | Development (one line pointing to `ios/LittleSteps/Shared/README.md`) |
| Release | None | None |
| Deployment | None | None |
| CI | None; the new tests run in the existing iOS job | None |

## After you pull

1. `cd ios && xcodegen generate` to pick up the new files.

## Tests

- New positive tests:
  - token equality with DESIGN.md for colours (files and runtime, light and dark), the accent colour, type, spacing, radius, targets and lines;
  - Dynamic Type growth and line spacing;
  - the appearance mapping;
  - the Domain cases;
  - the real source tree has no shadow or literal.
- New negative tests:
  - planted shadow, padding, corner-radius, spacing, frame, system-font-size and colour literals;
  - comment mentions;
  - Domain near misses ("playground", "motorbike", "socially awkward");
  - orphan `-dark` tokens and unlisted spacing keys fail;
  - a wrong colour was planted by hand in one colour set, and the test named it.
- Non-regression: 37 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2); the tour passed (1 test); `ios-project.test.sh` 15 passed; `check-records.test.sh` 11 passed; shellcheck clean.

## Deferred and known issues

- #224: check that the stored appearance is applied at the root, and that theme fonts follow Bold Text, once Story 26.6 adds Settings and the gallery. Target 2027-01-21.
