# Security report: Story {N.M}, {story title}

<!--
One report per story, from this template, in docs/security-reports/story-{N}-{M}-{slug}.md.
Fill every section; write "None" or "Not applicable (reason)" rather than deleting one.
Take the result from build/security/summary.txt (deploy/security-scan.sh secrets), not from memory.
The repository is public: no personal data, no absolute local paths, no secret values.
Epic release notes (docs/release-notes/) link to the reports of their stories.
-->

| | |
|---|---|
| Story | {N.M}, issue #{issue} |
| Branch | {branch} |
| Commit scanned | {full commit hash} |
| Date | {YYYY-MM-DD} |
| Verdict | {PASS / PASS WITH WARNINGS / FAIL} |

## 1. Summary

{Two or three sentences: what the story changed from a security point of view, and the verdict.}

## 2. Scan result

Tool: gitleaks {x} (from build/security/summary.txt). Rule: any secret found blocks.

| Check | Result |
|---|---|
| Secret scan, staged change (gitleaks) | {PASS/FAIL} |
| Team ID check (`deploy/tests/ios-project.test.sh`) | {PASS/FAIL} |

## 3. Third-party packages

{Swift packages this story adds, each with its review record: purpose, licence, maintainers, exact pinned version. "None" if `ios/project.yml` still declares no packages.}

## 4. Platform permissions and entitlements

{Info.plist usage strings, entitlements or capabilities this story adds (notifications, iCloud, file access), and why. "None" if no change.}

## 5. Supply chain

{Tools and actions this story added or changed: how each is pinned and verified (version, checksum, commit SHA). "None" if no change.}

## 6. Secrets and data handling

{Anything this story logs, stores, backs up or shares that could carry child data, and how it is kept private (CaregiverText, AIText, private log values, on-device only). "No change" if nothing.}

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| New positive tests | {command} | {n passed} |
| New negative tests | {command} | {n passed} |
| Non-regression suite | {command} | {n passed, 0 failed} |

## 8. Review findings with security impact

{Findings from the reviewer pass that touched security, each with its verdict and what was done. Link the story spec's Review Triage Log.}

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| {item} | {what could go wrong} | {story or "accepted"} |

## 10. Sign-off

{Reviewer, date, and the decision to merge or to hold.}
