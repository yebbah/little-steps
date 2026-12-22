# Security report: Story 26.1, The iPhone project, CI, and the web stack removed

| | |
|---|---|
| Story | 26.1, issue #203 |
| Branch | feature/epic-26-issue-203-iphone-project-ci-web-stack-removed |
| Commit scanned | staged tree before the story commit (base 417dd3c); CI scans the pull request head |
| Date | 2026-12-22 |
| Verdict | PASS |

## 1. Summary

The story removes the whole web stack and with it every container image, Maven and npm dependency, and the vulnerability exceptions that went with them. What is left to protect is the repository itself: the secret scan now runs on its own, a new check stops a signing team ID from being committed, the app declares no third-party packages, and the new CI tool (XcodeGen) is pinned by checksum. Verdict: PASS.

## 2. Scan result

Tool: gitleaks 8.30.1 (from `build/security/summary.txt`). Rule: any secret found blocks.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | PASS |
| Secret scan, whole history (gitleaks, as CI) | PASS |
| Team ID check (`deploy/tests/ios-project.test.sh`) | PASS (15 checks) |

A search of the changed files for absolute local paths, the maintainer's contact details and team IDs found none (the only hit is a test pattern that forbids local paths).

## 3. Third-party packages

None. `ios/project.yml` declares no Swift packages, and `ios-project.test.sh` fails if one appears.

## 4. Platform permissions and entitlements

None. The generated Info.plist has only the display name, portrait orientation and an empty launch screen; no usage strings, entitlements or capabilities.

## 5. Supply chain

- XcodeGen 2.48.0 is downloaded in CI from its GitHub release and checked against SHA-256 `620c9f0dc10849f94728ab5df52d225ebab8187439dd6fee1925e59e80dff892`, which equals the digest GitHub publishes for the asset. `ci-workflow.test.sh` fails if the checksum check is removed or XcodeGen is installed unpinned.
- gitleaks stays pinned with per-platform checksums; Grype and Syft are no longer downloaded.
- The CI job uses the existing pinned `actions/checkout` SHA (`check-actions.sh` PASS, 3 references).
- CI never signs: `CODE_SIGNING_ALLOWED=NO`, and no team ID or Apple secret is used.

## 6. Secrets and data handling

- The app stores nothing yet (empty schema). `-inMemoryStore` is compiled only into Debug builds; a Release build was compiled and contains no launch-argument names.
- Logging: `Log` categories with private-by-default values. `CaregiverText` and `AIText` print as `[redacted]` in interpolation, `description`, `debugDescription` and `dump` (tested). Review finding 2 removed a `.public` on a store error.
- `DEVELOPMENT_TEAM` comes from the environment; committed only as `"${DEVELOPMENT_TEAM}"`.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | `xcodebuild test` (ios/README.md); `deploy/tests/ios-project.test.sh` | 7 unit, 1 tour, 5 shell passed |
| New negative tests | same | 4 unit, 10 planted shell cases passed |
| Non-regression suite | `xcodebuild test`; `deploy/release-notes.sh shell-tests` | 15 unit passed, 0 failed; 183 shell checks passed, 0 failed |

## 8. Review findings with security impact

The blind, edge-case and verification-gap lenses were run in sequence by the build session, not by independent reviewer subagents (a deviation from CONTRIBUTING step 1, recorded in the story spec's [Review Triage Log](../../.specs/implementation-artifacts/spec-26-1-the-iphone-project-ci-and-the-web-stack-removed.md)). Security-relevant rows, all `patch, fixed`:

- 2: a store-open error was logged as public; now private (AD-16).
- 3: the team ID check missed XcodeGen's `DevelopmentTeam` attribute; now caught, with a planted case.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| Review pass not independent | A reviewer without the author's context might find more | Maintainer can ask for an independent pass; otherwise accepted |
| Hosted `xcode-27` image changes | A runner image update could drop the iOS 27 runtime or `jq` | CI fails loudly with the list of simulators; accepted |
| Backup files unencrypted (spine AD-14) | Not reachable yet; no backup exists | Epic 17 |

## 10. Sign-off

Build session, 2026-12-22. Merge once all three CI jobs are green on the pull request.
