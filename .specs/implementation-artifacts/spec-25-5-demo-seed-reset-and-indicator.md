---
title: 'Story 25.5: Demo seed, reset and indicator'
type: 'feature'
created: '2026-11-24'
status: 'in-progress'
baseline_commit: '29d9128e2c1eadbb12f0e7c0049e51afc1e487c1'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-25-demo-family-foundations.md'
  - '{project-root}/.specs/implementation-artifacts/epic-25-context.md'
  - '{project-root}/.specs/implementation-artifacts/spec-25-1-demo-identity-and-the-tenant-resolver.md'
  - '{project-root}/.specs/implementation-artifacts/spec-25-2-device-data-layer.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** The demo identity (Story 25.1) has no data to act on, nothing tells you the data is demo data, and there is no way to switch Caregiver or reset. The core loop cannot be tried until a believable Family exists.

**Approach:** An idempotent demo seed, written through the entities under each Family's own tenant. A reset command and `dev-up.sh --demo`. In the app, a persistent "Demo data" label and a Caregiver switcher in Settings. The story also closes Epic 25.

## Boundaries & Constraints

**Always:**
- Seed (when the demo flag is on in `local` or `test`, at app start, skippable with `littlesteps.demo.seed=false`): IDs are UUIDv5 from stable slugs (add `Uuids.named(slug)` to `shared`). Two Caregivers with fixed `sub` (`demo-a`, `demo-b`) in Family A; a second Family B with one Caregiver (`demo-c`), a Child Profile and one Goal, for isolation. Family A: a timezone, a Child Profile with a nickname and two sensitivities (one "avoid"), the six default Prompt Levels, two Care Team Members with different Status Vocabularies, a current Goal Period (long enough to stay current for a year) with at least three Goals across different Domains (one structured with a trials Criterion, one narrative, one parent-proposed), two Strategies, one Restriction with an avoid term. All content is invented and generic: no real people, children, places or dates of birth.
- Each part is seeded by the module that owns its tables, through a `shared` interface that `family` runs per Family inside `TenantContext.open(familyId)`; ID references between modules are the same slugs, so no new module edge. No `JdbcTemplate`, `JdbcClient`, native SQL or `isRoot()` in main code. Running the seed twice changes nothing (insert only what is absent).
- Reset: with `littlesteps.demo.reset=true` the app deletes the seeded Families (the database cascade removes their rows) and Caregivers, seeds again, and exits without starting a web server. `deploy/dev-seed.sh --reset` runs that through the backend (`./mvnw spring-boot:run`, profile `local`, database settings from `deploy/local.env`) and refuses, changing nothing, unless the demo flag is on (`LS_DEMO=true` in the environment or `local.env`).
- `deploy/dev-up.sh --full --demo` starts the stack with `LS_DEMO=true` for the app and builds the image with the demo frontend; `--demo` without `--full` changes nothing and prints the one setting to add for an IDE run. `deploy/compose.yaml` passes `LS_DEMO` (default false). New or changed scripts are covered by shell tests wired into CI (and `ci-workflow.test.sh`), and pass `shellcheck`.
- Frontend: build flag `VITE_ENABLE_DEMO` (default off in every mode; on in dev and test modes through `.env` files; `Dockerfile` build argument for `--full --demo`). The label and the switcher live in a lazily imported module reached only behind that flag, so a default production build contains none of their code or copy. They show only when `GET /api/v1/session` answers with `demo: true`, and are absent on a `401` or `demo: false`.
- The "Demo data" label is text, in the shell on every screen, with copy from the message catalog. The switcher is in Settings: a radio group of the session's Caregivers, the current one selected. Choosing one calls the demo session's `choose`, which wipes the outbox, drafts and Query cache before anything is shown, and announces the change through the status region. All copy comes from the catalog and passes the tone check.
- E2E fixtures answer `GET /api/v1/session` with both Caregivers and honour `X-Demo-Caregiver`.
- Epic close: README and `docs/CONTRIBUTING.md` explain the flag, the seed, the reset and the demo build flag (one source, links elsewhere); the Epic 25 release note is published in `docs/release-notes/`; the epic file and index show `done`; the PR links the sprint change proposal and closes #178.

