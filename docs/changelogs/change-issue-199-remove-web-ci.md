# Changelog: remove the web CI jobs; secret scan on commit

| | |
|---|---|
| Issue | #199 (part of Epic 26 #194, pulled forward from Story 26.1) |
| Kind | ci |
| Origin | Maintainer decision, 2026-12-22: every pull request was red on the retired web stack |
| Branch | ci/issue-199-remove-web-ci |
| Commits | the hash is in the pull request |
| Date | 2026-12-22 |
| Security report | [change-issue-199-remove-web-ci.md](../security-reports/change-issue-199-remove-web-ci.md) |

## Summary

CI now runs only the checks that outlive the web stack: action pinning, shellcheck, the records check and the secret scan. The pre-commit hook runs the secret scan on the staged change instead of the full scan. This follows the new SPEC supply-chain constraint and spine AD-20 (PR #198).

## Added

None.

## Changed

- `.github/workflows/ci.yml`: two jobs, "Checks (action pinning, shellcheck, records)" and "Secret scan (commit history)".
- `.githooks/pre-commit`: runs `deploy/security-scan.sh secrets`.
- `deploy/tests/ci-workflow.test.sh`: guards the new shape, and fails if a web job or the nightly workflow comes back, or the secret scan goes.
- CONTRIBUTING (Continuous integration, Security gate, scan cadence, non-story records), the README CI section, `docs/workflow.md` §5, `security/README.md` and `docs/a11y-passes.md`.

## Fixed

None.

## Removed or deprecated

- CI jobs: Backend, Frontend, Frontend: accessibility, the `images.yaml` digest check, and the backend and frontend dependency scans. The tests of the web deploy scripts (`check-images`, `realm`, `dev-scripts`, `check-urls`) no longer run in CI.
- `.github/workflows/nightly-e2e.yml`.
- The `DHI_USERNAME` and `DHI_TOKEN` secrets are no longer used and can be deleted.

## Security

The commit and CI gate is now the secret scan only. The web stack's dependency and image findings are no longer checked; that code is not deployed and leaves `main` in Story 26.1. See [the security report](../security-reports/change-issue-199-remove-web-ci.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | reviewed, no change | — |
| Development | the hook runs the secret scan only | Continuous integration |
| Release | the image and dependency scans are no longer in the release checklist | Release |
| Deployment | reviewed, no change | — |

## After you pull

- Branch protection must require the new job names ("Checks (action pinning, shellcheck, records)" and "Secret scan (commit history)") instead of the five old ones.
- Optional: delete the `DHI_USERNAME` and `DHI_TOKEN` repository secrets.

## Tests

- `deploy/tests/ci-workflow.test.sh`: 18 passed, including the negative case (a workflow without the secret scan fails).
- `deploy/tests/check-actions.test.sh`: 17 passed. `deploy/tests/check-records.test.sh`: 11 passed. `shellcheck` clean.
- `deploy/security-scan.sh secrets` on the staged change: pass.

## Deferred and known issues

- `backend/`, `frontend/` and `deploy/` stay on `main` without CI until Story 26.1 removes them.
