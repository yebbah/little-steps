# Security report: Story 25.5, Demo seed, reset and indicator

| | |
|---|---|
| Story | 25.5 |
| Branch | feature/epic-25-issue-183-demo-seed-reset-and-indicator |
| Commit scanned | the staged Story 25.5 change on baseline c16d9c7 (the Story 25.5 spec commit) |
| Date | 2026-12-21 (first scan 2026-11-24) |
| Verdict | FAIL, committed without the scan by maintainer decision (#193) |

## 1. Summary

Adds a demo seed, a reset, a frontend label and switcher and three script options, all behind the demo flag that Story 25.1 already restricts to `local` and `test`. No dependency, image or endpoint was added. The seed adds no write path for a Caregiver, and nothing in the default production bundle or in `prod` can turn it on.

## 2. Scan result

**First scan, 2026-11-24:** `RESULT: PASS` (secrets clean; backend 178 and frontend 657 components; five images; 116 excepted findings, 126 warnings, none new for this story).

**Scan before the commit, 2026-12-21:** `RESULT: FAIL`. Secrets: clean. Nothing that fails comes from this story: no dependency or image changed here, and every finding was published after the first scan.

- **Backend:** `tomcat-embed-core` and `tomcat-embed-websocket` 11.0.27, eight CVEs with CVSS 7.3 to 9.1, fixed in 11.0.29.
- **Frontend:** `vite` 8.3.6 (CVE-2026-140097, CISA KEV, CVSS 9.8, fixed in 8.3.7); `react-router` 8.5.0 (two CVEs, fixed in 8.5.1); `cross-spawn` 7.0.6 (three CVEs, fixed in 7.1.x); `unzipper` 0.10.14 (one CVE, fixed in 0.12.5).
- **Images:** `axllent/mailpit` (busybox, ssl_client and `golang.org/x/net`, CVSS up to 8.7, all with fixes). The five `dhi.io` images could not be pulled or scanned, because the registry login has expired.
- **Exceptions:** the 8 Keycloak base-package entries expired on 2026-12-04 (#56).

**Decision.** The maintainer chose to commit Story 25.5 with the pre-commit hook skipped (`--no-verify`), instead of a bump pull request first, because a native iPhone app is planned. This goes against the rule in CONTRIBUTING ("never use `--no-verify`") and is recorded here, not hidden. Under the chosen route (a Capacitor shell), the backend and the Vite/React frontend stay, so the fixes are still needed. They are tracked in #193 (target 2027-01-20). CI will fail its scan job on this branch until #193 is done.

**Exposure.** Everything runs locally on `127.0.0.1` with invented data, and nothing is deployed. The Vite finding affects the dev server: don't expose it to other devices (Tailscale or the LAN) until #193 is done.

## 3. Exceptions

No change.

## 4. Container images

No change to any image reference (the failing images are listed in section 2 and #193). The `Dockerfile` gains the build argument `VITE_ENABLE_DEMO` (default `false`) and `compose.yaml` the variable `LS_DEMO` (default `false`).

## 5. Supply chain

No dependency added or changed, backend or frontend. The vulnerable versions in section 2 were already in `main`.

## 6. Secrets and data handling

- **The flag stays closed in `prod`.** The seed runner and every contributor carry `@DemoSeed` (profile `local` or `test`, flag on), so none is a bean in `prod`; `DemoGuard` still fails the start when the flag is on outside those profiles, and now also when a reset is asked for without the flag. `DemoStartupGuardTests` and `DemoResetTests` run this on the real application.
- **Tenancy.** The seed writes every Family-owned row under `TenantContext.open(familyId)`, through the entities, with no `JdbcTemplate`, `JdbcClient`, native SQL or `isRoot()` in main code (the existing architecture checks stay green). `DemoSeedTests` proves each seeded row is under its own Family and that no read returns the other Family's row.
- **Reset scope.** The reset deletes only the Families and Caregivers whose IDs are UUIDv5 of the demo slugs; a test proves another Family is untouched. `dev-seed.sh --reset` refuses, changing nothing, unless `LS_DEMO` is exactly `true`. It passes the database settings from `deploy/local.env` to the backend process only (not to the log), always targets `localhost`, and drops any `SPRING_DATASOURCE_*` from the shell, so a stray setting cannot point the reset at another database.
- **Seed content** is invented and generic: no real person, child, place or date of birth. The Caregiver emails use the reserved `example.invalid` domain.
- **Frontend.** The label and switcher code and copy are in a lazily imported module that a default production build does not contain (`demo-bundle.test.ts`). The switcher sends only `X-Demo-Caregiver`, which the demo resolver already validates against stored Caregivers; the stored choice is a Caregiver ID in `localStorage`, not a secret.
- **Standing risk, unchanged.** With the flag on, any caller can act as any Caregiver (Story 25.1). The app still logs `DEMO IDENTITY ON` at start, and the README repeats the warning not to expose a demo run to other devices or the internet.

## 7. Tests

| Kind | Command | Result |
|---|---|---|
| Backend | `cd backend && ./mvnw verify` | 252 tests, 0 failed, 0 skipped |
| Frontend | lint, `lint:test`, typecheck, `api:check`, `npm run test:coverage`, build | 415 tests, 0 failed; coverage 96% lines, above the 80% floor |
| End to end | `npx playwright test --project=chromium` | 97 passed, 2 skipped (they need a running backend) |
| Shell | the eight `deploy/tests/*.test.sh` in CI; `shellcheck` | all pass (`dev-seed.test.sh` 33, `dev-scripts.test.sh` 89); shellcheck clean |
| Security | `deploy/security-scan.sh` | FAIL, see section 2 |

## 8. Review findings with security impact

The independent review pass ran (blind, edge cases, verification gaps; triage log in the story spec). The rows with a security side, all fixed and tested:

- A reset asked for through a system property or `SPRING_APPLICATION_JSON` reset the data but kept serving requests. It now exits, and a failing reset exits non-zero (`DemoResetTests`).
- The `DemoGuard` refusal of a reset without the flag, and of the flag outside `local` and `test`, now has unit tests (`DemoGuardTests`).
- A stray `LS_DB_HOST` or `SPRING_DATASOURCE_*` could point `dev-seed.sh` at another database. Fixed, with shell tests.
- Two quick Caregiver switches could leave the session on an unverified Caregiver. The session now goes back to the last state the server confirmed.

## 9. Residual risks and follow-ups

| Item | Risk | Owner (story) |
|---|---|---|
| Header impersonation while the flag is on | Anyone who can reach the app can act as any demo Caregiver | Story 3.1 (replaces the demo resolver) |
| `--full --demo` builds a demo frontend into the local image | Only local images; the default build and CI carry none | None |
| Scan blocked at commit (section 2) | Known vulnerabilities in the dev server, the backend container and one dev image, local only | #193, target 2027-01-20 |

## 10. Sign-off

Committed without the scan by maintainer decision, 2026-12-21. The scan must pass again (#193) before the Epic 25 pull request merges with a green CI.
