# Accessibility passes

What has been checked for accessibility, screen by screen. On the iPhone the checks are VoiceOver semantics and Dynamic Type, in unit tests and the `LittleStepsTour` walk (spine AD-18); iPhone results are added here as the screens arrive (Epic 26 onward). The manual VoiceOver passes belong to Epic 24 (P2).

The results below are from the retired web version (removed in Story 26.1, tag `archive/web-stack`), kept as a record. They ran in CI as the job "Frontend: accessibility" (Playwright and axe) until #199.

Rules checked: no serious or critical axe violation in light or dark (UX-DR119); no horizontal scroll and no truncated label at 320 CSS px and 200% text (UX-DR120); the reflow rules (UX-DR121); no state shown by colour alone (UX-DR123).

## Automated results

Run: Chromium against the Vite test-mode dev server (`npm run test:e2e`), 2026-11-07. "Pass" means every automated check named above passed for that screen in that run; the specs enforce it on every CI run. The "200% text" checks set the root font size to 200%, which scales rem-based text (all text here is in rem) and does not model a browser's text-only zoom.

| Screen | Route | axe 360, 768 and 1280px, light and dark | 320px at 200% text | Notes |
|---|---|---|---|---|
| Today | `/today` | Pass | Pass | Placeholder content |
| Goals | `/goals` | Pass | Pass | Placeholder content |
| Activities | `/activities` | Pass | Pass | Placeholder content |
| Share | `/share` | Pass | Pass | Placeholder content |
| Family | `/family` | Pass | Pass | Link to Settings |
| Settings | `/family/settings` | Pass | Pass | Theme chips, install row. `settings.spec.ts` also checks an explicit Dark choice on a light device and the open install offer |
| Not found | any unknown path | Pass | Pass | |
| Component gallery | `/dev/gallery` | Pass | Pass | Dev and test builds only; includes the 360, 768 and 1280px control frames |
| Sheet | gallery "Open sheet" | Pass (360px, light and dark, in `dialog.spec.ts`) | Pass | Phone, tablet and short viewport sizing in `dialog.spec.ts` and `a11y-reflow.spec.ts` |
| Dialog | gallery "Open dialog", and the install offer | Pass (install offer: `settings.spec.ts`) | Pass | Stacked actions below a 400px container and above 130% text, side by side otherwise |

## iPhone (Epic 26)

Checked by the `LittleStepsTour` scheme (UI tests, Story 26.6) in the simulator, once at the default text size and once at AX5 (`-UIPreferredContentSizeCategoryName UICTContentSizeCategoryAccessibilityXXXL`). VoiceOver itself is not running, so traits, labels and values are read through XCUITest; "focus lands on the title" is checked as "the title exists and is the first text". The header trait is not exposed to XCUITest, so the tour asserts the title's position instead. The manual VoiceOver pass is Epic 24.

| Screen | Default size | AX5 |
|---|---|---|
| Tab bar (five tabs) | Each tab has the selected trait when tapped; Today is selected at launch | Same, walked again after the gallery |
| Today, Goals, Activities, Share, Family | `title.<area>` exists, reads the area name and sits above the intro text | Same |
| Settings | Dark chip reads selected; the appearance probe reads "dark"; the Status line says "Theme set to Dark."; a later tap on empty content, Back to Family and a tab change each clear it; System chip selects again | Opens; title and the three theme chips exist and are hittable |
| Gallery: chips | Selected single-select chip has the selected trait; tapping another moves it | Chip groups exist and are hittable |
| Gallery: Stepper | "−" at 0 is labelled "0, minimum" and leaves 0; the adjustable value goes "0, minimum" → "1" after "More tried" (XCUITest cannot send the VoiceOver adjust gesture) | Steppers exist and are hittable |
| Gallery: toggles | Helpful toggle's value flips when tapped | All six exist and are hittable |
| Gallery: disclosure row | Value changes Collapsed → Expanded | All four exist and are hittable |
| Gallery: sheet | Opens on its heading; Close closes it | Opens; Close is hittable and closes it |
| Gallery: Destructive confirm | Typed: Danger before typing keeps it open and the count unchanged; typing DELETE then Danger confirms once; Cancel changes nothing. Plain confirms once | Typed confirm opens and Cancel leaves the count unchanged |
| Gallery: Theme, buttons, text fields, Status line, Banners, Badges | Exist (the gallery opens on them) | Exist and are hittable after scrolling |
| Bold Text (#224) | Unit tests: `body` is wider under Bold Text, and so is every token below weight 700 (`body`, `body-sm`, `meta`, `cue`). `heading` and `label` (700 and 800) are not asserted; `display`, `title` and `section-label` do not change width under Bold Text | Not applicable |

## Reflow rules (UX-DR121), automated

| Rule | Check |
|---|---|
| Two-button footers side by side only at 400px or wider and 130% text or less, otherwise stacked with the primary at the bottom | Dialog actions at 360, 768 and 1280px, and at 130% and 150% text |
| Labels wrap | No clipped or ellipsised label on any screen at 320px and 200% text |
| Under 500px tall, pinned footers and the bottom nav unpin | Nav is static and a sheet scrolls as a whole at 360 by 480 |
| `scroll-padding-bottom` matches the pinned footer height | Equal to the measured nav height at 100% and 200% text |
| Chips, status line and steppers use min-height, never a fixed height | CSS check (`src/ui/layout-rules.test.ts`) and a text-spacing test (WCAG 1.4.12) |

## No state by colour alone (UX-DR123), automated

| State | What also carries it |
|---|---|
| Selected chip | Check glyph and heavier label |
| Active nav item | A bar, a heavier label and `aria-current="page"` |
| Source (Care Team, parent-proposed) | The badge text |
| AI-suggested | The label text |
| Please check this | The text and an info glyph |
| Status | The status line text |

## Manual passes (Epic 24, not done)

| Pass | Status |
|---|---|
| VoiceOver on iOS | Not done |
| VoiceOver on macOS | Not done |
| TalkBack on Android | Not done |
| NVDA on Windows | Not done |
