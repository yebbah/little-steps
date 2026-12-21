# Contributing to LittleSteps

Project policies for everyone working in this repo, human or AI. They apply whatever tool or framework drives the work.

## Documentation

Prefer linking to an existing document over repeating its content. Each rule or fact lives in one place; every other document links to it. Before writing a rule or fact, search the docs for where it already lives, and add it there. This file is the source for project policies.

## Spec first

The specs are the contract: the PRD, the SPEC, the architecture spine, the UX documents and the epics and stories (all under `.specs/`). A change is never made in code, or fixed in a bug issue, when it would make the code differ from a spec.

1. **Check for drift before you start.** Compare the change with the specs it touches (requirement, AD, UX rule, story acceptance criteria). If the specs already describe the intended behaviour, the code is the bug: fix the code.
2. **If the change would cause drift, update the specs first.** Run the spec update (`bmad-spec` for the SPEC, the PRD, architecture or UX skill for those documents, `bmad-correct-course` for a change that spans several) and get the human to confirm it. Update every affected document in the same pass: requirements, AD, SPEC, UX, `epics/requirements.md`, the epic files and `epics/index.md`.
3. **Then raise the issue** (feature request, change or bug) and link the spec update in it. An issue that needs a spec change is not created, assigned or started before step 2 is done.
4. **Then implement.** The PR links the spec change, and the story's changelog records it under "Changed".
5. **Never fix first and document later.** A found deviation (code that already differs from a spec) is not silently kept: either fix the code to match, or update the spec by the steps above before the story closes. "Spec drift" is never a deferred item.

The architecture spine's rule applies to agents too: a contradiction between specs, or between a spec and the code, is surfaced to the human, never resolved locally.

The decision trees behind these policies are drawn in [workflow.md](workflow.md). Update it in any change to a policy or to the CI workflow.

## Issues

- Epic N is GitHub issue #N+1, labelled `epic` plus `P1` or `P2`. The exceptions are Epic 24, which is #107 because #25 was already a pull request, and Epic 25, which is #178 because it was added after the other epics had their issues.
- When an epic is approved, each of its stories is created as a sub-issue (labels `story` plus `P1`/`P2`, full story text):

  ```sh
  gh issue create ...
  gh issue edit <n> --parent <epic>
  ```

- The epic issue carries a "Tracked as sub-issues #X to #Y" line instead of a checklist.
- The label `in-progress` marks the epic and the story being worked on now. Add it to the story when its branch is cut (and to its epic if not already there), and remove it from the story when it closes; the epic keeps it until its last story closes. Post a short progress comment on the epic issue when a story closes.

## Branching

One branch per level of the issue hierarchy: epic, issue (story) and sub-issue. Every branch is cut from an up-to-date `main` and merged back to `main`, whatever its level.

| Level | Name | Cut from |
|---|---|---|
| Epic | `feature/epic-<NN>-<slug>` | `main` |
| Issue (story) | `feature/epic-<NN>-issue-<N>-<slug>` | `main` |
| Sub-issue | `feature/epic-<NN>-issue-<N>-sub-<M>-<slug>` | `main` |

Example: `feature/epic-01-issue-28-hardened-local-infrastructure`.

- Update `main` first (`git checkout main && git pull`), then branch.
- **Always cut a new branch from `main` when starting a story**, even when the current branch is clean, recently merged or named for related work. Never build a story on top of another branch (for example a docs or policy branch). Agents must not ask which branch to use: switch to `main`, pull, and create the story branch.
- Each branch is merged into `main` by PR. Merge a story before starting the next story that depends on it.
- Write `Closes #N` in a PR body for the issue that PR completes. The epic's issue is closed only when the whole epic is done.
- PRs are squash-merged. Never force-push a shared branch.
- Commit messages are conventional (`feat:`, `fix:`, `docs:`, `chore:`) and reference the story issue.
- The repository is public: no personal data, secret values or absolute local paths in any file.

## Continuous integration

