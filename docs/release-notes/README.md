# docs/release-notes

One release note per completed epic, `epic-NN-<slug>.md`, generated from [TEMPLATE.md](TEMPLATE.md) by `deploy/release-notes.sh`. The steps to close an epic are in [CONTRIBUTING.md](../CONTRIBUTING.md#finishing-an-epic). A feature epic's note also links the [UI review checklist](../ui-review-checklist.md) under "Code quality".

```bash
deploy/release-notes.sh shell-tests            # run deploy/tests/*.test.sh, record counts for the note
deploy/release-notes.sh <epic>                 # create the note (--force regenerates, discarding edits)
deploy/release-notes.sh check <note.md>        # [--strict] the gate
deploy/release-notes.sh tag <epic>             # strict check, then tag HEAD epic-NN (push it yourself)
deploy/tests/release-notes.test.sh             # tests for the script
```

## What is filled in, and from where

| Section | Source |
|---|---|
| New features | one entry per `### Story` in the epic file; the summary comes from the story's changelog |
| Changes | commits since the newest `epic-*` tag reachable from HEAD (the whole history if there is none) |
| Integration notes | new `VersionedSchema` files under `ios/LittleSteps/Models`, and whether `ios/project.yml` changed |
| Security | `build/security/summary.txt` (written by `deploy/security-scan.sh secrets`), the Swift packages in `ios/project.yml` (a warning for each), the stories' security reports |
| Code quality | the `ArchitectureTests` result from the test result bundle |
| Test results | `build/test-reports/LittleSteps.xcresult` (read with `xcrun xcresulttool get test-results`), `build/test-reports/shell-tests.tsv` |
| Known issues | the index in `.specs/implementation-artifacts/deferred-work.md` |

A missing input is never shown as zero: the line becomes `TODO(author)` and the check fails until the input exists. Build warnings, the summary, the positive/negative split of new tests and the narrative parts are written by the author.

Epics 1 and 2 were web epics; their notes were generated from the Maven, Vitest and image-scan reports of that time and are left as written.

## The check

`check` always fails when the secret scan result is not PASS, when the full suite has a failed test, when `ArchitectureTests` failed, or when a section or the `Status:` line is missing. While `Status: draft`, remaining `TODO(author)` are allowed; at `Status: done` (or with `--strict`) any `TODO(author)` fails it.

At `Status: done` (or with `--strict`) it also reads the epic's story specs, `.specs/implementation-artifacts/spec-<epic>-*.md`, and fails when one has a `status` other than `done` or when none exist. With `--strict`, which `tag` runs after the epic's last merge, it also fails when the `Commit` row is missing or its hash is not a commit on `main` (a pre-squash hash fails). The commit check is strict-only because the squash commit does not exist when the note is first marked done.

Epic 1's note is [epic-01-local-environment.md](epic-01-local-environment.md).
