# Changelog: Story 26.3, String Catalog and tone check

| | |
|---|---|
| Story | 26.3, issue #205 |
| Epic | 26, iPhone foundation |
| Branch | feature/epic-26-issue-205-string-catalog-tone-check |
| Commits | squash-merged; see the pull request |
| Date | 2026-12-22 |
| Security report | [story-26-3-string-catalog-and-tone-check.md](../security-reports/story-26-3-string-catalog-and-tone-check.md) |

## Summary

Every sentence the iPhone app shows now lives in one String Catalog, and a tone check keeps it warm.

- **Catalog:** it carries the Epic 2 copy, without the web-only keys, and adds the new iPhone copy for first launch, cover review, backup, delete everything and Apple Intelligence.
- **Tone check:** it fails on streaks, scores, failure words, "missed", exclamation marks and countdowns.
- **Literal check:** a source scan fails when feature or shared code shows text that is not a catalog key.

## Added

- **`ios/LittleSteps/Resources/Localizable.xcstrings`:** 94 English keys. 78 are carried from the Epic 2 catalog, with two reworded for the iPhone: `consent.notGiven` and `error.cameraDenied`. 16 are new from EXPERIENCE (2026-12-22). Keys with a count use plural variations.
- **`Copy.string(_:_:)`:** reads and formats a catalog sentence. An unknown or empty key, or a missing value, shows as a visible `[key]`.
- **`Tone.bannedPhrases(in:)`:** the tone check. It covers the Epic 2 list plus streaks, score and failure words, `!` and countdowns.
- **Tests:**
  - `CatalogTests`: the exact key set and carried text, the added copy, the plural forms, the format specifiers, and the tone check over every value and assembled plural sentence.
  - `ToneTests`: the ported Epic 2 cases, the new rules and the near misses.
  - `CopyUsageTests`: the literal scan over text-showing views, modifiers and wrappers, with a planted violation for each.
- **`ios/LittleSteps/Resources/README.md`:** how to add copy, with example entries.

## Changed

- `ios/project.yml`: `SWIFT_EMIT_LOC_STRINGS: NO` on the app target, so builds never write to the catalog. `deploy/tests/ios-project.test.sh` checks it.
- `docs/CONTRIBUTING.md` gains a short Copy section that links to the Resources README. `ios/README.md` and `ios/LittleSteps/Shared/README.md` link to it too. The root `README.md` was reviewed and needs no change.

## Fixed

- None.

## Removed or deprecated

- None. Web-only keys were not carried: sign-in, invites, sync, offline, install, security notices and shared-Family deletion.

## Security

Secret scan PASS on the staged change and the whole history. No packages, permissions or stored data. Details in the [security report](../security-reports/story-26-3-string-catalog-and-tone-check.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | New copy goes into the catalog first; views use catalog keys | `ios/LittleSteps/Resources/README.md` (new); linked from CONTRIBUTING and `ios/README.md` |
| Release | None | None |
| Deployment | None | None |
| CI | None; new tests run in the existing jobs | None |

## After you pull

1. `cd ios && xcodegen generate`.

## Tests

- **New positive tests:**
  - the catalog key set, carried and added text, plurals and specifiers;
  - `Copy.string` lookup, formatting, plurals and unknown keys;
  - the tone check over the whole catalog;
  - the real source tree passes the literal scan;
  - the project sets `SWIFT_EMIT_LOC_STRINGS: NO`.
- **New negative tests:**
  - every ported and new tone rule flags a planted phrase, and near misses pass;
  - one planted literal per scanned head, plus a raw string, concatenation, a ternary, `Text(verbatim:)`, interpolation and a non-key `Copy.string` argument;
  - three planted project settings;
  - by hand, a banned phrase planted in the catalog failed the tone test and was named.
- **Non-regression:**
  - 71 unit tests passed (`xcodebuild test`, iPhone 18 Pro, iOS 27.2), and the tour passed;
  - `ios-project.test.sh` 19 passed;
  - shellcheck clean.

## Deferred and known issues

- #226: extend the copy checks to `App/`, `Services/` and Info.plist strings, starting with Story 26.6. Target 2027-02-04.
