---
title: 'Story 26.2: Design tokens, type and Domain tints in SwiftUI'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '4b1eb4b'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The iPhone app has no design tokens, so every screen would hard-code colours, type, spacing and shapes and drift from the Playroom look in DESIGN.md. Issue #204.

**Approach:** Add `Shared/Theme`: every DESIGN.md colour as an asset-catalog colour with light and dark values, type tokens that use the system font at DESIGN.md's point sizes and weights and scale with each token's Dynamic Type text style, spacing, radius and target values in points, the Domain → tint family rule with one line icon per family, and the System / Light / Dark appearance choice stored in `Prefs` and applied at the root. Tests read DESIGN.md so the code cannot drift from it, and a source scan stops literals and shadows in feature code.

## Boundaries & Constraints

**Always:**
- Colours: one colour set per DESIGN.md light token, in `Resources/Assets.xcassets/Colors/`, named exactly after the token (`ink-soft`, `domain-joint-attention`), with the light value as the universal appearance and the `-dark` twin as the dark appearance. 8-digit hex (`#17191F80`) carries alpha. `AccentColor` takes `action` / `action-dark`. `Theme.ColorToken` is a `String`, `CaseIterable` enum whose raw values are the token names; `Theme.color(_:)` returns `Color(token.rawValue)`.
- Type: `Theme.TypeToken` cases `display`, `title`, `heading`, `sectionLabel`, `body`, `bodySm`, `cue`, `label`, `meta`, each with DESIGN.md's default size in points (rem × 16), weight, line height, letter spacing and text style: `display` → `.largeTitle`, `title` → `.title`, `heading` → `.title3`, `cue` → `.title3`, `body` → `.body`, `label` → `.callout`, `bodySm` → `.subheadline`, `sectionLabel` and `meta` → `.footnote`. A view modifier `.themeFont(_:)` applies the system font (SF Pro) at the token's weight, sized by scaling the default size with the text style's metrics for the current `dynamicTypeSize` (so it follows Dynamic Type, including accessibility sizes), with line spacing and tracking from the token. `sectionLabel` is never upper-cased.
- `Theme.spacing` (s1…s7, gutter, marginMobile, contentMax), `Theme.radius` (sm, md, lg, xl, full), `Theme.target` (min 48, button 52, mark 72), `Theme.line` (outline 1, focus 2, focusOffset 2) as `CGFloat` points equal to DESIGN.md.
- Domain: `Theme.DomainFamily` (jointAttention, communication, motorImitation, play, regulation, sensory, other) and `Theme.domainFamily(for: String)`: keywords per DESIGN.md › Colors table, whole words, case-insensitive, runs of spaces or hyphens inside a keyword match each other, longest keyword wins, ties go to the family higher in the table, no match or blank text → `other`. `Theme.domainTint(for:)` returns the family's tint `ColorToken`, its SF Symbol line icon, and the Domain text unchanged as the label. Icons (objects, never people, outline style): jointAttention `binoculars`, communication `bubble.left.and.bubble.right`, motorImitation `square.stack.3d.up`, play `soccerball`, regulation `leaf`, sensory `water.waves`, other `book`.
- Appearance: `Theme.Appearance` (`system`, `light`, `dark`, raw strings) stored under `Prefs.appearance` (`@AppStorage`, default `system`), applied once at the root with `.preferredColorScheme` (`nil` for system). `Prefs` lives in `App/`.
- Tests (Swift Testing, reading DESIGN.md from the repo through `#filePath` like `ArchitectureTests`, with a guard test that the file was found): every DESIGN.md colour token has a colour set and its light and dark hex equal DESIGN.md (and no extra colour sets); `ColorToken.allCases` equals the DESIGN.md token set; every type token's size, weight, line height, letter spacing and text style equal DESIGN.md (the text-style mapping parsed from the Typography section); spacing, radius and target values equal DESIGN.md; the Domain cases below; the appearance mapping. A source-scan test fails on `.shadow(` anywhere in `ios/LittleSteps`, and in `Features/` and `Shared/` (except `Shared/Theme/`) on a numeric literal in `.padding(`, `.cornerRadius(`, `cornerRadius:`, `spacing:`, `.frame(` sizes, or a colour literal (`Color(red:`, `Color(hue:`, `UIColor(red:`, `Color(#colorLiteral`); each rule has a planted-violation negative test.
- DESIGN.md: only the stale typography comment is updated (the web token test it mentions is gone; rem values read as 1rem = 16pt). No token value changes.

**Never:**
- No screen, component, Settings UI or gallery (26.4 to 26.6). No String Catalog (26.3). No custom or bundled font. No shadow, gradient or colour not in DESIGN.md. No third-party package.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Named cases | "social interaction and play"; "early motor and sensory skills"; "oral-motor"; "Cooking skills" | jointAttention; motorImitation; sensory; other | N/A |
| Longest wins | "play and language"; "gross motor play" | communication; motorImitation | N/A |
| Tie | "fine motor and oral-motor"; "speech and social" | motorImitation; jointAttention | N/A |
| Whole words | "playground", "socially awkward", "motorbike" | other | N/A |
| Case, punctuation, spacing | "SPEECH", "Emotional Regulation!", "Joint   attention", "(play)", "oral motor" | communication, regulation, jointAttention, play, sensory | N/A |
| Blank | "", "   \n\t" | other | N/A |
| Token drift | a colour set hex differs from DESIGN.md, or a token is missing | test names the token and both values | N/A |
| Literal in a feature | planted `.padding(12)` or `.shadow(radius: 2)` | source-scan rule reports file and line | negative tests |
| Appearance | stored `dark` / `light` / `system` / unknown string | `.dark` / `.light` / `nil` / `nil` (system) | unknown falls back to system |

