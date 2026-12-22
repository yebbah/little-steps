# Security report: Story 26.5, Surfaces, feedback and labels

| | |
|---|---|
| Story | 26.5, issue #207 |
| Branch | feature/epic-26-issue-207-surfaces-feedback-labels |
| Commit scanned | staged tree before the story commit (base 0f9b792); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story adds shared SwiftUI surfaces. They store, log and send nothing, and add no package or permission. The one safety-relevant piece is the Destructive confirm, which guards destructive actions such as "Delete everything". Its rules are tested, and the on-device check is tracked in #230. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Any secret found blocks the story.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID check (`deploy/tests/ios-project.test.sh`) | PASS (19 checks) |

A search of the changed files found no absolute local paths, maintainer contact details or team IDs.

## 3. Third-party packages

None.

## 4. Platform permissions and entitlements

None added.

## 5. Supply chain

No change.

## 6. Secrets and data handling

- **Destructive confirm:**
  - The typed variant confirms only when the trimmed text equals "DELETE" exactly. A near miss fails safe and deletes nothing.
  - The confirm closure runs at most once per presentation, so a double tap cannot run a destructive action twice.
  - Cancel calls nothing.
- **Status line and banner text:** this comes from the catalog, with values supplied by the caller. It is shown and announced on the device only, never logged.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (ios/README.md) | `SurfacesTests` and `SurfaceSizeTests` passed |
| New negative tests | same | near-miss typed words, early presses, a second confirm and empty banner text all handled |
| Non-regression suite | `xcodebuild test`; tour scheme; `ios-project.test.sh` | 119 unit passed, 0 failed; tour passed; 19 shell checks passed |

## 8. Review findings with security impact

Three independent reviewer subagents ran in parallel: blind, edge cases and verification gaps. Their findings are in the story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-5-surfaces-feedback-and-labels.md).

Security-relevant rows:
- Row 5 (fixed): a double tap could run `onConfirm` twice.
- Row 12 (deferred, #230): the confirm's view-level wiring is unchecked on a device.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| Typed confirm wiring unchecked at view level (#230) | A regression in the view could bypass the typed check | Story 26.6 tour, before any screen uses it for real data (Epic 17) |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
