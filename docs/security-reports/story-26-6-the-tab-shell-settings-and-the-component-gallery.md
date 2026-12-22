# Security report: Story 26.6, The tab shell, Settings and the component gallery

| | |
|---|---|
| Story | 26.6, issue #208 |
| Branch | feature/epic-26-issue-208-tab-shell-settings-gallery |
| Commit scanned | staged tree before the story commit (base 856a3a2); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story adds the app's navigation, a Settings screen that stores the appearance choice, and a Debug-only gallery with a test probe. The main risk is development code reaching a Release build. A shell rule guards against it (every gallery file is wholly inside `#if DEBUG`), and so does the Debug-only launch-argument rule. A Release binary was built and searched, with no hits. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Any secret found blocks the story.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID and Debug-only checks (`deploy/tests/ios-project.test.sh`) | PASS (29 checks) |
| Release binary `strings` for `gallery.`, `-screen`, `-inMemoryStore`, `appearance-probe` | 0 hits |

A search of the changed files found no absolute local paths, maintainer contact details or team IDs.

## 3. Third-party packages

None.

## 4. Platform permissions and entitlements

None added.

## 5. Supply chain

No change.

## 6. Secrets and data handling

- The appearance choice (`system`, `light` or `dark`) is stored in `UserDefaults`. It is not personal data.
- The gallery uses invented sample text only. It holds no family or child data and is compiled only into Debug builds.
- The `appearance-probe` element reveals only the resolved colour scheme, and only in Debug.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (both schemes) | `ShellTests` passed; tour 4 tests passed |
| New negative tests | same; `ios-project.test.sh` | early confirm and Cancel never confirm; planted gallery-guard and `App/` literal cases caught |
| Non-regression suite | `xcodebuild test`; tour; Release build; `deploy/release-notes.sh shell-tests` | 130 unit passed, 0 failed; tour passed; Release build clean; 137 shell checks passed |

## 8. Review findings with security impact

Three independent reviewer subagents (blind, edge cases and verification gaps) ran in parallel. All findings are in the story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-6-the-tab-shell-settings-and-the-component-gallery.md). One row has security impact:

- Row 11 (fixed): the gallery guard passed when the folder was missing, and it accepted `#else` release code. Both cases now fail, with planted cases.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| The tour does not run in CI (#232) | A shell or Settings regression could merge green | Decision by 2027-02-04 |
| VoiceOver-only behaviours (#233) | Status line clearing and the Stepper adjust action are unverified with VoiceOver | Epic 24 pass |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