- CI ([ci.yml](../.github/workflows/ci.yml)) runs on every push and pull request. The jobs, secrets, artifacts and caches are in the [README](../README.md#continuous-integration); the flow is in [workflow.md](workflow.md#5-continuous-integration).
- A PR is merged only when all CI jobs are green. Never merge on red, never skip or disable a job to get green, and never rerun a failing job until it passes without finding out why (a flaky test becomes a `deferred` issue).
- A change to the CI workflow follows the same rules as code: spec first when it changes what a spec requires (for example which scans run in CI), and every action is pinned to a full commit SHA.
- Backend test classes end in `Test` or `Tests`: Maven Surefire runs no other name, so a misnamed class passes by never running. CI fails when the `ModularityTests` or `PersistenceBaselineTests` report is missing.
- Frontend coverage must stay at or above 80% for lines, statements, functions and branches: Vitest fails the build below that (AD-28). Lowering the floor is a spec change.
- The scheduled workflow [nightly-e2e.yml](../.github/workflows/nightly-e2e.yml) runs the Playwright suite on Chromium, WebKit and Firefox against the built bundle every night (AD-28). A red night is a defect: raise an issue, do not rerun until green.
- A required CI script or report that is missing fails the job. CI never skips a check because its script has not arrived yet (the skip in the OpenAPI type check is removed by #88).
- Checks that CI does not run (image scans, app image build) are run by hand before a release and recorded in the epic's release note.

## Security gate

- Every commit must pass `deploy/security-scan.sh` (pre-commit hook in `.githooks/` and CI). The blocking rule (CISA KEV, CVSS 7.0 or more) and the exceptions are in [security/README.md](../security/README.md).
- Never use `--no-verify`; CI repeats the scan, so a skipped hook still fails.
- Use Grype for scanning, not Trivy. Pin GitHub Actions to full commit SHAs with the version in a comment; `deploy/check-actions.sh` fails CI on a tag or branch.
- Container images come from Docker Hardened Images (`dhi.io`) when the catalog has them. An image from elsewhere is listed as a warning in the epic's release note.
- Background: AD-25, AD-26 and AD-27 in the architecture spine, NFR-20 to NFR-22, and the epic Definition of done.

## Demo identity and tenancy

- `LS_DEMO=true` (property `littlesteps.demo.enabled`, default off) makes requests run as a demo Caregiver, chosen with the `X-Demo-Caregiver` header (default: the earliest-created Caregiver). It is honoured only in the `local` and `test` profiles; the app refuses to start with it on in `prod` or with no profile, and the demo resolver is not a bean there.
- Without it, every `/api/v1` endpoint except `/api/v1/ping` answers `401` (`unauthenticated`), and so does `GET /api/v1/session`.
- The Family always comes from the Caregiver's active membership, never from a request value. A Family-owned table has `family_id uuid NOT NULL REFERENCES families ON DELETE CASCADE` and is mapped with `@TenantId`. A table without `family_id` is listed in `backend/GLOBAL_TABLES.md`; every native query filters on `family_id`. Nothing but a scheduled job may use the root tenant.
- `GET /api/v1/session` lists every Caregiver, across Families, and exists only with the demo flag. A listener or job opens `TenantContext` with the `family_id` from its payload, because the tenant is a ThreadLocal; with none set, reads return nothing and writes fail on the foreign key.
- The Child Profile (module `child`), the Care Team with its Prompt Levels and Status Vocabulary (`careteam`) and Goal Periods and Goals (`goals`) are read through `GET /api/v1/child-profile`, `/care-team-members`, `/prompt-levels`, `/goal-periods` and `/goals`. They are read-only until Epics 4 and 5; a Prompt Level, Status Vocabulary item or Goal is retired (`retired_at`), never deleted, and lists include retired items with a `retired` flag. Cross-table references are composite foreign keys with `family_id` and refuse a delete, so history is removed only with its Family. Care Team wording (`original_text`) is write-once.
- Strategies (of a Goal) and Restrictions (of a Goal, or of the Family when `goal_id` is null, with optional avoid terms) are read through `GET /api/v1/strategies` and `/restrictions`, read-only until Epic 6, under the same rules (composite keys, no cascade from a Goal, write-once `original_text`, retired rows listed with `retired`). A retired Restriction no longer applies.
- Guardrail (AD-11): code that shows an Activity, Plan item, Prep card or Coach Tip calls `Guardrail.check(items, scope)` from `ai.api` first. `goals` supplies the live Restriction set through `RestrictionLookup` (plus the Child Profile "avoid" sensitivities from `child.api`, never copied) and a `restriction_set_version`. A Goal in scope that is not the Family's makes the check unavailable. Matching is deterministic: lowercase, punctuation as spaces, plural endings ignored, whole words. A Restriction becomes target phrases: leading avoid words (`no`, `not`, `never`, `avoid`, `don't`, `do not`, `can't`, `cannot`, `shouldn't`, `mustn't`, `without`, `stop`, `please`) are removed, then lead-in verbs (`use`, `using`, `let`, `allow`, `give`, `giving`), then the rest is split on `or`, `and`, `and/or` and commas; a sensitivity first loses a descriptive lead-in (`dislikes`, `hates`, `sensitive to` and the like); if nothing is left the whole text is the target. An item must contain a whole target, so "No hand-over-hand prompting" needs "hand over hand prompting" in the item; add an avoid term (used as given, not split) for a shorter match. A match drops a curated or AI item; a prescribed item is kept with the code `restriction-conflict`. If the check cannot run, an item is dropped and a prescribed one is kept with `check-unavailable`; `check-with-therapist` is the scope classifier's flag. Until Epic 13 supplies a classifier, every `ai_suggested` item is dropped, even with no match. Match results are cached per Family, scope and version; classifier answers are never cached. Add cases to `eval/guardrails/*.yaml`; they run in `./mvnw verify`.

## Demo seed, reset and indicator

The one source for the demo data. The README and `deploy/README.md` link here.

- **The seed.** With the demo flag on in `local` or `test`, the app seeds two Families at start, through the entities and under each Family's own tenant (never the root tenant, never SQL). `family` runs one `DemoSeedContributor` per owning module (`child`, `careteam`, `goals`; interface in `shared.api`) inside `TenantContext.open(familyId)`; each inserts only what is absent, so a second start changes nothing. IDs are UUIDv5 of stable slugs (`Uuids.named`; Family `demo-family-a`, rows `<family slug>/<name>`), so modules refer to each other's rows by the same slug and no module edge is added. A contributor is a bean only with the flag on in `local` or `test` (annotation `@DemoSeed`), like the demo resolver. Skip the seed with `littlesteps.demo.seed=false` (`LS_DEMO_SEED=false`); the test profile sets it, so a test builds its own rows (`DemoFixtures`) and never depends on seeded ones.
- **The data.** Family A has two Caregivers (`sub` `demo-a`, the default one, and `demo-b`), a Child Profile with a nickname and two sensitivities (one "avoid"), the six default Prompt Levels, two Care Team Members with different Status Vocabularies, one current Goal Period (from a month before the day it is seeded to 13 months after; a reset seeds it again from that day) with three Goals in different Domains (Structured with a trials Criterion, Narrative, parent-proposed), two Strategies and one Restriction with an avoid term. Family B has one Caregiver (`demo-c`), a Child Profile and one Goal, so isolation can be tried. All content is invented and generic: no real people, children, places or dates of birth. A new part of the seed goes in the module that owns the table.
- **Reset.** `deploy/dev-seed.sh --reset` runs the backend (`./mvnw spring-boot:run`, profile `local`, database settings from `deploy/local.env`) with `LS_DEMO_RESET=true` (`littlesteps.demo.reset`). The app deletes the seeded Families (the database cascade removes their rows) and Caregivers, seeds again, and exits without a web server. It refuses, changing nothing, unless the demo flag is on (`LS_DEMO=true` in the environment or in `deploy/local.env`); the app itself refuses a reset without the flag. Start the database first (`deploy/dev-up.sh`). The script always uses the database in `deploy/local.env` on `localhost`: it sets `LS_DB_HOST` itself and drops any `SPRING_DATASOURCE_*` from the shell.
  - A reset discards every change made to the demo data.
  - Leave `LS_DEMO_RESET` unset in `deploy/local.env` and your IDE: set to `true`, the app resets on every start.
  - The delete and the seed are separate transactions (the tenant cannot change inside one), so a reset that fails part way can leave the demo data empty. It exits non-zero; run it again.
- **Start the stack with the demo.** `deploy/dev-up.sh --full --demo` builds the app image with the demo frontend and starts it with `LS_DEMO=true`. `deploy/dev-up.sh --demo` without `--full` starts nothing and prints the one setting for an IDE run (`LS_DEMO=true` on the backend run configuration). `deploy/compose.yaml` passes `LS_DEMO` to the app (default `false`). `--full` without `--demo` builds the demo in only when `LS_DEMO=true` is in `deploy/local.env`, and says at the end whether the demo is on. `LS_DEMO` takes only `true` or `false`: Spring would also accept `True` or `1`, but the frontend build would not, so the label would silently go; `dev-up.sh` and `dev-seed.sh` refuse any other value.
- **The frontend build flag.** `VITE_ENABLE_DEMO` (default off in every mode; on in dev and test modes through `frontend/.env.development` and `.env.test`; the `Dockerfile` build argument of the same name, set by `--full --demo`) builds in the "Demo data" label and the Caregiver switcher. It is separate from the gallery flag because `--full --demo` serves a production-mode bundle: this flag is honoured when set in any mode and is off otherwise, so the normal image never carries it. The code and copy (`src/demo/`, its own message catalog) are reached only through a dynamic import behind the flag (`src/shell/demoSlots.tsx`); `src/build/demo-bundle.test.ts` fails when a default build holds any of it. Each slot sits in an error boundary: a demo chunk that fails to load (offline, a stale deploy) renders nothing, and the rest of the screen works.
- **The indicator and the switcher.** While `GET /api/v1/session` answers `demo: true`, the shell shows the text "Demo data" on every screen (UX-DR138), and Settings lists the session's Caregivers as a radio group, the current one selected (UX-DR139). Choosing one calls the demo session's `choose`: the new `sub` is published only once the server has answered, the outbox, drafts and Query cache are wiped before anything is shown, and the change is announced in the status region. If the read fails the current Caregiver is kept. Both are absent on a `401` or `demo: false`. The copy follows the tone check like the main catalog.
- **Never in `prod`.** There is no way to turn the flag on in `prod`: the guard fails the start, and no demo bean (resolver, seed runner, contributors) exists there.

## Frontend data layer

- Server reads go through TanStack Query, with `frontend/src/data/http.ts` as the query function. No server data is copied into a global store.
- Writes go only through `outbox.enqueue(command)`: it saves to the one Dexie database (`littlesteps`) on the device first, then replays in order, only under the `sub` that made the command. A `4xx` other than 401 parks the command (catalog line `error.saveRejected` with Retry); a 401 pauses replay and keeps the queue; a network error or `5xx` backs off.
- `fetch` is called only in `src/data/http.ts`. oxlint fails on `fetch`, `window.fetch`, `globalThis.fetch` and `self.fetch` anywhere else in `src/` (`scripts/lint-rules.test.sh` proves it).
- A start while offline keeps the last known `sub` (a network failure only; a 401 forgets it), so a Caregiver can still save to the outbox.
- Form state that must survive leaving the page uses `useDraft(key)`. When the `session` port reports a different `sub`, the outbox, drafts and Query cache are wiped before anything is shown or replayed.
- `PUT /api/v1/dev/echo/{id}` exists only in profile `test` (code under `src/test`) and exercises the outbox against the real backend.

## Finishing a story

Before a story's last commit:

**Order rule:** produce the review pass, changelog and security report first, then ask the human to validate. Never ask for validation, a decision or a sign-off on a story before those three artifacts exist. If a blocker remains (for example a failing scan), the security report records it as the verdict and the open decision, so the human reviews the full picture in one go. Fill sections that depend on a later step (such as review findings) as soon as that step is done; do not hand over a report with "pending" sections when the step can be run.

0. **Scan cadence.** Run `deploy/security-scan.sh` exactly twice per story outside the commit hook: once before handing the story to the human for validation (its numbers feed the security report), and once after every fix required by the review triage log is done (the final gate, before the last commit). Do not re-run it after each intermediate fix; the pre-commit hook still scans each commit.
1. Run an independent review pass with three separate reviewers: blind (diff only), edge cases, and verification gaps. Triage every finding with evidence, fix the real ones, and record the triage in the story's spec or review log. Every `patch` row ends as `patch, fixed` once the fix is in the code and a test or check shows it; no row may stay plain `patch` at the second scan or the last commit. A row not fixed is changed to `defer #<issue>` or `rejected` with the reason. A self-review does not replace this.
2. Write the changelog: `docs/changelogs/story-<N>-<M>-<slug>.md` from `docs/changelogs/TEMPLATE.md`, plus a row in the index in that folder. Changelogs are per story, not per epic.
3. Write the security report: `docs/security-reports/story-<N>-<M>-<slug>.md` from `docs/security-reports/TEMPLATE.md`. Fill every section, with numbers from `build/security/summary.txt` and `report.json`. Security reports are per story, not per epic.
4. Review and update `README.md` in every story, whether or not the story seems to touch it: check Prerequisites, Setup, Development, Release, Deployment, Layout and Versions against the code and the story's changes, and fix anything stale. Record each section touched, or "reviewed, no change", in the changelog's Operations impact table. Mark steps that do not exist yet as "arrives with Story X"; never document what does not exist.
5. Log every deferred item as a GitHub issue (see "Deferred items" below) before pushing, put the issue number in the triage log's `defer` rows, and run the index sync check in [deferred-items.md](deferred-items.md#keeping-it-fresh-one-command-at-story-finish).
6. Push the branch and close the story's issue with a short comment (commit, result, links to the deferred issues).

## Non-story pull requests

Every pull request carries its own changelog and security report, in the same pull request as the change. A story uses the story names. Anything else (a fix, a CI or test-tooling change, a spec, a dependency or image bump, a docs change, a change to these rules) uses the change names:

- `docs/changelogs/change-<branch slug>.md` from [changelogs/TEMPLATE.md](changelogs/TEMPLATE.md). The Story and Epic rows become Issue, Kind and Origin. Fill every section; write "Not applicable (reason)" where one does not apply, for example Tests for a spec-only change.
- `docs/security-reports/change-<branch slug>.md` from [security-reports/TEMPLATE.md](security-reports/TEMPLATE.md). Take the numbers from the local scan of the branch (`build/security/summary.txt` and `report.json`), as for a story. Container images are scanned by the pre-commit hook, not in CI; say so. No reviewer pass is required outside stories; record that none was run.
- A row in the index of each folder.

The branch slug is the branch name after its prefix (`feature/epic-02-issue-154-webkit-focus-tests` gives `epic-02-issue-154-webkit-focus-tests`). It is known before the pull request exists, so the records are committed with the change and no follow-up pull request is ever needed. A pull request that only adds or edits records carries its own records like any other. The pull request number goes in the index and in the squash commit title, not in the file name.

CI enforces this: `deploy/check-records.sh` fails a pull request that adds or changes no changelog and no security report (`story-`, `change-` or `pr-` names). Pull requests up to #171 keep the `pr-<number>-<slug>` names they were written under.

## Review triage log format

One table per story, in the story's spec under `## Review Triage Log`, with these columns:

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|

- **Finding:** what was found, with the reviewer layers in brackets (BH blind, EC edge, VG gap).
- **Verdict:** `high`, `medium`, `low` or `false`.
- **Route:** `patch, fixed`, `defer #<issue>`, `rejected`, or `intent_gap, resolved`. Plain `patch` is only allowed while the fix is in progress (see step 1 above).
- **Evidence:** the file, test or check that shows the outcome.

Stories 1.1 to 1.3 predate this layout (a Layer column, no Route column); their `patch, fixed` token sits in the evidence text. Do not restructure them.

## Deferred items

Anything parked instead of fixed is tracked, not just noted. Every deferred item is **one GitHub issue** labelled `deferred`, linked to the story's issue (`Origin: #<story issue>`), with a target date and a remediation suggestion, created before the story's last commit. The story's changelog and security report link to these issues. The process, template, remediation periods and the rules for security exceptions are in [deferred-items.md](deferred-items.md).

## Finishing an epic

Write the release note in `docs/release-notes/` covering integration, changes, new features, security, code quality and test results (new positive and negative tests plus the non-regression suite). Link the epic's story security reports from it.

1. Run the full scan, `./mvnw verify`, the frontend tests and `deploy/release-notes.sh shell-tests`, so the latest reports exist.
2. Generate the note with `deploy/release-notes.sh <epic>`. It fills every fact it can from git, the compose and env files, `images.yaml` and the reports, and marks the rest `TODO(author)`.
3. Write the narrative parts, remove every `TODO(author)`, set `Status: done`, and run `deploy/release-notes.sh check docs/release-notes/epic-NN-<slug>.md`. It fails on a remaining `TODO(author)`, a KEV or High/Critical count other than 0, or a story spec of the epic whose `status` is not `done`.
   The note is generated before the last PR is squash-merged, so its commit hash does not exist on `main`. Before merging, or in a follow-up docs PR, replace the `Commit` row and the last entry under "Changes" with the squash commit.
4. After the epic's last PR is merged, tag the merge commit on `main` with `deploy/release-notes.sh tag <epic>` (it runs the check with `--strict` first, which also fails when the note's `Commit` hash is not on `main`) and push the tag. The next epic's note compares against it.

Details: [release-notes/README.md](release-notes/README.md).
