# Security report: Story 26.3, String Catalog and tone check

| | |
|---|---|
| Story | 26.3, issue #205 |
| Branch | feature/epic-26-issue-205-string-catalog-tone-check |
| Commit scanned | staged tree before the story commit (base 69c40e7); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story adds static English copy, a lookup helper and test-time checks. It stores and logs nothing, and it adds no package, permission or network use. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Any secret found blocks the merge.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID check (`deploy/tests/ios-project.test.sh`) | PASS (19 checks) |

A search of the changed files found no absolute local paths, maintainer contact details or team IDs. The catalog names no person, family or child: placeholders stand for names.

## 3. Third-party packages

None.

## 4. Platform permissions and entitlements

None added. The camera copy (`error.cameraDenied`) is text only. The usage description arrives with the import story, and #226 tracks cataloguing it.

## 5. Supply chain

No change.

## 6. Secrets and data handling

- `Copy.string` formats caller values into catalog text in memory only and logs nothing. A key with a missing value shows `[key]` instead of raw format text. Too few arguments for a format is a developer error, caught when the view is tested (review row 12).
- The privacy copy says what the app does: data stays on this iPhone, backups are not encrypted and stay under the caregiver's control, and delete everything cannot be undone.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (ios/README.md); `deploy/tests/ios-project.test.sh` | `CatalogTests`, `ToneTests`, `CopyUsageTests` passed; new project rule passed |
| New negative tests | same | planted tone phrases, view literals and project settings caught; one banned phrase planted by hand in the catalog was caught |
| Non-regression suite | `xcodebuild test`; tour scheme; `ios-project.test.sh` | 71 unit passed, 0 failed; tour passed; 19 shell checks passed |

## 8. Review findings with security impact

Three independent reviewer subagents (blind, edge cases, verification gaps) ran in parallel. The story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-3-string-catalog-and-tone-check.md) records every finding. None has security impact. Row 8 (raw format text shown when a value is missing) was fixed.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| Copy outside `Features/` and `Shared/` (#226) | A notification or Info.plist string could skip the catalog and the tone check | Story 26.6 and the first reminder, backup or import story |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