</frozen-after-approval>

## Code Map

- `ios/project.yml` -- sources are folders (`LittleSteps`, `LittleStepsTests`); new files need only `xcodegen generate`. No change expected.
- `ios/LittleSteps/App/LittleStepsApp.swift`, `RootView.swift` -- apply the appearance at the root (on `RootView()` in the `WindowGroup`); keep `RootView`'s `accessibilityIdentifier("root")` (the tour finds it).
- `ios/LittleSteps/Resources/Assets.xcassets/` -- `AccentColor.colorset` exists (no value yet); add `Colors/` with a folder `Contents.json` (`"properties": {"provides-namespace": false}`) so asset names stay bare token names.
- `ios/LittleSteps/Shared/README.md` -- folder note; `Shared/Theme/` is new.
- `ios/LittleStepsTests/ArchitectureTests.swift` -- reuse its pattern for locating the repo from `#filePath` (`ArchitectureRules.appSourceRoot`); DESIGN.md is at `<repo>/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md`. Its rules must keep passing (`Shared` may import SwiftUI; `Domain` stays Foundation-only, so Theme lives in `Shared`, not `Domain`).
- Web reference (tag `archive/web-stack`, read with `git show archive/web-stack:<path>`): `frontend/src/domain/domainTint.ts` and `domainTint.test.ts` (the same rule and cases), `frontend/src/styles/tokens.test.ts` (how DESIGN.md front matter was parsed). Do not restore any web file.
- `deploy/tests/ios-project.test.sh` -- must keep passing (no packages; launch arguments only under `#if DEBUG`).

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Resources/Assets.xcassets/Colors/*.colorset`, `AccentColor.colorset` -- colour sets from DESIGN.md.
- [x] `ios/LittleSteps/Shared/Theme/Theme.swift`, `ThemeFont.swift`, `DomainTint.swift` -- tokens, type modifier, Domain rule.
- [x] `ios/LittleSteps/App/Prefs.swift`, `LittleStepsApp.swift` -- appearance preference applied at the root.
- [x] `ios/LittleStepsTests/ThemeTokenTests.swift`, `DomainTintTests.swift`, `ThemeUsageTests.swift` -- the tests listed under Always, with negative cases.
- [x] `.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md` -- stale typography comment only.
- [x] `ios/README.md` (Layout row for `Shared`), root `README.md` Development (one paragraph on Theme), `docs/architecture.md` Layers table (`Shared` today).

**Acceptance Criteria:**
- Given the app in light and dark appearance, when a view uses `Theme.color(.ink)`, then it shows DESIGN.md's light or dark value, and the stored appearance choice overrides the system setting.
- Given the largest accessibility text size, when a view uses `.themeFont(.body)`, then the text is larger than at the default size (a unit test compares the computed point sizes).
- Given `xcodebuild test`, when it runs, then all new and existing tests pass and the tour still finds the root view.

## Implementation Notes

- Colour sets were generated once from DESIGN.md with a throwaway script (not committed); `ThemeTokenTests` is what keeps them in step. It also resolves every token from the app bundle in light and dark.
- Extra tests beyond the list: the accent colour equals `action` / `action-dark`; `Prefs.appearance` key; line spacing and tracking follow the token.
- Domain keyword matching mirrors the archived web rule (regex lookarounds, keyword length in characters as "longest"). `DesignDoc.swift` (test helper) parses DESIGN.md front matter and the Typography text-style bullet.
- `nav-indicator-*` spacing tokens are not in `Theme` (the spec lists none); the tab bar story (26.6) can add them.
- DESIGN.md typography comment now says the iPhone token tests read the values; the unused font stack stays.

## Spec Change Log

## Review Triage Log

Three independent reviewer subagents ran in parallel over the diff (colour-set JSON left out; it is checked by `ThemeTokenTests`): Blind Hunter [BH], Edge Case Hunter [EC], Verification Gap [VG]. Patches went back to the implementation subagent.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | `sectionLabel` "never upper-cased" is only a comment; a List section header upper-cases it [BH, EC] | medium | patch, fixed | `ThemeFontModifier` applies `.textCase(nil)` |
| 2 | Domain keyword regexes recompiled on every call, which runs per list row [BH, EC] | low | patch, fixed | compiled once in a static table; same order and tie rule |
| 3 | A Unicode hyphen or dash ("oral‑motor", U+2011) falls through to "motor" [EC] | low | patch, fixed | U+2010…U+2015 count as hyphens; test case added |
| 4 | Keywords "imitation", "communication", "regulation", "emotional" could be removed with every test passing; hyphenated forms of spaced keywords untested [VG, BH] | medium | patch, fixed | single-keyword and hyphenated cases added to `DomainTintTests` |
| 5 | Weight encoded in three parallel switches; a weight other than 400/600/700/800 silently renders regular [BH, EC] | low | patch, fixed | full CSS 100…900 scale mapped in one place |
| 6 | Hand-rolled `DynamicTypeSize` → `UIContentSizeCategory` mapping duplicates UIKit [BH] | low | patch, fixed | `UIContentSizeCategory(_:)` used, extension deleted |
| 7 | Line spacing and tracking tests only check signs [VG] | medium | patch, fixed | relationship for `body`, exact `display` tracking, non-negative at every size |
| 8 | Test named for `body` loops over every token [BH] | low | patch, fixed | renamed |
| 9 | Accent-colour test picks any entry with `appearances`, not the dark one [BH] | low | patch, fixed | selects `luminosity`/`dark` like `setHexes` |
| 10 | An orphan `-dark` colour token, or a spacing/rounded key added only to DESIGN.md, passes [EC] | medium | patch, fixed | orphan check; DESIGN.md spacing and rounded keys checked or listed as excluded (`nav-indicator-*`, Story 26.6) |
| 11 | `.font(.system(size: 17))`, `Color(white:`, `UIColor(white:` bypass the source scan [BH, EC] | medium | patch, fixed | three rules with planted cases |
| 12 | Theme description repeated in four docs, against the one-source rule [BH] | medium | patch, fixed | full text in `ios/LittleSteps/Shared/README.md`; the others point to it |
| 13 | Root appearance wiring (`@AppStorage` + `.preferredColorScheme`) has no test [VG, BH] | medium | defer #224 | needs a rendered screen; Story 26.6 adds Settings and the tour |
| 14 | Fixed-size `.system(size:weight:)` may not follow Bold Text [EC] | maybe-false (medium if true) | defer #224 | settled by rendering with Bold Text on in the Story 26.6 gallery |
| 15 | `lineSpacing` clamped at 0, so display (1.08) and title (1.15) render at the font's natural line height [EC] | low | reject | SwiftUI `lineSpacing` cannot tighten lines (negative values are ignored); a tighter leading needs custom layout, not a direct fix |
| 16 | No maximum point size at accessibility sizes [EC] | false | reject | the intent is to follow Dynamic Type including accessibility sizes; caps are a per-component layout choice (Stories 26.4/26.5) |
| 17 | `//` inside a string literal, or `/*` inside a line comment, hides code from the scan [BH, EC] | low | reject | a missed violation only, unlikely in feature code; fix needs a string-aware scanner |
| 18 | Nested parentheses before a literal escape `[^)]*` [BH, EC] | low | reject | rare form; fix needs balanced-paren matching |
| 19 | CRLF sources give wrong line numbers; DESIGN.md with CRLF or no closing `---` misparses [EC] | low | reject | repo files are LF; failures would be loud, not silent passes |
| 20 | Colour sets missing from the diff [BH, EC] | false | reject | left out of the review diff on purpose; 33 sets exist and `everyDesignColourHasAColourSetWithTheSameValues` passes |
| 21 | No contrast checks on token pairs [BH] | false | reject | the values equal DESIGN.md, which owns contrast; this story copies tokens |
| 22 | Lowercase `Theme.spacing`/`radius`/`target`/`line` types; `target.min` shadows `min` [BH] | false | reject | spelling set by the spec; shadowing applies only inside that enum, which has no code |
| 23 | `Theme.color(_:)` has no bundle parameter [BH] | false | reject | the app bundle is the only bundle with colours; tests are hosted in the app |
| 24 | Spec tasks unchecked, logs empty, `nav-indicator-*` deferred in prose [BH] | false | reject | the records are completed at story finish; `nav-indicator-*` belong to Story 26.6 (tab shell), not deferred work |
| 25 | Domain icon VoiceOver treatment not recorded [BH] | low | patch, fixed | `icon` doc comment: decorative, hidden from VoiceOver, the label carries meaning |

## Design Notes

- Sizes: SwiftUI's built-in text styles have their own default sizes (Title 1 is 28pt, DESIGN.md's `title` is 24pt). Scaling DESIGN.md's size with `UIFontMetrics(forTextStyle:).scaledValue(for:compatibleWith:)` for the environment's `dynamicTypeSize` keeps both the designed size and Dynamic Type. Map `DynamicTypeSize` to `UIContentSizeCategory` for the trait collection.
- Icons: SF Symbols are line drawings that scale with Dynamic Type and need no bundled art; the names above are objects only (DESIGN.md › Shapes).
- Colour sets are generated once from DESIGN.md by whatever means is simplest; the test, not a generator, is what keeps them in step.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO` (delete the old result bundle first) -- expected: TEST SUCCEEDED, no Swift warnings
- `xcodebuild test ... -scheme LittleStepsTour ...` -- expected: TEST SUCCEEDED
- `deploy/tests/ios-project.test.sh` and `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*` -- expected: pass, clean
