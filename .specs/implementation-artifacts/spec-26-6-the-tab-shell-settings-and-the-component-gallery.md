---
title: 'Story 26.6: The tab shell, Settings and the component gallery'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '856a3a2'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md'
  - '{project-root}/ios/LittleSteps/Shared/README.md'
  - '{project-root}/ios/LittleSteps/Resources/README.md'
  - '{project-root}/ios/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The app opens to a placeholder word. There is no structure to reach Today, Goals, Activities, Share and Family. There is no Settings screen for the theme choice. There is no place where every Epic 26 component can be seen and walked in every state. The on-device checks deferred by Stories 26.2 to 26.5 (#224, #228, #230, and the `App/` part of #226) have nothing to drive them. Issue #208.

**Approach:**
- Replace `RootView` with the system tab bar and five placeholder screens, each opening on a focused title. Family opens Settings with the theme choice.
- Add a Debug-only component gallery, opened with `-screen gallery`, that shows every component in every state and can switch appearance and text size.
- Wire the Status line to navigation and actions.
- Grow `LittleStepsTour` to walk the tabs, Settings and the gallery at the default size and at AX5, asserting the VoiceOver traits, values and focus that the earlier stories deferred.
- Check with a shell rule that the gallery and the launch arguments are compiled only into Debug builds.

## Boundaries & Constraints

**Always:**

- **Tab shell.** `AppShell` in `App/` is a `TabView` with five tabs, in this order:

  | Tab | Label key | SF Symbol |
  |---|---|---|
  | Today | `nav.today` | `sun.max` |
  | Goals | `nav.goals` | `flag` |
  | Activities | `nav.activities` | `puzzlepiece` |
  | Share | `nav.share` | `square.and.arrow.up` |
  | Family | `nav.family` | `house` |

  - The icons are line drawings. The system's filled variant marks the selected tab.
  - Style follows DESIGN.md `tab-bar`, through `UITabBarAppearance`: `card` background, a 1pt `outline` top edge, selected `action` at weight 800, unselected `ink-soft` at 600. The indicator bar is drawn only where the system allows it; otherwise it is left out, as DESIGN.md says.
  - The selected tab has the selected trait. That is the system default, and the tour checks it.
  - `RootView` becomes the shell.
  - The launch argument `-inMemoryStore` keeps working.
- **Placeholder screens.** One per area: `Features/Today/TodayScreen.swift`, `Features/Goals/GoalsScreen.swift`, `Features/Activities/ActivitiesScreen.swift`, `Features/Share/ShareScreen.swift` and `Features/Family/FamilyScreen.swift`.
  - Each is a `NavigationStack` whose content starts with a `ScreenTitle` (new, `Shared/Surfaces/ScreenTitle.swift`). `ScreenTitle` shows the screen's `nav.*` text in the `title` type token, has the header trait and the accessibility identifier `title.<area>`, and takes VoiceOver focus whenever its tab becomes selected or its screen appears.
  - Below the title come `.lsStatusLine` and the screen's `screen.<area>.intro` text in `body`.
  - The system navigation title is hidden, so the visible title is the one heading.
  - Feature folders never name each other's types (`ArchitectureTests`).
- **Settings.** `FamilyScreen` shows a `.lsSecondary` button labelled `settings.open` "Settings". It pushes `SettingsScreen` (`Features/Family/SettingsScreen.swift`): a `ScreenTitle` with `screen.settings.title`, the `screen.settings.intro` text, and single-select `ChoiceChips` (legend `settings.theme`) with `settings.theme.system`, `settings.theme.light` and `settings.theme.dark`.
  - The chips are bound to `@AppStorage(Prefs.appearance)`.
  - A change posts `settings.themeChanged` ("Theme set to %@.") to the Status line.
- **Status line wiring.**
  - One `StatusCenter` lives at the root in the environment.
  - Each tab change and each push or pop calls `noteNavigation()`.
  - A simultaneous tap gesture at the root calls `noteAction(at: .now)`.
  - `StatusLineState.noteAction(at:)` clears only a message posted more than `StatusLineState.actionGrace` (0.5s, a named constant) before the action, so the tap that posted a message does not clear it. Tests cover both sides of the grace.
