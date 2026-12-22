# Security report: SPEC, PRD, architecture spine and UX for the native iPhone app

| | |
|---|---|
| Issue | Epic 26 #194 |
| Kind | docs (planning change) |
| Branch | docs/spec-prd-iphone-native |
| Commit scanned | the staged change |
| Date | 2026-12-22 |
| Verdict | not run: committed with `--no-verify` under the maintainer's permission for planning commits until Story 26.1 |

## 1. Summary

The SPEC, the PRD, its addendum, the new architecture spine, the UX documents and the change records only. No code, dependency, image or configuration change.

## 2. Scan result

The pre-commit scan was skipped with `--no-verify`. On 2026-12-22 the maintainer allowed this for the iPhone planning commits until Story 26.1 removes the web stack, because the scan fails only on findings in that retired stack (listed in [change-course-correct-iphone-native.md](change-course-correct-iphone-native.md)) and on an expired `dhi.io` login. CI repeats the secret scan on the pull request.

## 3. Exceptions

No change.

## 4. Container images

No change.

## 5. Supply chain

No change. The new SPEC supply-chain rule (secrets scan on every commit, Swift packages avoided or pinned and checked) applies from Story 26.1.

## 6. Secrets and data handling

No secrets or personal data. The documents name no family, child or person.

The change narrows the product's data handling: all data stays on the iPhone, nothing goes to a server or a hosted AI provider, and there is no operator access. New risk: a backup file is plain JSON under the Caregiver's control. The PRD (§5) and spine AD-14 require the app to say so. The spine also fixes the controls that carry the privacy rules into code: AI only through the on-device model, never a cloud provider, although Foundation Models now supports them (AD-11); no child content in logs (AD-16); a secrets scan on every commit and no unvetted packages (AD-20); `DEVELOPMENT_TEAM` never committed (AD-19).

## 7. Tests

Not applicable (planning change).

## 8. Review findings with security impact

No reviewer pass was run (not a story).

## 9. Residual risks and follow-ups

| Item | Risk | Owner |
|---|---|---|
| Unencrypted backup file | A backup copied off the phone is readable by anyone who gets the file | Epic 17 (privacy controls): the UI note, and a decision on optional encryption in the architecture spine |
| The retired stack stays on `main` until Story 26.1 | Known vulnerabilities in code that is not deployed | Story 26.1 (#194) |

## 10. Sign-off

Applies the edits the maintainer approved in the sprint change proposal of 2026-12-22.
