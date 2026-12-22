---
title: 'Story 26.5: Surfaces, feedback and labels'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '0f9b792'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/DESIGN.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md'
  - '{project-root}/.specs/implementation-artifacts/spec-26-4-core-controls-with-voiceover-semantics.md'
  - '{project-root}/ios/LittleSteps/Shared/README.md'
  - '{project-root}/ios/LittleSteps/Resources/README.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** Screens need one consistent way to confirm an action, show a lasting notice, open a sheet, ask before destroying data, and mark where a record came from. Without shared pieces, each screen would do these differently and break the EXPERIENCE rules: Undo, announcement order, focus return, the typed confirm, and labels that never rely on colour. Issue #207.

**Approach:** Build these pieces once, from the Theme tokens, the catalog copy and the Story 26.4 controls:
- the Status line, with a small state model;
- the Banner and the banner stack;
- a sheet modifier;
- the Destructive confirm, in plain and typed variants;
- the Source badge and the AI label.

They live in `ios/LittleSteps/Shared/Surfaces/`. The behaviour sits in pure, unit-tested rules, and sizes are measured through hosting, as in Story 26.4.

## Boundaries & Constraints

**Always:**

- **Status line model.** `StatusLineState` is a Foundation-only value type that `@Observable StatusCenter` (in `Shared/Surfaces/`) wraps. It has:
  - `post(text:undo:)`, which replaces any current message;
  - `noteNavigation()`. The first navigation after a post keeps the message, because it survives the navigation its own action caused. Any later navigation clears it.
  - `noteAction()`, which clears it. The next user action clears it.
  - No timer.
- **Status line view.** `StatusLineView` follows DESIGN.md `status-line`:
  - card fill, 1pt `outline` border, `md` radius, `body-sm` ink text;
  - no icon and no animation;
  - an optional quiet Undo at the end, using `banner.undo` "Undo". Undo runs the closure and clears the message.
  - It sits under the screen title and any banners. `StatusLinePlacement` is a modifier the screen puts under its title.
  - **Announcement:** posting sends an `AccessibilityNotification.Announcement` built from an `AttributedString` with `accessibilitySpeechQueueAnnouncement = true`. It is queued after the title, so it is heard in order (EXPERIENCE › Accessibility Floor › Status messages). The builder is a pure function and is tested.
- **Banner.** `BannerView` follows DESIGN.md `banner`:
  - card fill, 1pt `outline-strong` edge, `md` radius, `body-sm` text;
  - **at most one** action, by type: `action: BannerAction?` (a label key and a closure), drawn as a quiet button;
  - when the banner can be dismissed, a quiet × button whose accessibility label is `banner.dismiss` ("Dismiss notice: %@") with the banner's first words. Its visible glyph is decorative.
- **Banner stack.** `BannerStack` lays out the banners in content, never as an overlay, so they never block the screen:
  - newest first, `Theme.spacing.s2` apart;
  - a `.contain` group labelled `banner.region` "Notices".
  - Ordering is a pure function, `BannerRules.ordered(_:)` by posted date, descending.
- **Sheet.** `.lsSheet(isPresented:headingKey:content:)` presents with system detents (`.medium`, `.large`) and a visible Close button (`surface.close` "Close", top trailing). Its content has `sheet` padding (`Theme.spacing.s5`) on card fill.
  - **Focus in:** the heading (`heading` type, header trait) is the first element and gets VoiceOver focus on appear, through `@AccessibilityFocusState`.
  - **Focus back:** on dismiss, focus returns to the control the modifier is attached to (an `@AccessibilityFocusState` on the opener).
  - Swipe-to-dismiss stays available but is never the only way out. Under Reduce Motion the system presentation is used without added transitions.