- **Appearance probe (Debug only).** Inside `#if DEBUG`, the shell carries an accessibility element with the identifier `appearance-probe`. Its value is the resolved `colorScheme` ("light" or "dark"), so the tour can assert that the stored choice takes effect (#224).
- **Launch options.** `LaunchOptions` gains `screen: String?`, read from `-screen <name>` only inside `#if DEBUG`. `-screen gallery` opens the gallery full screen instead of the tabs.
- **Gallery.** `Features/Gallery/GalleryScreen.swift` and any helpers. Every file in `Features/Gallery/` is wholly inside `#if DEBUG … #endif`. Gallery sample text may be literal; the copy-scan exemption exists already, and Theme rules still apply. Each item has a stable accessibility identifier, `gallery.<item>`. It is a scrolling list of sections showing:
  - **Theme:** colour swatches with names, the nine type tokens, and the seven Domain tints with icon and label.
  - **Buttons:** primary, secondary, quiet, danger, and danger in the disabled look.
  - **Chips:** single-select with one selected, and multi-select with two selected and one with a gloss.
  - **Steppers:** single at 0, and at a set maximum; paired showing the refusal message.
  - **Toggles:** Helpful, Favourite and Hide, each off and on.
  - **Text field:** empty, filled, and with an error.
  - **Disclosure row:** collapsed and expanded, dashed and solid.
  - **Status line:** with and without Undo.
  - **Banners:** a stack of two, one with an action and one dismissable.
  - **Sheet:** a button that opens an `.lsSheet`.
  - **Destructive confirm:** buttons that open the plain and the typed confirm. A visible counter, `gallery.confirmCount`, counts confirmations.
  - **Badges:** both Source badges and the AI label.
  - **Controls at the top:**
    - an appearance picker (System, Light or Dark) applied with `.preferredColorScheme` to the gallery;
    - a text-size picker (default, xxxLarge, AX3 or AX5) applied with `.dynamicTypeSize`;
    - a Close that returns to the tabs.
- **Tour (`LittleStepsTour/TourTests.swift`).** Every test launches with `-inMemoryStore`. The tests:
  1. **Tabs.** Taps each of the five tabs. It asserts the tab button `isSelected`, that `title.<area>` exists, and that it has the header trait where XCUITest exposes it.
  2. **Settings and the theme.** Family, then Settings. It chooses Dark and asserts:
     - `appearance-probe` reads "dark";
     - the chip is selected;
     - the status line text "Theme set to Dark." is shown.

     It then changes tab and asserts the status line is gone. It sets System again.
  3. **Gallery at the default size**, launched with `-screen gallery`. It asserts:
     - a single-select chip reports `isSelected`;
     - a toggle's value flips when tapped;
     - the Stepper's "−" at 0 is labelled "0, minimum" and leaves the value at 0, and its adjustable value increments on `swipeUp()`;
     - the disclosure row's value changes between Expanded and Collapsed;
     - the sheet opens with its heading present and closes with Close;
     - the typed confirm: Danger pressed before typing keeps the sheet open and the count unchanged; typing "DELETE" and pressing confirms once (count +1) and closes; Cancel leaves the count unchanged;
     - the plain confirm confirms once.
  4. **Gallery at AX5**, launched with `-screen gallery` and `-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`. It scrolls to each section and asserts its main elements exist and are hittable. The tabs are walked again at AX5.
  5. **Bold Text** (#224) is a unit test, not part of the tour. Text with `.themeFont(.body)` hosted with `.environment(\.legibilityWeight, .bold)` must be wider than with `.regular`. If it is not, `ThemeFontModifier` steps the weight up one step when `legibilityWeight == .bold`, and the test then passes.
- **Release build guard.** `deploy/tests/ios-project.test.sh` gains a rule that every Swift file under `ios/LittleSteps/Features/Gallery/` has `#if DEBUG` as its first code line and `#endif` as its last, with planted negatives. The existing rule that launch arguments are read only under `#if DEBUG` covers `-screen`.
- **Copy scan (#226, App part).** `CopyUsageRules` also scans `App/`, now that the placeholder literal is gone. A planted negative in `App/` must fail.
- **Copy.** Use existing keys only. If a needed key is missing, add it to the catalog and to `CatalogTests` and record it under Implementation Notes. Tone rules apply.
- **Docs.**
  - `docs/a11y-passes.md` gets an "iPhone (Epic 26)" table listing what the tour checks for each screen, plus the gallery, at the default size and at AX5.
  - `ios/README.md` documents `-screen gallery` under the launch arguments.
  - `ios/LittleSteps/Features/README.md` lists the areas.

**Never:**
- No feature content beyond the placeholders. No sign-in, onboarding or consent (Epic 27/3). No Reminders or Privacy settings rows yet. No third-party package. Never put the gallery or `-screen` handling in a Release build.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Launch | default | Today tab selected; `title.today` focused | N/A |
| Tab change | tap Goals | Goals selected; `title.goals` focused; a status message cleared | N/A |
| Theme | Settings → Dark | probe "dark"; status "Theme set to Dark."; persists across launches | N/A |
| Posting tap | tap that posts a status | message stays (within grace) | N/A |
| Next tap | a later tap after grace | message cleared | N/A |
| Gallery | `-screen gallery` (Debug) | gallery full screen | Release ignores the argument |
| Typed confirm early | press Danger with empty field | sheet stays; count unchanged | N/A |
| AX5 | system size AX5 | every gallery section reachable and hittable; tabs work | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/App/`: `RootView.swift` (replace), `LittleStepsApp.swift` (appearance applied at the root; keep it), `LaunchOptions.swift` (add `screen`), `Prefs.swift`.
- `ios/LittleSteps/Shared/Surfaces/`: `StatusLine.swift` (add `actionGrace` and `noteAction(at:)`; keep the tests green), `Sheet.swift`, `DestructiveConfirm.swift`, `Banner.swift`, `Badges.swift`.
- `ios/LittleSteps/Shared/Controls/`: every control for the gallery.
- `ios/LittleSteps/Shared/Theme/ThemeFont.swift`: the Bold Text step-up, if needed.
- `ios/LittleStepsTests/CopyUsageTests.swift` (scan `App/`), `ArchitectureTests.swift`, `ThemeUsageTests.swift`, `AppContainerTests.swift` (launch options).
- `ios/LittleStepsTour/TourTests.swift`: the walk.
- `deploy/tests/ios-project.test.sh`: the gallery rule.

## Tasks & Acceptance

**Execution:**
- [x] `App/AppShell.swift`, `RootView.swift`, `LaunchOptions.swift`: the shell, the probe, the gallery route and the status wiring.
- [x] `Shared/Surfaces/ScreenTitle.swift`, `StatusLine.swift`: the focused title and the action grace.
- [x] `Features/{Today,Goals,Activities,Share,Family}/`: the placeholder screens and `SettingsScreen`.
- [x] `Features/Gallery/`: the gallery (Debug only).
- [x] `Shared/Theme/ThemeFont.swift`: Bold Text, if the test shows it is needed.
- [x] Tests: `ShellTests.swift` (launch options, grace, Bold Text), `CopyUsageTests` (`App/`), and the tour.
- [x] `deploy/tests/ios-project.test.sh`: the gallery rule.
- [x] Docs: `docs/a11y-passes.md`, `ios/README.md`, `ios/LittleSteps/Features/README.md`.

**Acceptance Criteria:**
- Given `xcodebuild test` for both schemes, when they run, then every unit test and every tour test passes, with no Swift warnings.
- Given `deploy/tests/ios-project.test.sh`, when it runs, then the gallery rule passes on the real tree and fails on the planted cases.

## Implementation Notes

- **Tab change clears the Status line unconditionally.** The shell's `TabView` selection binding calls `noteNavigation()` and then `noteAction()` (no grace) when the person picks another tab. The system tab bar does not reliably pass its taps to the root tap gesture, and no post is ever caused by a tab change, so the grace has nothing to protect there. The root `simultaneousGesture(TapGesture())` still calls `noteAction(at: .now)` for taps in content. `StatusLineState.noteAction()` (immediate) stays beside the new `noteAction(at:)`; `post(text:undo:at:)` records the post time.
- **Header trait (tour 1).** XCUITest does not expose traits. The tour asserts `title.<area>` exists, reads the area name, and sits above the intro text (the first text on the screen), as the closest reliable property.
- **Stepper `swipeUp()` (tour 3).** A touch swipe does not reach `accessibilityAdjustableAction`, and XCUITest has no `increment()`/`decrement()` for custom elements (`adjust(toNormalizedSliderPosition:)` throws for anything but a slider). The tour taps "More tried" and "Fewer tried" and asserts the adjustable element's value goes from "0, minimum" to "1". The "−" label "0, minimum" and the unchanged 0 are asserted as specified.
- **Stored appearance survives launches.** `-inMemoryStore` does not clear `UserDefaults`, so the Settings tour starts by choosing System, records the probe's value, and ends back on System.
- **Bold Text (#224).** `.themeFont(.body)` is already wider under `legibilityWeight == .bold`, so `ThemeFontModifier` is unchanged. A second test covers every token below weight 700 (`body`, `body-sm`, `meta`, `cue`). `display`, `title` and `section-label` do not change width under Bold Text (not asserted); left as is.
- **Gallery.** The text-size picker applies `.dynamicTypeSize` to the gallery's content, not to its own controls, so the controls stay usable at AX5. Pickers are system menus with literal sample text; chips and controls use existing catalog keys as sample labels. The paired Stepper starts at 2 and 2: the refusal message shows when "−" is pressed on Tried. The gallery's own Close is labelled "Close gallery" so it never collides with the sheet's "Close".
- **Pop clears with grace.** A pop (Back) calls `noteNavigation()` and `noteAction(at: .now)`, so a message posted by the same action survives and a later Back clears it. `ScreenTitle` takes an optional `tab` so Settings re-takes focus when Family is reselected. The gallery's appearance option "System" is renamed "App setting".
- **Probe.** `appearance-probe` is a 1pt clear element in a top-left overlay, Debug only; its values are static constants so the copy scan has no literal to flag.
- **Release build guard.** `rule_gallery` in `deploy/tests/ios-project.test.sh`, with four planted negatives and one allowed case. `strings` on the Release binary finds no `gallery.`, `-screen`, `GalleryScreen`, `inMemoryStore` or `appearance-probe`.
- **No new copy keys.** Every key used was already in the catalog.

## Spec Change Log

- Implementation, recorded at review (row 5). The frozen text says each tab change calls `noteNavigation()`. The shell calls it and then calls `noteAction()`, so a tab change always clears the Status line. This follows EXPERIENCE.md: a message survives only "the navigation its own action caused", and no posting action ever causes a tab change. It also matches the I/O matrix row "Tab change … a status message cleared". The known-bad state avoided is a message carried onto an unrelated tab. KEEP: `noteNavigation()` for pushes and pops, and the action grace for taps.
- Implementation (row 2). XCUITest cannot drive VoiceOver's adjustable action: a swipe does not reach it, there is no `increment()`, and `adjust(toNormalizedSliderPosition:)` works on sliders only. The tour checks the named "More" and "Fewer" buttons and the adjustable element's value. The adjustable action itself is checked in the Epic 24 VoiceOver pass (#233).

## Review Triage Log

Three independent reviewer subagents ran in parallel: Blind Hunter [BH], Edge Case Hunter [EC], Verification Gap [VG]. Patches went back to the implementation subagent.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | No tour step checks that a later content tap or a Settings pop clears the Status line [VG, BH] | medium | patch, fixed | tour waits past the grace and taps content; posts again and taps Back |
| 2 | The Stepper's adjustable action is never exercised [BH, EC] | medium | defer #233 | XCUITest cannot drive it (Spec Change Log); the button path and value are toured; the VoiceOver pass checks the action |
| 3 | The plain-confirm "Share" query can match the gallery chip [BH, EC] | medium | patch, fixed | scoped to the sheet |
| 4 | The AX5 scroll loop has no cap; the typed confirm and Settings are not walked at AX5 [BH, EC] | medium | patch, fixed | capped loops; typed confirm opened and cancelled; Settings reached at AX5 |
| 5 | A tab change calls `noteNavigation()` then `noteAction()`, against the frozen wording [BH] | false | Spec Change Log | matches EXPERIENCE and the I/O matrix; recorded |
| 6 | A pushed Settings title never re-takes focus on tab reselect [EC] | low | patch, fixed | `ScreenTitle` takes a tab area; Settings uses `family` |
| 7 | A clock moving backwards stops taps clearing the message [EC] | low | patch, fixed | negative elapsed time counts as past the grace; tested |
| 8 | `styleTabBar()` re-runs in `init` [BH, EC] | low | patch, fixed | applied once |
| 9 | `-screen -inMemoryStore` takes the next flag as the screen [EC] | low | patch, fixed | a value starting with "-" is ignored; tested |
| 10 | Gallery "System" shows the stored theme; Domain list literal can drift [EC, BH] | low | patch, fixed | renamed "App setting"; built from `DomainFamily.allCases` |
| 11 | `rule_gallery` passes when the folder is missing, accepts `#else`, fails on `#endif // …` [BH, EC] | medium | patch, fixed | the three cases handled, planted negatives |
| 12 | `docs/a11y-passes.md` overstates the Bold Text coverage [BH] | low | patch, fixed | states the tokens covered |
| 13 | References to the removed `root` identifier [EC] | low | patch, checked | none left |
| 14 | The tour is the only check of the shell and CI does not run it [VG] | medium | defer #232 | AD-18 keeps the tour separate; the CI cost decision is tracked |
| 15 | A VoiceOver double-tap may not reach the root tap gesture [BH] | maybe-false (medium if true) | defer #233 | to be settled in the Epic 24 manual VoiceOver pass |
| 27 | Back is a UIKit tap the root gesture never sees, so the pop did not clear the Status line (found while fixing row 1) | medium | patch, fixed | `FamilyScreen` calls `noteAction(at:)` when the path shrinks; toured |
| 16 | The tour does not assert VoiceOver focus on titles and sheet headings [VG, BH] | low | reject | XCUITest cannot read VoiceOver focus; the manual pass is Epic 24 (P2) per `docs/a11y-passes.md` |
| 17 | Reselecting the current tab does not pop to root or clear [EC] | low | reject | not in the spec; Family is the only stack and Back is visible |
| 18 | Tab title fonts don't follow Dynamic Type; the edge is a hairline, not 1pt [BH, EC] | low | reject | the system tab bar uses the large-content viewer at accessibility sizes; the hairline is the system's top edge |
| 19 | A failed tour step leaves Dark stored [EC] | low | reject | every Settings run starts by choosing System |
| 20 | The System probe value is compared only with itself [VG, BH] | low | reject | the simulator's own appearance varies by machine; Dark is asserted exactly |
| 21 | Gallery pickers, token and tint counts are not asserted [BH] | low | reject | the gallery is a viewing aid; token sets are pinned by `ThemeTokenTests` |
| 22 | Undo tap races `noteAction` [BH] | false | reject | both clear the message; Undo runs its closure first |
| 23 | The paired refusal message is not shown on open [EC] | low | reject | it appears only after a refused press, by design; the tour presses it |
| 24 | Weak unit tests (grace constant, placeholder prefix); header trait checked by position [BH] | low | reject | covered by the behaviour tests; XCUITest does not expose traits |
| 25 | The tour is tied to English copy [BH] | low | reject | the tour asserts the real copy on purpose; copy changes update it |
| 26 | `sprint-status.yaml` date later than the story [BH] | low | patch, fixed | corrected |

## Design Notes

- XCUITest reads `isSelected`, `value`, `label` and `hasFocus` directly. VoiceOver itself is not running in the tour, so "focus lands on the title" is checked through the accessibility focus the app requests: the title exists and is the first element. The manual VoiceOver listening pass is Epic 24 (P2), per `docs/a11y-passes.md`.
- `-UIPreferredContentSizeCategoryName` is a UIKit argument honoured in every build. It is not one of the app's own launch arguments, so it is not subject to the Debug rule.

## Verification

**Commands:**
- From `ios/`: `rm -rf ../build/test-reports/LittleSteps.xcresult && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO`. Expected: TEST SUCCEEDED, with no Swift warnings.
- From `ios/`: `xcodebuild test -project LittleSteps.xcodeproj -scheme LittleStepsTour -destination 'platform=iOS Simulator,name=iPhone 18 Pro' CODE_SIGNING_ALLOWED=NO`. Expected: TEST SUCCEEDED, with every tour test listed.
- From `ios/`: `xcodebuild build -project LittleSteps.xcodeproj -scheme LittleSteps -configuration Release -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO`. Expected: it builds with no Swift warnings, and `strings` on the binary finds no `gallery.` identifier and no `-screen`.
- `deploy/tests/ios-project.test.sh` and `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*`. Expected: they pass, and shellcheck is clean.
