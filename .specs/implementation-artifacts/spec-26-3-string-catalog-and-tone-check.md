---
title: 'Story 26.3: String Catalog and tone check'
type: 'feature'
created: '2026-12-22'
status: 'done'
baseline_commit: '69c40e7'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/ux-designs/ux-little-steps-2026-11-05/EXPERIENCE.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The iPhone app has no copy catalog, so screens would hard-code sentences that skip the tone rules and can't be translated. The Epic 2 catalog and tone check exist only in the archived web stack. Issue #205.

**Approach:**
- Carry the Epic 2 catalog (`git show archive/web-stack:frontend/src/i18n/messages.ts`) into `ios/LittleSteps/Resources/Localizable.xcstrings`. Leave out the web-only keys, and add the 2026-12-22 EXPERIENCE copy.
- Add a small `Copy` lookup.
- Port the tone check (`frontend/src/i18n/tone.ts` and its tests) to Swift, extended to streaks, "failed", exclamation marks and countdowns.
- Add a source-scan test that fails when feature or shared UI code shows a literal that is not a catalog key.

## Boundaries & Constraints

**Always:**

- **Catalog format:**
  - `sourceLanguage` is `en`, with English only.
  - Each key is the web `group.name` key, matching `^[a-z][a-zA-Z0-9]*(\.[a-z][a-zA-Z0-9]*)+$`.
  - Each entry is `"extractionState": "manual"` with an English `stringUnit` (state `translated`).
  - Placeholders become format specifiers: `%lld` for a count or number, `%@` for text. Two or more placeholders use positional forms (`%1$@`, `%2$lld`). No `{name}` survives.
  - Keys with a count use plural variations (`one` and `other`). Example: `status.itemsCovered` is "1 item covered" or "%lld items covered".
  - Set `SWIFT_EMIT_LOC_STRINGS: NO` on the app target in `ios/project.yml`, so builds never add extracted literals to the catalog.
- **Carried:** every web key except the ones listed below, with its text unchanged apart from placeholders and plurals.
- **Left out:**
  - sign-in, invites, sync, offline and the web: `banner.offline`, `error.offlineKept`, `state.needsConnection`, `invite.*`, `error.removedFromFamily`, `pwa.*`, `settings.addToHome`, `settings.alreadyInstalled`, `settings.installUnavailable`, `nav.label`, `nav.skip`, `screen.titleFormat`, `screen.notFound.*`, `screen.settings.subject`, `settings.back`;
  - security notices and shared-Family deletion: `security.*`, `banner.deletionPending`, `confirm.deleteFamily`, `confirm.removeCaregiver`, `confirm.leaveFamily`.
- **Changed to the 2026-12-22 EXPERIENCE wording:**
  - `consent.notGiven`: "LittleSteps needs your agreement to keep your family's information on this iPhone. You can read the cards again whenever you're ready."
  - `error.cameraDenied`: "Camera access is off. You can pick a photo or file instead, or turn the camera on in Settings."
- **Added from EXPERIENCE 2026-12-22:**
  - `consent.agree` "I agree"
  - `reminder.offer` "Get a gentle reminder on plan days?"
  - `reminder.body` "A few minutes of play today? %@ is ready."
  - `cover.title` "Cover before keeping"
  - `cover.found` "We found these"
  - `cover.everythingElse` "Everything else on the page"
  - `cover.keep` "Keep %1$lld page(s) with %2$lld item(s) covered", using plural variations for both counts
  - `backup.now` "Back up now"
  - `backup.restore` "Restore from a file"
  - `backup.folder` "Backup folder"
  - `backup.notEncrypted` "This file is not encrypted. It stays under your control."
  - `banner.backupStale` "Your last backup was %lld days ago", plural
  - `confirm.restore` "This replaces everything on this iPhone with the backup from %@."
  - `settings.deleteEverything` "Delete everything"
  - `confirm.deleteEverything` "Everything in LittleSteps on this iPhone will be deleted now. Back up first if you may want it again."
  - `state.aiUnavailable` "More ideas need Apple Intelligence, which isn't on this iPhone"
- **`Copy` lookup** (`ios/LittleSteps/Shared/Copy.swift`, Foundation only):
  - `Copy.string(_ key: String, _ args: CVarArg...) -> String` reads `Bundle.main` (table `Localizable`) and formats with the current locale.
  - An unknown or empty key returns a visible `[key]`, or `[empty key]`, never blank.
  - Views use `Text(Copy.string("…"))`, or `Text("group.name")` when the key has no argument.
- **Tone check** (`ios/LittleSteps/Shared/Tone.swift`, Foundation only):
  - `Tone.bannedPhrases(in:) -> [String]` returns labels.
  - It normalises with NFKC and curly-to-straight apostrophes, and matches case-insensitively and whole-word, with a run of whitespace for each space.
  - Banned:
    - the web list: Missed, Session failed, Insufficient data, No progress, Network error, Error 500, Something went wrong, Great job, `/10`, and `x out of 10` (same patterns and exclusions as `tone.ts`);
    - `streak` / `streaks`;
    - `failed`;
    - `score` / `scores`;
    - any `!`;
    - countdowns: a number or `%lld` followed by `day(s)` / `hour(s)` / `minute(s)` and `left` / `remaining`, plus "only … left" / "only … remaining".
