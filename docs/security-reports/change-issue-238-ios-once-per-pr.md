# Security report: CI runs the iOS job once per pull request

| | |
|---|---|
| Issue | #238 |
| Kind | ci |
| Branch | ci/issue-238-ios-once-per-pr |
| Commit scanned | the staged change |
| Date | 2026-12-22 |
| Verdict | PASS (secret scan) |

## 1. Summary

A job-level `if:` on the iOS job, plus docs. No new action, permission or secret.

## 2. Scan result

`deploy/security-scan.sh secrets` (pre-commit hook): pass.

## 3. Exceptions

No change.

## 4. Container images

None.

## 5. Supply chain

No change. Actions stay pinned to commit SHAs (`deploy/check-actions.sh`).

## 6. Secrets and data handling

None involved. Permissions stay `contents: read`.

## 7. Tests

`ci-workflow.test.sh` asserts the condition.

## 8. Review findings with security impact

No reviewer pass was run (not a story).

## 9. Residual risks and follow-ups

The iOS tests no longer run on a branch push without a pull request. Nothing merges to `main` without a pull request, so every merged change is still tested before and after the merge.

## 10. Sign-off

2026-12-22.
