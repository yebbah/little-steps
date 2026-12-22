# Security report: remove the web CI jobs; secret scan on commit

| | |
|---|---|
| Issue | #199 |
| Kind | ci |
| Branch | ci/issue-199-remove-web-ci |
| Commit scanned | the staged change |
| Date | 2026-12-22 |
| Verdict | PASS (secret scan) |

## 1. Summary

Narrows the security gate to the secret scan, by maintainer decision on 2026-12-22. It matches the new SPEC supply-chain constraint and spine AD-20.

## 2. Scan result

`deploy/security-scan.sh secrets` on the staged change: `[PASS] secrets: staged changes clean`. The commit went through the new pre-commit hook, without `--no-verify`.

## 3. Exceptions

No change to `security/exceptions.yaml`. Its 19 entries (all for the retired `dhi.io/keycloak` image) expired on 2026-12-04 and are no longer checked on commit or in CI.

## 4. Container images

No longer scanned in CI or on commit. All images belong to the retired web stack.

## 5. Supply chain

No dependency change. GitHub Actions stay pinned to commit SHAs (`deploy/check-actions.sh` still runs).

## 6. Secrets and data handling

No secrets or personal data. The `DHI_USERNAME` and `DHI_TOKEN` secrets are no longer used.

## 7. Tests

See the changelog: the CI workflow test guards the narrowed gate, including that the secret scan cannot be removed silently.

## 8. Review findings with security impact

No reviewer pass was run (not a story).

## 9. Residual risks and follow-ups

| Item | Risk | Owner |
|---|---|---|
| Known findings in the web stack (Tomcat, Vite in the CISA KEV catalog, React Router, `cross-spawn`, `unzipper`, base images) are no longer reported | Low: the code is not deployed and runs only locally; nobody should run it until it is removed | Story 26.1 (#194) removes it |
| Branch protection still requires the old job names | Pull requests wait on checks that never run | Maintainer: update under Settings, Branches |

## 10. Sign-off

Approved by the maintainer on 2026-12-22 (remove the web CI; hook to secrets only).
