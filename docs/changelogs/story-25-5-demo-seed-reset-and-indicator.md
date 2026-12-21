# Changelog: Story 25.5, Demo seed, reset and indicator

| | |
|---|---|
| Story | 25.5, issue #183 |
| Epic | 25, Demo Family and domain foundations |
| Branch | feature/epic-25-issue-183-demo-seed-reset-and-indicator |
| Commits | the Story 25.5 commit on the branch (baseline c16d9c7); the hash is in the pull request |
| Date | 2026-12-21 (built 2026-11-24) |
| Security report | [story-25-5-demo-seed-reset-and-indicator.md](../security-reports/story-25-5-demo-seed-reset-and-indicator.md) |

## Summary

With the demo flag on, the app now seeds two invented demo Families at start, so the read APIs return a believable Child Profile, Care Team, Goals, Strategies and Restriction. A reset command puts the seed back, `dev-up.sh --full --demo` starts the whole demo, and the app shows a persistent "Demo data" label and a Caregiver switcher in Settings. The story also closes Epic 25.

## Added

- **Seed.** `Uuids.named(slug)` (UUIDv5), the `shared.api` interface `DemoSeedContributor` (with `DemoSeedFamily` and the `@DemoSeed` annotation), a runner in `family` that seeds Caregivers, Families and memberships and then calls a contributor per Family inside `TenantContext.open(familyId)`, and a contributor in each of `child`, `careteam` and `goals`. Idempotent: it inserts only what is absent. Skipped with `littlesteps.demo.seed=false`.
- **Data.** Family A: two Caregivers (`demo-a`, `demo-b`), a Child Profile with two sensitivities (one "avoid"), the six default Prompt Levels, two Care Team Members with different Status Vocabularies, a current Goal Period (from a month before the seed day to 13 months after), three Goals (Structured with a trials Criterion, Narrative, parent-proposed), two Strategies and one Restriction with an avoid term. Family B: one Caregiver (`demo-c`), a Child Profile and one Goal, for isolation.
- **Reset.** `littlesteps.demo.reset=true` (`LS_DEMO_RESET`) deletes the seeded Families and Caregivers, seeds again and exits without a web server. `deploy/dev-seed.sh --reset` runs it through `./mvnw spring-boot:run`, and refuses unless the demo flag is on. A reset without the flag also fails the app's start, and a failing reset exits non-zero.
- **Scripts.** `dev-up.sh --full --demo` (image built with the demo frontend, `LS_DEMO=true` for the app); `--demo` without `--full` prints the one IDE setting and starts nothing. `compose.yaml` passes `LS_DEMO` (default false); the `Dockerfile` takes `VITE_ENABLE_DEMO`; `local.env.example` gains `LS_DEMO=false`. New shell tests `deploy/tests/dev-seed.test.sh`, more cases in `dev-scripts.test.sh`, wired into CI and `ci-workflow.test.sh`.
- **Frontend.** Build flag `VITE_ENABLE_DEMO` (off by default in every mode; on in dev and test through `.env` files). The label and the switcher live in `src/demo/` with a message catalog of their own, reached only through a dynamic import behind the flag. Each sits in an error boundary, so a demo chunk that fails to load shows nothing and the rest of the screen still works. The label is text on every shell screen; the switcher is a radio group in Settings that calls the demo session's `choose` and announces the change.
- **Records.** README and CONTRIBUTING (section "Demo seed, reset and indicator"), the Epic 25 release note.

## Changed