- **Destructive confirm.** `DestructiveConfirm` is presented as an `.lsSheet` and follows DESIGN.md › Destructive confirm. It shows the heading key, the consequence in `body`, then the actions.
  - **Plain variant:** a `.lsDanger` button (caller's label key) and a quiet Cancel, using the new key `confirm.cancel` "Cancel".
  - **Typed variant:** adds a `LabeledTextField` whose label is `confirm.typeDelete` ("Type DELETE to confirm").
    - Until the text matches, the Danger button is drawn in the disabled look (card fill, 1pt `outline-strong`, `ink-disabled` label). It stays in place, focusable and tappable, and its accessibility hint is the instruction.
    - Pressing it before a match does nothing destructive. It moves keyboard and VoiceOver focus to the field and shows the instruction inline below the field, in ink with a leading glyph (the field's error slot).
    - Matching is `ConfirmRules.matches(_:required:)`: the text after trimming whitespace must equal `required` exactly, case-sensitive.
  - **Cancel:** closes the sheet and calls nothing.
  - The confirm closure runs only after a match (typed) or a press (plain), then the sheet closes.
- **Source badge and AI label.**
  - `SourceBadge(.careTeam)` shows `surface.sourceCareTeam` "Care Team" with the `care-team-soft` background and `care-team` text. `SourceBadge(.parentProposed)` shows `surface.sourceProposed` "Proposed by you" with `parent-proposed-soft` and `parent-proposed`.
  - `AILabel` shows `surface.aiSuggested` "AI-suggested", with `floor` fill, `ink-soft` text and a 1pt `outline` border.
  - All are full-radius pills in `meta` type that grow with their text. They are text, never colour only, and read as static text with their visible words.
- **Copy and Theme.** All text comes from catalog keys. The only new key is `confirm.cancel`, added to the catalog and to the `CatalogTests` tables. Theme tokens only, with no literals or shadows (the source scans must pass). Any animation goes through `.lsAnimation`.
- **Tests (Swift Testing):**
  - `StatusLineState`: post, replace, survives the first navigation, cleared by the next navigation, cleared by an action, Undo runs and clears.
  - The announcement builder sets the queue attribute and the text.
  - `BannerRules.ordered`: newest first.
  - The dismiss label uses the first words. `ConfirmRules.matches`: "DELETE", " DELETE\n", "delete", "DELET", "DELETE NOW" and "".
  - The typed-confirm state: a press before the match returns a "focus field and show instruction" outcome, and a press after the match returns "confirm". Expose this as a pure function the view uses.
  - Badge and label texts.
  - Hosted size tests at width 390 for the status line, a banner with an action, both badges and the AI label. Each is at least as tall as its text at `.large`, and taller at `.accessibility5` with a long text, within 390pt.
- **README.** `ios/LittleSteps/Shared/README.md` gets one line per surface.

**Never:**
- No screen, tab shell or gallery (Story 26.6). No timed fade, toast or overlay notice. No third-party package. No new copy beyond `confirm.cancel`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Status after save | post "Review saved." with undo, then navigation | still shown; next action clears it | N/A |
| Second navigation | posted, navigation, navigation | cleared | N/A |
| Replace | post A, post B | B shown | N/A |
| Undo | tap Undo | closure runs once; message cleared | N/A |
| Banners | posted at t1, t2, t3 | order t3, t2, t1 | N/A |
| Typed early press | text "DELET", press Danger | no confirm; focus to field; instruction shown | N/A |
| Typed match | text " DELETE ", press | confirm runs; sheet closes | N/A |
| Case | text "delete" | no match | N/A |
| Cancel | press Cancel | sheet closes; nothing called | N/A |

</frozen-after-approval>

## Code Map

- `ios/LittleSteps/Shared/Controls/`: `ButtonStyles.swift` (`.lsDanger`, `.lsQuiet`), `LabeledTextField.swift` (error slot, focus), `Motion.swift`, `ControlText.swift` (the pattern for pure text functions). Reuse them; do not duplicate.
- `ios/LittleSteps/Shared/Theme/Theme.swift`: tokens. `banner` and `status-line` use `md`, badges use `full`, the sheet uses `s5`.
- `Localizable.xcstrings`: the carried `banner.undo`, `banner.dismiss`, `banner.region`, `surface.close`, `surface.sourceCareTeam`, `surface.sourceProposed`, `surface.aiSuggested`, `confirm.typeDelete` and `status.*` already exist.
- `ios/LittleStepsTests/CatalogTests.swift`, `ThemeUsageTests.swift`, `CopyUsageTests.swift`, `ControlSizeTests.swift`: the tables to extend and the patterns to follow.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Shared/Surfaces/`: `StatusLine.swift` (state, center, view, announcement), `Banner.swift` (view, stack, rules), `Sheet.swift` (`.lsSheet`), `DestructiveConfirm.swift` (view, `ConfirmRules`), `Badges.swift` (`SourceBadge`, `AILabel`).
- [x] `Localizable.xcstrings` and `CatalogTests.swift`: `confirm.cancel`.
- [x] `ios/LittleStepsTests/SurfacesTests.swift` (rules and texts) and `SurfaceSizeTests.swift` (hosted sizes).
- [x] `ios/LittleSteps/Shared/README.md`.

**Acceptance Criteria:**
- Given `xcodebuild test`, when it runs, then all tests pass with no Swift warnings, the tour passes, and the source scans pass over the new code.

## Implementation Notes

- **Announcement attribute (deviation):** `accessibilitySpeechQueueAnnouncement` is deprecated since iOS 17 and the build must have no warnings, so the builder sets its replacement, `accessibilitySpeechAnnouncementPriority = .low`, which the SDK documents as "queued and spoken when other speech has completed". Same behaviour, tested.
- `LSButtonStyle` gained `looksDisabled` (`.lsDanger(fullWidth:looksDisabled:)`) and `LabeledTextField` gained `focusTrigger`, so the typed confirm can draw the disabled look on an enabled button and move keyboard and VoiceOver focus to the field.
- The sheet draws the dark-mode `outline-strong` edge on the top and sides (DESIGN.md `sheet`), added at review (row 6).

## Spec Change Log

- Implementation (recorded at review). The frozen Status line bullet names `accessibilitySpeechQueueAnnouncement`, which is deprecated since iOS 17 and would add a build warning. The builder sets `accessibilitySpeechAnnouncementPriority = .low` instead; the SDK describes it as queued and spoken once other speech completes. That keeps the intent, "heard after the title, no timer". The known-bad state avoided is a deprecation warning, against the no-warnings rule. On-device confirmation of the order is #230. KEEP: the builder stays a pure, tested function.

## Review Triage Log

Three independent reviewer subagents ran in parallel: Blind Hunter [BH], Edge Case Hunter [EC] and Verification Gap [VG]. Patches went back to the implementation subagent.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | The typed field autocapitalises and autocorrects against the case-sensitive "DELETE" [BH] | medium | patch, fixed | characters autocapitalisation, autocorrection off |
| 2 | `required` is configurable but the instruction always says DELETE [BH] | low | patch, fixed | the typed variant always requires `ConfirmRules.requiredWord` |
| 3 | A second early press is silent for VoiceOver [EC, VG] | medium | patch, fixed | the instruction is announced on every early press |
| 4 | The instruction reappears after match then mismatch without a press [EC] | low | patch, fixed | cleared when the text changes |
| 5 | A double tap can run `onConfirm` twice [EC] | medium | patch, fixed | runs at most once per presentation; tested |
| 6 | The dark-mode `outline-strong` sheet edge from DESIGN.md is missing [BH] | low | patch, fixed | top and side edge in dark mode only |
| 7 | Focus-back targets whatever view `.lsSheet` wraps [EC, BH, VG] | medium | patch, fixed (doc) + defer #230 | documented: attach to the opening control; on-device check in #230 |
| 8 | Empty banner text gives "Dismiss notice: "; equal dates order unstably [EC, BH] | low | patch, fixed | falls back to "Notices"; ties broken by id; tested |
| 9 | The announcement test is named for the deprecated queue attribute [BH] | low | patch, fixed | renamed |
| 10 | The announcement uses `.low` priority, not the frozen queue attribute; order unproven [BH, EC] | medium | Spec Change Log + defer #230 | the attribute is deprecated (warning); `.low` is documented as queued; device check in #230 |
| 11 | Nothing calls `noteNavigation()` / `noteAction()` [VG, EC, BH] | medium | defer #230 | no screens until Story 26.6 |
| 12 | Destructive confirm view wiring (early press, Cancel, confirm then close), heading focus timing and the disabled look on an enabled button are untested at view level [VG, BH, EC] | medium | defer #230 | the pure rules are tested; the view is driven by the 26.6 tour |
| 13 | The label, error and hint repeat the same sentence [EC] | low | reject | the error slot is hidden from VoiceOver; the hint shows only before a match |
| 14 | Unicode look-alikes or non-NFC input in the typed word [EC] | low | reject | the word is typed with the keyboard and capitalisation is forced; a mismatch fails safe (no deletion) |
| 15 | Posting empty status text [EC] | low | reject | callers post catalog text, never empty |
| 16 | Badge size tests use short text [BH, EC] | false | reject | badge text is fixed catalog text; growth at AX5 comes from the type scale, which the test checks |
| 17 | `lsStatusLine` wraps content in a `VStack`; no live region [BH] | low | reject | the placement is the screen's title area by design; the announcement replaces a live region |
| 18 | `lsDanger` has two overloads; `enabled` renamed [BH] | low | reject | cosmetic |
| 19 | `StatusCenter` is not `@MainActor` [BH] | false | reject | the target's default actor isolation is MainActor |
| 20 | Pill contrast pairs not tested [BH] | false | reject | the pairs are DESIGN.md tokens, which own contrast |
| 21 | Spec tasks unchecked, logs empty [BH] | false | reject | completed at story finish |

## Design Notes

- **Announcement order:** a queued announcement (`accessibilitySpeechQueueAnnouncement`) waits for the current utterance, which is the screen title VoiceOver reads after navigation. That gives "title, then status" without a timer.
- **Checking it on a device:** the tour checks focus and announcements once Story 26.6 has screens to drive (#228 covers the controls; #230 the surfaces).

## Verification

**Commands:**
- From `ios/`: `rm -rf ../build/test-reports/LittleSteps.xcresult && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO`. Expected: TEST SUCCEEDED, with no Swift warnings.
- The same command with `-scheme LittleStepsTour`. Expected: TEST SUCCEEDED.
- `deploy/tests/ios-project.test.sh`. Expected: it passes.
