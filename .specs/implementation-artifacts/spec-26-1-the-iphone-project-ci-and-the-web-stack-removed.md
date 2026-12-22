---
title: 'Story 26.1: The iPhone project, CI, and the web stack removed'
type: 'feature'
created: '2026-12-22'
status: 'in-review'
baseline_commit: '417dd3c'
route: 'dispatch'
review_loop_iteration: 0
context:
  - '{project-root}/.specs/planning-artifacts/epics/epic-26-iphone-foundation.md'
  - '{project-root}/.specs/implementation-artifacts/epic-26-context.md'
  - '{project-root}/.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md'
---

<frozen-after-approval reason="human-owned intent, do not modify unless human renegotiates">

## Intent

**Problem:** `main` still holds the retired web and Java stack, and there is no iPhone project, so no iPhone story can start. Issue #203.

**Approach:** Add `ios/` with an XcodeGen project set up like Finmo: three targets, the AD-1 folders, an empty versioned schema with one `ModelContainer`, logging with redacted text types, architecture tests and a launch tour. Add an iOS CI job on GitHub's hosted `xcode-27` runner and make it required. Delete the web stack, keep only the scripts CI still uses (the secret scan trimmed to gitleaks, release notes reading `xcodebuild` results), and rewrite the developer docs for the iPhone app.

## Boundaries & Constraints