**Never:**
- No sign-in, no write endpoint, no Observation or Activity data, no change to module edges, no demo code or copy in the default production bundle, and no way to turn the flag on in `prod`.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| First start | flag on, empty database | both Families seeded, session lists the Caregivers | n/a |
| Second start | already seeded | no row changes | n/a |
| Tenancy | seed of A and B | A's data never in B's reads | n/a |
| Reset | `dev-seed.sh --reset` with the flag on | seeded rows removed and recreated, process exits | n/a |
| Reset, flag off | `LS_DEMO` unset or false | nothing changed | refuses with a message |
| `--demo` alone | `dev-up.sh --demo` | prints the IDE setting, starts nothing | n/a |
| `--full --demo` | image built with the demo frontend, `LS_DEMO=true` | label shown, switcher listed | n/a |
| Label | demo session | "Demo data" on every shell screen, axe clean in light and dark | n/a |
| Not demo | session `401` or `demo: false` | no label, no switcher | n/a |
| Switch | choose the other Caregiver | new `sub`, stored data wiped first, status line announces it | session read fails: keep the current one |
| Default build | `npm run build` | no demo code or copy in `dist` | n/a |
| Prod guard | `prod` with the flag on | start fails (existing) | n/a |

</frozen-after-approval>

## Code Map

- Backend: `backend/src/main/java/app/littlesteps/{family,child,careteam,goals}/` (entities, repositories and their constructors from Stories 25.1, 25.3 and 25.4), `shared/domain/Uuids.java`, `shared/persistence/TenantContext.java`; `family/web/DemoConfiguration.java` and `DemoGuard.java` for the flag; `backend/src/test/java/app/littlesteps/{DemoFixtures,DemoIdentityTests,TenantIsolationTests}.java`. Tests that reset the database must not depend on seeded rows.
- Frontend: `frontend/src/data/{session,runtime,index}.ts` (`createDemoSession`, `info()`, `choose()`), `frontend/src/shell/{AppShell,SettingsScreen}.tsx`, `frontend/src/i18n/messages.ts`, `frontend/vite.config.ts`, `frontend/.env.development`, `.env.test`, `.env.example`, `frontend/src/build/gallery-bundle.test.ts` (the bundle test pattern), `frontend/e2e/support/merged-fixtures.ts`, `frontend/e2e/tests/settings.spec.ts`.
- Deploy: `deploy/dev-up.sh`, `deploy/compose.yaml`, `deploy/Dockerfile`, `deploy/tests/{dev-scripts,ci-workflow}.test.sh`, `.github/workflows/ci.yml` (shell test list), `deploy/release-notes.sh` and `docs/release-notes/epic-02-app-shell.md` (the model note).

## Tasks & Acceptance

**Execution:**
- [ ] `Uuids.named`, the `shared` seed interface, the runner in `family`, and a contributor in each of `family`, `child`, `careteam`, `goals`
- [ ] Reset mode and `deploy/dev-seed.sh`; `dev-up.sh --demo`, compose and Dockerfile; shell tests and CI wiring
- [ ] `VITE_ENABLE_DEMO` flag, label, switcher, catalog copy, session hook
- [ ] Backend tests for every seed matrix row; unit and component tests; bundle tests; e2e (label, switch and wipe, axe light and dark) with the updated fixtures
- [ ] README and CONTRIBUTING; the Epic 25 release note; epic file, index and sprint status; changelog and security report

**Acceptance Criteria:** the Story 25.5 acceptance criteria in the epic file.

## Implementation Notes

## Spec Change Log

## Review Triage Log

## Design Notes

The demo build flag is separate from the gallery flag because `dev-up.sh --full --demo` serves a production-mode bundle from the Spring image: the gallery flag is forced off outside dev and test, while this one is honoured when set and defaults off, so the normal image never carries it. Seeding in each owning module keeps the closed module graph (AD-1); the `shared` interface carries no data. The reset runs inside the app because the repository forbids SQL and JDBC in main code and the entities already hold the tenant rules.

## Verification

**Commands:**
- `cd backend && JAVA_HOME=<openjdk@25 home> ./mvnw verify` -- expected: all tests pass, `ModularityTests` green
- `cd frontend && npm run lint && npm run lint:test && npm run typecheck && npm run api:check && npm run test:coverage && npm run build && npx playwright test --project=chromium` -- expected: all pass
- `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*` and the `deploy/tests/*.test.sh` listed in CI -- expected: pass
- `deploy/security-scan.sh` -- expected: PASS
