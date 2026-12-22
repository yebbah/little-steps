# Changelog: CI runs the iOS job once per pull request

| | |
|---|---|
| Issue | #238 |
| Kind | ci |
| Origin | iOS jobs cancelled after 15 minutes in the runner queue on PRs #234 and #237, on `main` and on the `epic-26` tag push |
| Branch | ci/issue-238-ios-once-per-pr |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-issue-238-ios-once-per-pr.md](../security-reports/change-issue-238-ios-once-per-pr.md) |

## Summary

Every pull request ran the iOS job twice (for the push and for the pull request), and a tag push ran it too. Hosted macOS runners are scarce, and five iOS jobs sat in the queue with no runner until they were cancelled, which blocked merges until a manual rerun. The iOS job now runs on pull requests and on `main` only. Checks and the secret scan still run on every push.

## Added

- A `ci-workflow` test that the iOS job has the pull-request-or-main condition.

## Changed

- `.github/workflows/ci.yml`: the `ios` job has `if: github.event_name == 'pull_request' || github.ref == 'refs/heads/main'`.
- `docs/CONTRIBUTING.md` (Continuous integration), the README CI table and the `docs/workflow.md` diagram say so.

## Fixed

- Duplicate iOS runs per pull request, and an iOS run for every tag push.

## Removed or deprecated

None.

## Security

No permission, secret or action change. See [the security report](../security-reports/change-issue-238-ios-once-per-pr.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | None | None |
| Development | A branch pushed without a pull request gets Checks and the secret scan, not the iOS tests; run them locally or open the pull request | Continuous integration |
| Release | Tag pushes no longer run the iOS job | Continuous integration |
| Deployment | None | None |
| CI | One iOS run per pull request; `main` still runs it after every merge | Continuous integration |

## After you pull

Nothing to do.

## Tests

`deploy/tests/ci-workflow.test.sh`: 33 passed (one new). `deploy/check-actions.sh` and shellcheck unchanged.

## Deferred and known issues

None. If jobs still queue past their limit, the next step is a nightly-only iOS run on branches; not needed yet.
