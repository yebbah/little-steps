# Security report: Story 26.2, Design tokens, type and Domain tints in SwiftUI

| | |
|---|---|
| Story | 26.2, issue #204 |
| Branch | feature/epic-26-issue-204-design-tokens-type-domain-tints |
| Commit scanned | staged tree before the story commit (base 4b1eb4b); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story adds visual tokens, a text-matching rule and one stored preference (the appearance choice). It handles no caregiver data, adds no package, permission or network use, and logs nothing new. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Any secret found blocks the story.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID check (`deploy/tests/ios-project.test.sh`) | PASS (15 checks) |

A search of the changed files for absolute local paths, the maintainer's contact details and team IDs found none.

## 3. Third-party packages

None. Icons are the system's SF Symbols, and the font is the system font. No font or image is bundled.

## 4. Platform permissions and entitlements

None added.

## 5. Supply chain

No change. No new tool or download, in CI or locally.

## 6. Secrets and data handling

- The only stored value is the appearance choice (`system`, `light` or `dark`) in `UserDefaults`. It is not personal data, and an unknown stored value falls back to `system`.
- `Theme.domainFamily(for:)` reads Domain text in memory only, with no logging. Its regexes are compiled from the fixed keyword list only, never from user input.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (ios/README.md) | `ThemeTokenTests`, `DomainTintTests` and `ThemeUsageTests` passed |
| New negative tests | same | planted literal and shadow cases, Domain near misses and DESIGN.md drift checks passed; a wrong colour planted by hand was caught |
| Non-regression suite | `xcodebuild test`; tour scheme; `deploy/tests/ios-project.test.sh` | 37 unit passed, 0 failed; tour 1 passed; 15 shell checks passed |

## 8. Review findings with security impact

Three independent reviewer subagents (blind, edge cases, verification gaps) ran in parallel. Their findings are in the story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-2-design-tokens-type-and-domain-tints-in-swiftui.md). None has security impact. The accessibility findings were handled as follows:

- Text case is now forced off for theme fonts (row 1).
- The Domain icon is recorded as decorative (row 25).
- Bold Text support is deferred to #224 (row 14).

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| Appearance at the root not tested on screen (#224) | The override could silently do nothing | Story 26.6 |
| Bold Text with theme fonts unverified (#224) | Bold Text users might get no heavier text | Story 26.6 |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