**Always:**
- `ios/project.yml` mirrors Finmo: Swift 6, `SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor`, `SWIFT_APPROACHABLE_CONCURRENCY: YES`, iOS 27.0, `TARGETED_DEVICE_FAMILY: "1"`, portrait, `DEVELOPMENT_TEAM: "${DEVELOPMENT_TEAM}"`, automatic signing, `GENERATE_INFOPLIST_FILE`. Targets `LittleSteps`, `LittleStepsTests` (Swift Testing) and `LittleStepsTour` (UI tests, `nonisolated`), each with its own scheme. The generated `.xcodeproj` is git-ignored. Bundle ID prefix `app.littlesteps`.
- App sources sit under `ios/LittleSteps/` in `App`, `Domain`, `Models`, `Services`, `Features`, `Shared` and `Resources`. Empty folders keep a short `README.md` saying what goes there, so XcodeGen and git both keep them.
- `LittleStepsSchemaV1: VersionedSchema` (version 1.0.0, no models) and `LittleStepsMigrationPlan: SchemaMigrationPlan`. `LittleStepsApp` builds exactly one `ModelContainer` from them. Every launch argument (`-inMemoryStore` here) is read only inside `#if DEBUG`.
- `Services/Log.swift`: `Logger` categories (app, data, ai, backup, reminders) with subsystem `app.littlesteps`. `CaregiverText` and `AIText` wrap a `String`; their `description`, `debugDescription` and string interpolation print `[redacted]`, and the value is read only through an explicit property.
- `ArchitectureTests` reads the source tree (path from `#filePath`): it fails when a `Domain` file imports anything but Foundation, or when a file in `Features/<A>` names a type declared in `Features/<B>`. Its check functions are pure, so a negative test feeds them a planted violation and expects a failure.
- CI job "iOS (xcodegen, xcodebuild test)" on `runs-on: xcode-27`: installs XcodeGen from a pinned release with a SHA-256 check, generates, runs the unit tests on an available iPhone simulator, uploads nothing that holds personal data. Actions stay pinned by SHA. Branch protection then requires all three jobs.
- `deploy/security-scan.sh` keeps only `secrets` (staged by default, `LS_SECRETS_SCOPE=history` in CI) and `install-tools` (gitleaks only, checksum verified, retried download). The secret scan writes `build/security/summary.txt` (date, gitleaks version, result) for the release note.
- `deploy/release-notes.sh` keeps `generate`, `check`, `tag` and `shell-tests`. It reads test counts from `build/test-reports/LittleSteps.xcresult` through `xcrun xcresulttool get test-results summary` (test hook: a JSON file), the secret scan summary, and the Swift packages named in `ios/project.yml` (none is the expected value). The base of a note is the newest `epic-*` tag reachable from HEAD. `check` requires a passing secret scan, no failed tests and, when done, no TODO(author) and every story spec done.
- Moves before deletes: `content/README.md` to `ios/LittleSteps/Resources/Content/README.md`, `eval/guardrails/*` to `ios/LittleStepsTests/Guardrails/` (excluded from the test target's sources until Epic 27 reads them).
- Docs describe only the iPhone app: `AGENTS.md` stack line, `README.md`, `docs/CONTRIBUTING.md`, `docs/architecture.md` (redrawn from the spine), `docs/workflow.md`, `docs/release-notes/README.md` and `TEMPLATE.md`, `deploy/README.md`, `security/README.md`, and the live guides that name the web tools (`docs/ui-review-checklist.md`, `docs/a11y-passes.md`, `docs/deferred-items.md`). History records (changelogs, security reports, old release notes, old specs) are left as written.

**Never:**
- No team ID, Apple ID, device ID, personal data or absolute local path in any file. No Swift package or other third-party dependency. No models, screens, tokens or copy (later stories). No `--no-verify`. No change to the archived history or the `archive/web-stack` tag.

## I/O & Edge-Case Matrix

| Scenario | Input / State | Expected Output / Behavior | Error Handling |
|----------|--------------|---------------------------|----------------|
| Team ID committed | `project.yml` with `DEVELOPMENT_TEAM: ABCDE12345` | `deploy/tests/ios-project.test.sh` fails naming the line | Only `"${DEVELOPMENT_TEAM}"` passes |
| Domain imports SwiftUI | planted `import SwiftUI` in a Domain file | architecture check returns a violation | negative test expects it |
| Cross-feature type | `Features/A` names a type declared in `Features/B` | violation reported with both files | negative test expects it |
| Redacted text | `"\(CaregiverText("x"))"`, `String(describing:)` | `[redacted]` | value only via `.value` |
| Release build | launch arguments in Release | not compiled in | grep check in `ios-project.test.sh` that every `ProcessInfo...arguments` read sits inside `#if DEBUG` |
| No xcresult | `release-notes.sh 26` without a result bundle | TODO(author) line, never a zero | `check` on a done note fails |
| Failed tests | xcresult summary with failures > 0 | Full suite row shows them | `check` fails |
| Secret staged | AWS-shaped key staged | `secrets` fails, value redacted, commit blocked by the hook | |

</frozen-after-approval>

## Code Map

- `~/Dev/finmo/ios/project.yml`, `Finmo/App/FinmoApp.swift`, `FinmoTests/`, `FinmoTour/TourTests.swift`, `Support/Info.plist` -- reference setup to mirror (not copied verbatim; Finmo has no CI and commits its project file).
- `deploy/security-scan.sh` (556 lines) -- keep `download_file`, `install_one`, `platform`, `cmd_secrets`; drop grype/syft, KEV, exceptions, policy, images, backend/frontend scans, `run`, `scan`, `evaluate`. `deploy/security-policy.jq`, `check-images.sh`, `check-urls.sh`, `images.yaml`, compose, Dockerfile, keycloak/, postgres/, `local.env*`, `dev-up.sh`, `dev-down.sh` and their tests and fixtures go. `gitleaks.toml` stays.
- `deploy/tests/security-scan.test.sh` -- keep the download retry cases, tool-missing, staged/history secret cases, the hook cases (rewritten for secrets only).
- `deploy/release-notes.sh` + `deploy/tests/release-notes.test.sh` + `docs/release-notes/TEMPLATE.md` -- replace Maven/Vitest/JaCoCo/compose/env/image sections with xcresult, secret scan and packages.
- `deploy/tests/ci-workflow.test.sh` -- add assertions for the iOS job (label, xcodegen checksum, xcodebuild test) and a negative case.
- `.github/workflows/ci.yml` -- add the iOS job; shellcheck list unchanged; add the new test scripts to the checks job.
- `.githooks/pre-commit` -- comment only (no more web scan mention).
- `.gitignore` -- drop backend/frontend lines, add `ios/*.xcodeproj/`, `ios/build/`, `DerivedData/`, `*.xcresult`.
- `security/exceptions.yaml` -- deleted; `security/README.md` rewritten to the secret scan.

## Tasks & Acceptance

**Execution:**
- [x] `ios/project.yml`, `ios/Support/Info.plist`, `ios/LittleSteps/**`, `ios/LittleStepsTests/**`, `ios/LittleStepsTour/**`, `ios/README.md` -- the project, app entry, schema, logging, tests, tour, install steps.
- [x] `deploy/tests/ios-project.test.sh` -- team ID, settings, folders, Debug-only launch arguments, no `packages:`; negative cases on a temp copy.
- [x] `deploy/security-scan.sh`, `deploy/tests/security-scan.test.sh` -- trimmed to gitleaks.
- [x] `deploy/release-notes.sh`, its test, `docs/release-notes/TEMPLATE.md` and `README.md` -- xcodebuild inputs.
- [x] `.github/workflows/ci.yml`, `deploy/tests/ci-workflow.test.sh` -- the iOS job.
- [x] Delete `backend/`, `frontend/`, `content/`, `eval/`, retired `deploy/` files, `security/exceptions.yaml`; update `.gitignore`.
- [x] Docs listed under Always; `deploy/README.md`.
- [ ] Branch protection: add the iOS job context after the first green run.

**Acceptance Criteria:**
- Given a clean clone with Xcode 27 and XcodeGen, when the README commands run, then `xcodegen generate` and `xcodebuild test` pass on an iPhone simulator and the Tour finds the root view.
- Given a pull request, when CI runs, then all three jobs run and pass, and the iOS job is required on `main`.
- Given the repository after the story, when listing the root, then only `ios/`, `deploy/` (kept scripts), `docs/`, `security/README.md`, `.specs/`, `.github/`, `.githooks/`, `README.md`, `AGENTS.md`, `CLAUDE.md` remain.

## Implementation Notes

- Implemented directly in the build session (no implementation subagent).
- `ios/`: `project.yml` mirrors Finmo (plus a `LittleStepsTests` scheme); empty AD-1 folders hold a `README.md` excluded from the target. `LaunchOptions` reads the argument list only inside `#if DEBUG`, so even `ProcessInfo.processInfo.arguments` is absent from Release; a Release build was compiled and `strings` shows no `-inMemoryStore`.
- `ArchitectureTests` keeps its pure rule functions in the test target (`ArchitectureRules`), finds `ios/LittleSteps` from `#filePath`, and has a guard test so a wrong path cannot pass silently.
- CI uses GitHub's `xcode-27` label (GA October 2026), so no self-hosted runner is needed. XcodeGen 2.48.0 `xcodegen.zip` SHA-256 `620c9f0d...f892` equals the digest GitHub publishes for the asset.
- `security-scan.sh` default command is now `secrets`; it writes `build/security/summary.txt` for the release note. `release-notes.sh` reads `xcresulttool get test-results summary|tests` (hooks `LS_XCRESULT_SUMMARY_JSON`, `LS_XCRESULT_TESTS_JSON`), lists `VersionedSchema` declarations added since the base, warns on any Swift package, and takes the newest reachable `epic-*` tag as base.
- Guardrail matching rules stay in CONTRIBUTING (platform-neutral) because Story 27.4 relies on them and the epic does not restate them. The web-only CONTRIBUTING sections (demo identity, frontend data layer) were removed.
- The git-ignored `deploy/local.env` of the old stack is left on the maintainer's disk; it is not tracked.
- First CI run (PR #223): iOS job and secret scan green; Checks failed because `release-notes.test.sh`, newly run in CI, tags a throwaway repo and the runner has no git identity. Fixed by exporting a test identity in the test; it passes with an empty `HOME` and no system git config.
- Local results: 15 unit tests, tour 1 test, Release build clean with no Swift warnings; shell suites check-actions 17, check-records 11, ci-workflow 32, ios-project 15, release-notes 85, security-scan 23; shellcheck clean.

## Spec Change Log

## Review Triage Log

The three lenses (blind, edge cases, verification gaps) were run in sequence by the build session itself over the diff, not by independent reviewer subagents, because spawning subagents needs the maintainer's explicit request. This is a deviation from CONTRIBUTING step 1 ("a self-review does not replace this"), recorded here and in the security report.

| # | Finding | Verdict | Route | Evidence |
|---|---------|---------|-------|----------|
| 1 | Cross-feature rule kept one owner per type name, so two features each declaring a private `Row` would flag each other [EC] | medium | patch, fixed | `ArchitectureRules.crossFeatureViolations` now maps a name to a set of areas and skips names the referencing area declares; test `aNameDeclaredInBothAreasIsNotAReference` |
| 2 | The store-open failure logged `error.localizedDescription` as `.public`; a SwiftData error can carry stored values (AD-16) [BH] | low | patch, fixed | `LittleStepsApp.makeContainer` logs it with the default private privacy |
| 3 | Team ID check missed XcodeGen's `attributes: DevelopmentTeam:` key [EC] | medium | patch, fixed | `rule_team` matches `DEVELOPMENT_TEAM` and `DevelopmentTeam`; planted case "a team ID as the XcodeGen DevelopmentTeam attribute" |
| 4 | CI picked the first iPhone of any iOS runtime; on an image that also has an older runtime the iOS 27 app would not install [EC] | medium | patch, fixed | ci.yml sorts iOS runtimes by version and takes the newest; checked against a fixture with iOS 26.4 and 27.2 and against this Mac |
| 5 | Release note listed new schema files only, missing a `VersionedSchema` added to an existing file [VG] | medium | patch, fixed | `sec_integration` scans added lines in `ios/LittleSteps/Models`; test "a schema added to an existing file is listed" |
| 6 | `deploy/README.md` said CI refuses `LS_*` hooks; only the secret scan job does [BH] | low | patch, fixed | wording corrected |
| 7 | Identifier scan also sees capitalised words in string literals, so a literal naming another feature's type would be flagged [EC] | low | rejected | Unlikely in practice; the failure is loud and names the file; fixing needs a string-literal stripper |
| 8 | A summary JSON with `totalTestCount` but no `failedTests` would show `null` failures [EC] | low | rejected | `xcresulttool` always emits `failedTests`; a summary without `totalTestCount` already becomes a TODO |
| 9 | `ProcessInfo.processInfo` split over two lines before `.arguments` would evade `rule_debug_args` [EC] | low | rejected | Unlikely formatting; Story 26.6 adds the Release-binary check that catches any form |
| 10 | The hosted `xcode-27` image might lack `jq`, or `xcodebuild` might not create `../build/test-reports` [VG] | false | rejected | First CI run on PR #223: the iOS job passed on `xcode-27` (simulator picked with `jq`, result bundle written) |
| 11 | `LaunchOptions` Release branch is never executed by the Debug test run [VG] | low | rejected | Covered statically by `rule_debug_args` and its planted cases; a Release test target is not worth the cost |

## Design Notes

- Hosted runner: GitHub's `xcode-27` label (Apple Silicon, macOS 27, Xcode 27 SDKs) is generally available since October 2026, so no self-hosted runner is needed. The simulator is picked at run time from `xcrun simctl list devices available` (first iPhone), because runner device names change between image updates.
- XcodeGen in CI comes from its GitHub release zip pinned by version and SHA-256 (supply chain, AD-20), not from an unpinned `brew install`.
- The release note base moves from "previous epic number" to "newest `epic-*` tag", because the iPhone build order (26, 27, 3, ...) is not numeric.

## Verification

**Commands:**
- `cd ios && xcodegen generate && xcodebuild test -project LittleSteps.xcodeproj -scheme LittleSteps -destination 'platform=iOS Simulator,name=iPhone 18 Pro' -resultBundlePath ../build/test-reports/LittleSteps.xcresult CODE_SIGNING_ALLOWED=NO` -- expected: TEST SUCCEEDED
- `xcodebuild test ... -scheme LittleStepsTour ...` -- expected: TEST SUCCEEDED
- `for t in deploy/tests/*.test.sh; do $t; done` and `shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*` -- expected: 0 failures, clean
- `deploy/security-scan.sh secrets` -- expected: PASS