- `DemoSession.choose` now answers `switched`, `failed` or `superseded`. A failed read goes back to the last Caregiver the server confirmed, and a switch overtaken by a newer one says nothing.
- `CaregiverFilter` is created only in a web application, so the reset can run without a web server.
- `DemoGuard` also refuses a reset without the demo flag. The test profile sets `littlesteps.demo.seed=false`: no test depends on seeded rows.
- E2E fixtures answer `GET /api/v1/session` with both demo Caregivers and honour `X-Demo-Caregiver`.
- The Epic 25 file and the epics index show `done`.
- `dev-up.sh` and `dev-seed.sh` accept `LS_DEMO` only as `true` or `false` (Spring would also take `True` or `1`, the frontend build would not). `dev-up.sh --full` says at the end whether the demo is on. `dev-seed.sh` always resets the database on `localhost` and drops any `SPRING_DATASOURCE_*` from the shell.
- README: the demo paragraph links to CONTRIBUTING instead of repeating it. CONTRIBUTING says a reset discards edits, a stray `LS_DEMO_RESET=true` resets on every start, a failed reset is fixed by running it again, and how long the seeded period lasts.

## Fixed

- Switching Caregiver when the server read failed left nobody signed in, and two quick switches could leave the session stuck on an unverified Caregiver (review row 2).
- A reset asked for through a system property or `SPRING_APPLICATION_JSON` reset the data and then kept serving requests (review row 1).
- The seeded period dates used the machine's time zone, not the Family's (review row 5).

## Removed or deprecated

None.

## Security

See [the security report](../security-reports/story-25-5-demo-seed-reset-and-indicator.md).

## Operations impact

| Area | What changes | README section |
|---|---|---|
| Setup | `LS_DEMO=false` in `local.env.example`; new `--demo` option and `dev-seed.sh` | Setup |
| Development | A "Demo data" paragraph, the seed and reset commands, the new shell test | Development |
| Release | Reviewed, no change (the Epic 25 release note is published) | Release |
| Deployment | `compose.yaml` and the `Dockerfile` take the demo flag, default off; the app image is demo only with `--full --demo` | Deployment, Layout |

## After you pull

Nothing is required. To try it: `deploy/dev-up.sh --full --demo`, or add `LS_DEMO=true` to the backend run in your IDE. `deploy/dev-seed.sh --reset` restores the seed. Add `LS_DEMO=true` to `deploy/local.env` if the reset command should find the flag there.

## Tests

- Backend: `DemoSeedTests` (first start, ids, content, a second run changes nothing, restores only what is missing, tenancy on every endpoint, no root tenant, the seeded Restriction blocks a matching item, reset), `DemoSeedRunnerTests`, `DemoResetTests` (the real reset path without a web server, its exit code, refusal without the flag), `DemoGuardTests`, `UuidsV5Tests` (the RFC 9562 DNS-namespace vector). `./mvnw verify`: 252 tests, 0 failed.
- Frontend: demo catalog tone check, label and switcher component tests, shell tests, session `choose` tests with overlapping calls, a chunk that fails to load (`demoSlots.test.tsx`), the bundle test `demo-bundle.test.ts`. `npm run test:coverage`: 415 tests, 96% lines.
- End to end: `demo.spec.ts` (label on every screen, 401 and `demo: false`, the list, switch with header, wipe and announcement, failed switch, axe light and dark). Chromium: 97 passed, 2 skipped (they need a backend).
- Shell: `dev-seed.test.sh` (33 checks), `dev-scripts.test.sh` (89), `ci-workflow.test.sh` (52) and the other CI suites; `shellcheck` is clean.
- Manual: `deploy/dev-seed.sh --reset` run twice against a throwaway PostgreSQL on 2026-11-24: seeded, reset, exited, refused without the flag.

## Deferred and known issues

- **The security scan fails** and this story was committed without it, by maintainer decision (`--no-verify`). The findings are new vulnerabilities in dependencies and images already in `main`, plus an expired `dhi.io` login; none comes from this story. Tracked in #193 (target 2027-01-20). Details are in the security report.
- The independent review pass ran; its triage is in the story spec (8 rows fixed, 6 rejected with reasons).
- The demo list of Caregivers (`GET /api/v1/session`) shows every demo Caregiver, including Family B's `demo-c`; this is the existing demo-only behaviour of Story 25.1.
