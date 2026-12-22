# Security report: sprint change to a native iPhone app

| | |
|---|---|
| Issue | Epics #194, #195, #196 |
| Kind | docs (planning change) |
| Branch | docs/course-correct-iphone-native |
| Commit scanned | the staged change on `main` at the branch point |
| Date | 2026-12-22 |
| Verdict | FAIL on findings already on `main`, none from this change |

## 1. Summary

Planning documents, the sprint status and the deferred index only. No code, dependency, image or configuration change.

## 2. Scan result

`deploy/security-scan.sh` on 2026-12-22: `RESULT: FAIL`. Secrets: clean. The failures are the same as in the Story 25.5 report: Tomcat 11.0.27 in the backend, Vite (CISA KEV), React Router, `cross-spawn` and `unzipper` in the frontend, the Mailpit image, five `dhi.io` images that cannot be pulled (expired login), and eight Keycloak exceptions that expired on 2026-12-04. All of them belong to the web and Java stack that this change retires. Story 26.1 removes that code from `main`, and the scan then has no backend, frontend or images left to fail on. Container images are scanned by the pre-commit hook, not in CI.

## 3. Exceptions

No change.

## 4. Container images

No change. All are retired by this change and removed in Story 26.1.

## 5. Supply chain

No change.

## 6. Secrets and data handling

No secrets or personal data. The proposal names no family, child or person.

## 7. Tests

Not applicable (planning change).

## 8. Review findings with security impact

No reviewer pass was run (not a story).

## 9. Residual risks and follow-ups

| Item | Risk | Owner |
|---|---|---|
| The retired stack stays on `main` until Story 26.1 | Known vulnerabilities in code that is not deployed and runs only locally | Story 26.1 (Epic 26, #194) |

## 10. Sign-off

Approved by the maintainer as part of the sprint change proposal, 2026-12-22.
