---
title: 'Story 25.5: Demo seed, reset and indicator'
type: 'feature'
created: '2026-11-24'
status: 'in-review'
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
- [x] `Uuids.named`, the `shared` seed interface, the runner in `family`, and a contributor in each of `family`, `child`, `careteam`, `goals`
- [x] Reset mode and `deploy/dev-seed.sh`; `dev-up.sh --demo`, compose and Dockerfile; shell tests and CI wiring
- [x] `VITE_ENABLE_DEMO` flag, label, switcher, catalog copy, session hook
- [x] Backend tests for every seed matrix row; unit and component tests; bundle tests; e2e (label, switch and wipe, axe light and dark) with the updated fixtures
- [x] README and CONTRIBUTING; the Epic 25 release note; epic file, index and sprint status; changelog and security report

**Acceptance Criteria:** the Story 25.5 acceptance criteria in the epic file.

## Implementation Notes

- Contributors are `child.domain.DemoChildSeed`, `careteam.domain.DemoCareTeamSeed` and `goals.domain.DemoGoalsSeed`, marked `@DemoSeed` (`shared.api`: profile `local` or `test`, flag on). `family.domain.DemoSeedRunner` seeds Caregivers, Families and memberships and runs them per Family inside `TenantContext.open(familyId)`. Each row is saved on its own (`saveAndFlush`), so `created_at` order follows the seed order.
- The reset needed a runner that works without a web server: `LittlestepsApplication.main` sets `WebApplicationType.NONE` when `LS_DEMO_RESET=true` (or `--littlesteps.demo.reset=true`) and exits afterwards; `CaregiverFilter` is `@ConditionalOnWebApplication`. `DemoGuard` fails the start for a reset without the flag.
- The demo copy has a catalog of its own (`frontend/src/demo/messages.ts`) so the default bundle holds none of it; the main catalog is untouched. `DemoSession.choose` now answers `true` or `false` and keeps the current Caregiver on a failed read.
- The test profile sets `littlesteps.demo.seed=false`; the seed tests seed through the runner themselves.
- `deploy/release-notes.sh 25` needs the tag `epic-24`, which does not exist (Epic 24 is P2 and not built). The note was generated with a temporary local tag on the commit before Story 25.1 and the tag deleted; the commit hash in the note is to be replaced with the squash commit (CONTRIBUTING, "Finishing an epic").
- The review pass ran (triage below). Committed on 2026-12-21 without the security scan, by maintainer decision: the scan fails on findings published after 2026-11-24 in dependencies and images already in `main`, plus an expired `dhi.io` login. Tracked in #193. Still to do: the PR (it must link the sprint change proposal and say `Closes #178`) and closing the issues after validation.

## Spec Change Log

## Review Triage Log