- **Tests** (Swift Testing). They read `Localizable.xcstrings` from the repo through `#filePath`, like `ThemeTokenTests` reads DESIGN.md, with a guard that the file was found. They cover:
  - every value (including plural variations) passes the tone check;
  - key format; non-empty values; no `{` placeholder left; every left-out key is absent; every added key is present with its text;
  - the two standard labels are exact (`label.aiSuggested`, `label.proposedByYou`);
  - `Copy.string` returns the text and formats a placeholder, a plural, and an unknown or empty key;
  - every web tone case ported with its negatives (dismissed, 1/100, 2026/10), plus a planted case for each new rule, and near misses that must pass: "remaining activities", "That's okay — logged as not today", "%lld items covered".
- **Literal scan** (in `Features/` and `Shared/`, comments ignored; reuse the `ThemeUsageRules` / `ArchitectureRules` helpers):
  - A string literal as the first argument of `Text(`, `Button(`, `Label(`, `Toggle(`, `.navigationTitle(` or `.accessibilityLabel(` must be a catalog key.
  - The same applies to every literal passed to `Copy.string(`.
  - `Text(verbatim:` with a literal, or a literal with `\(` interpolation in those positions, always fails.
  - Files under `Features/Gallery/` are exempt. That is the Debug-only gallery of Story 26.6, so a test checks the exemption applies only to that folder.
  - Each rule has a planted-violation negative test, and the real source tree passes.
- **Docs:** one short section in `ios/LittleSteps/Resources/README.md`, created or extended, as the single source for how to add copy. `ios/README.md` and `docs/CONTRIBUTING.md` only link to it where they mention copy. Update any CONTRIBUTING text that still points at the web catalog.

**Never:**
- No translation into other languages. No screen or view (26.4 to 26.6). No copy invented beyond the lists above. Never change the wording of a carried key except the two named.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Tone hit | "You missed a day", "3 day streak", "Upload failed", "Great job!", "Only 2 days left", "%lld hours remaining", "Your score" | labels returned | N/A |
| Tone near miss | "The notice was dismissed.", "Page 1/100", "2026/10", "remaining activities", "%lld items covered" | none | N/A |
| Copy lookup | `status.reviewSaved`; `status.swapped` with "Bubbles"; `status.itemsCovered` with 1 and 3 | "Review saved."; "Swapped for Bubbles · Undo"; "1 item covered" and "3 items covered" | N/A |
| Unknown key | `no.such.key`; `""` | `[no.such.key]`; `[empty key]` | never blank |
| Literal in a view | planted `Text("Hello")` in `Features/Today/` | scan names file and line | negative test |
| Key in a view | `Text("nav.today")`, `Button("confirm.share") {}` | passes | N/A |

</frozen-after-approval>

## Code Map

- `git show archive/web-stack:frontend/src/i18n/messages.ts`, `tone.ts`, `messages.test.ts`, `spine-copy.test.ts`, `error-copy.test.ts`: the source text and the test cases to port. Do not restore any web file.
- `ios/project.yml`: the app target's settings get `SWIFT_EMIT_LOC_STRINGS: NO`. Sources are folders, so the catalog needs no project entry.
- `ios/LittleSteps/Resources/`: has `Assets.xcassets` and `Content/`. The catalog goes beside them.
- `ios/LittleStepsTests/ThemeUsageTests.swift`, `ArchitectureTests.swift`, `DesignDoc.swift`: helpers for the repo root, file lists and comment blanking.
- `deploy/tests/ios-project.test.sh` must keep passing.

## Tasks & Acceptance

**Execution:**
- [x] `ios/LittleSteps/Resources/Localizable.xcstrings`: the carried, changed and added keys.
- [x] `ios/LittleSteps/Shared/Copy.swift`, `Tone.swift`: the lookup and the tone check.
- [x] `ios/project.yml`: `SWIFT_EMIT_LOC_STRINGS: NO`.
- [x] `ios/LittleStepsTests/CatalogTests.swift`, `ToneTests.swift`, `CopyUsageTests.swift`: the tests listed under Always.
- [x] `ios/LittleSteps/Resources/README.md` (how to add copy), with links from `ios/README.md` and `docs/CONTRIBUTING.md`.

**Acceptance Criteria:**
- Given `xcodebuild test`, when it runs, then all new and existing tests pass, there are no Swift warnings, and the tour still passes.
- Given a planted banned phrase or a planted view literal, when the tests run, then they fail and name it.

## Implementation Notes

