# Security report: Story 26.4, Core controls with VoiceOver semantics

| | |
|---|---|
| Story | 26.4, issue #206 |
| Branch | feature/epic-26-issue-206-core-controls-voiceover |
| Commit scanned | staged tree before the story commit (base 26918fb); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story adds reusable SwiftUI controls. They store, log and send nothing, and add no package or permission. The text field holds what the caregiver types only in the caller's binding. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Any secret found blocks the story.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID check (`deploy/tests/ios-project.test.sh`) | PASS (19 checks) |

A search of the changed files for absolute local paths, the maintainer's contact details and team IDs found none.

## 3. Third-party packages

None.

## 4. Platform permissions and entitlements

None added.

## 5. Supply chain

No change.

## 6. Secrets and data handling

- **VoiceOver announcements:** the paired-Stepper message and text-field errors are announced. They are catalog text, not caregiver input.
- **Toggle labels:** these include a subject (an Activity or tip name) supplied by the caller. They are shown and spoken only on the device, never logged.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (ios/README.md) | `ControlsTests` and `ControlSizeTests` passed |
| New negative tests | same | limits, refused changes, out-of-range steps and a planted animation all caught |
| Non-regression suite | `xcodebuild test`; tour scheme; `ios-project.test.sh` | 100 unit passed, 0 failed; tour passed; 19 shell checks passed |

## 8. Review findings with security impact

Three independent reviewer subagents (blind, edge cases, verification gaps) ran in parallel. Their findings are in the story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-4-core-controls-with-voiceover-semantics.md). None has security impact. The accessibility findings were fixed, apart from the on-device pass, which is deferred to #228.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| VoiceOver announcements unchecked on a device (#228) | A trait or state could be announced wrongly | Story 26.6 |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