Reviewers: BH blind, EC edge, VG verification gap (three separate subagents). The review diff left out the spec, sprint status, the Epic 25 context, `package-lock.json` and the two generated API files.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | The reset path through `main` (no web server, exit code) is run by no test; the `LS_DEMO_RESET` fallback is checked by a tautology; a reset requested through a system property or `SPRING_APPLICATION_JSON` resets but keeps serving [VG, BH, EC] | high | patch, fixed | `DemoReset` also reads the system property, the env source is injectable, and the exit is extracted so a test drives the real path and a failing reset exits non-zero |
| 2 | Two quick `choose` calls: the second read failing restores a transient "unresolved, no sub" state and an unverified Caregiver, so the session is stuck; and a superseded call still returns `true` or `false`, so the wrong result is announced [EC, BH, VG] | medium | patch, fixed | the session restores the last settled state, and `choose` returns whether its own answer is the one in effect; tests with overlapping calls |
| 3 | A demo chunk that fails to load (offline, stale deploy) rejects the lazy import and reaches the router error element, breaking every screen [EC] | medium | patch, fixed | each slot sits in an error boundary that renders nothing; test |
| 4 | `Uuids.named` is pinned only to a self-generated value; the algorithm is not checked against the RFC 9562 vector [BH] | medium | patch, fixed | a test against the published DNS-namespace vector |
| 5 | The seed's period dates use the JVM's zone, not the Family's `Europe/Paris` [EC, BH] | low | patch, fixed | dates come from `LocalDate.now(ZoneId.of(...))`; the clock-dependent assertion is fixed |
| 6 | `LS_DEMO` set as `True` or `1` is accepted by Spring and `dev-seed.sh` but not by Vite, so the label silently disappears; `dev-up --full` does not say whether demo is on; `dev-seed.sh` inherits a stray `LS_DB_HOST` or `SPRING_DATASOURCE_*` [EC, BH] | low | patch, fixed | `dev-up.sh` and `dev-seed.sh` accept only `true` or `false`, `dev-up --full` prints the demo state, `dev-seed.sh` sets its own database host and clears the datasource overrides; shell tests |
| 7 | The `DemoGuard` reset-without-flag branch has no unit test [BH] | low | patch, fixed | unit tests for reset with the flag off, and for reset or flag on outside `local` and `test` |
| 8 | Docs: the README repeats CONTRIBUTING; nothing says a reset discards edits, a stray `LS_DEMO_RESET=true` resets on every start, a failed reset is fixed by running it again, the seeded period lasts 13 months, or that the normal image carries the demo only when `LS_DEMO=true` is set [BH] | low | patch, fixed | README links to CONTRIBUTING; the sentences added there |
| 9 | Records inconsistent (release note `Status`, backend test count, the commit row, changelog "Fixed" empty although the failed-switch bug is fixed, "working tree" scanned, placeholders) [BH] | low | patch, fixed | finished after the fixes, in the finishing step |
| 10 | `reset` and `seed` are not one transaction, so a failing seed leaves the demo data empty [BH, EC] | low | rejected | the tenant resolver cannot change Family inside one transaction (`validateExistingCurrentSessions`); the error exits non-zero and running the reset again repairs it, now documented |
| 11 | Two instances starting at once can collide on a key; the default Caregiver is the earliest created, so a re-created `demo-a` could differ [EC] | low | rejected | demo data on one instance (AD-17); a reset recreates in order with distinct timestamps |
| 12 | `--demo` exports `LS_DEMO` for one run while `dev-seed.sh` needs it in `local.env` [BH] | low | rejected | the refusal message names the setting; both are documented |
| 13 | The seed's insert helper is copied into three contributors and Family B is special-cased in each [BH] | low | rejected | cosmetic; the three modules own different tables |
| 14 | `loadEnv` uses the working directory; `clean_value` strips a ` #` in a password [EC] | low | rejected | Vite and the scripts always run from the package or repo root; generated passwords carry no ` #` |
| 15 | The spec says a contributor in `family`, but `family` has the runner; an idempotent seed does not repair edited rows; `demo-bundle.test.ts` is slow [EC, BH] | low | rejected | the runner is `family`'s part; insert-only is the specified behaviour; the cost is accepted |

## Design Notes

The demo build flag is separate from the gallery flag because `dev-up.sh --full --demo` serves a production-mode bundle from the Spring image: the gallery flag is forced off outside dev and test, while this one is honoured when set and defaults off, so the normal image never carries it. Seeding in each owning module keeps the closed module graph (AD-1); the `shared` interface carries no data. The reset runs inside the app because the repository forbids SQL and JDBC in main code and the entities already hold the tenant rules.

## Verification

**Commands:**
- `cd backend && JAVA_HOME=<openjdk@25 home> ./mvnw verify` -- expected: all tests pass, `ModularityTests` green
- `cd frontend && npm run lint && npm run lint:test && npm run typecheck && npm run api:check && npm run test:coverage && npm run build && npx playwright test --project=chromium` -- expected: all pass
- `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*` and the `deploy/tests/*.test.sh` listed in CI -- expected: pass
- `deploy/security-scan.sh` -- expected: PASS