- Plural variations are used only where the wording changes with the count: `status.itemsCovered`, `banner.backupStale` and `cover.keep` (substitutions `pages` and `items`, rendered "Keep 1 page with 3 items covered"). Carried keys with a count that never changes the wording (`stepper.*`, `error.checkThisLeft`) use a plain `%lld`.
- The catalog has 94 keys (78 carried or changed from the web catalog, 16 added). Left-out keys are listed in `CatalogTests`.
- The literal scan checks only the first argument of `Copy.string(` (the key); later arguments are values.
- `CatalogTests` also holds the `Copy.string` tests; `CatalogFile` (the catalog reader) lives there too.
- Verification: LittleSteps 62 tests in 9 suites passed, LittleStepsTour passed, no Swift warnings. Negative by hand: "Keep your streak going!" planted in `status.reviewSaved` failed `everyValuePassesTheToneCheck`, naming the key and `["streak", "!"]`; the catalog was restored byte for byte.

- A plural `one` variant may carry no specifier ("1 item covered"); when it has specifiers they must equal `other`'s (review row 2).

## Spec Change Log

## Review Triage Log

Three independent reviewer subagents ran in parallel over the diff: Blind Hunter [BH], Edge Case Hunter [EC], Verification Gap [VG]. Patches went back to the implementation subagent.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | Carried keys not pinned: deleting or rewording one passes (`count > 50` only) [VG, BH] | medium | patch, fixed | carried key→text table; key set must equal carried ∪ added |
| 2 | Plural entries not checked for `one`/`other`; specifiers not checked; assembled plural sentences not tone-checked [BH, EC] | medium | patch, fixed | plural, specifier and assembled-sentence checks in `CatalogTests` |
| 3 | Only the first `Copy.string` argument is checked, though the spec says every literal; a sentence can pass as an argument [EC] | medium | patch, fixed | every string-literal argument must be a key; planted case |
| 4 | Raw strings, concatenation and ternaries with a literal escape the scan [VG, BH, EC] | medium | patch, fixed | `#"` treated as a literal; a checked literal must be followed by `,` or `)`; planted cases |
| 5 | Many text-showing calls and `LocalizedStringKey(` / `String(localized:` / `NSLocalizedString(` are not scanned; head test only checks `count >= 1` [BH, EC, VG] | medium | patch, fixed | heads added, one planted case each, message names the head |
| 6 | Tone rules compiled with `try?` per call; a bad pattern disables its rule silently [BH, EC] | medium | patch, fixed | compiled once; every rule has a planted example it flags |
| 7 | Variants pass: fail/failure, scored, `%arg`/`%@`/word amounts, seconds/weeks [BH, EC] | medium | patch, fixed | rules widened, planted cases, near misses still pass |
| 8 | `Copy.string` with no args returns raw `%lld` text [EC] | low | patch, fixed | returns the visible `[key]`; tested |
| 9 | `SWIFT_EMIT_LOC_STRINGS: NO` not guarded [VG] | low | patch, fixed | rule in `ios-project.test.sh` with a planted negative |
| 10 | README has no entry example or tone-trip guidance [BH] | low | patch, fixed | plain and plural JSON examples; reword, never weaken the rule |
| 11 | `App/`, `Services/` (reminder text) and Info.plist strings are outside the copy checks [BH] | medium | defer #226 | `App/RootView` holds a placeholder literal until Story 26.6; no service or usage string exists yet |
| 12 | Too few args for the specifiers makes `String(format:)` read garbage [BH, EC] | low | reject | a call-site developer error, caught when the view is tested; a full specifier/arg-count guard with substitutions adds real complexity |
| 13 | `cover.keep` uses `%#@pages@`/`%#@items@` substitutions, not `%1$lld`/`%2$lld` [BH, EC] | false | reject | substitutions with `argNum` 1 and 2 are the catalog's positional form for plural arguments; the order cannot swap in translation |
| 14 | "only … left" window of 40 characters misses long sentences or flags a benign one [EC] | low | reject | a false hit fails loudly and the sentence is reworded; no catalog value is near the limit |
| 15 | CRLF sources and `//` inside a string literal confuse the scan [VG, BH, EC] | low | reject | repo files are LF; a missed violation only; same verdict as Story 26.2 row 17/19 |
| 16 | No translator comments on short keys [BH] | low | reject | the intent excludes translation now; comments belong with the first translation |
| 17 | `Copy.string` hard-wired to `Bundle.main` [BH] | false | reject | one app target; tests are hosted in the app, and `CatalogTests` passes through it |
| 18 | `Tone` ships in the app binary [BH] | low | reject | placed in `Shared` by the spec; a few hundred bytes |
| 19 | Spec tasks unchecked, logs empty [BH] | false | reject | completed at story finish |

## Design Notes

- In SwiftUI, `Text("…")` with a literal is already a localisation key. The scan therefore checks that the literal *is* a catalog key, rather than banning literals outright.
- `Copy.string` uses `Bundle.localizedString(forKey:value:table:)` with `value: "[key]"`, so a missing key is visible in the UI. Plurals resolve through `String(format:locale:arguments:)` on the localised format.

## Verification

**Commands:**
- From `ios/`: `rm -rf ../build/test-reports/LittleSteps.xcresult && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO`. Expected: TEST SUCCEEDED, with no Swift warnings.
- The same command with `-scheme LittleStepsTour`. Expected: TEST SUCCEEDED.
- `deploy/tests/ios-project.test.sh` and `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*`. Expected: they pass, and shellcheck is clean.
