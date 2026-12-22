# deploy

Repository scripts and their tests. Nothing here builds or ships the app; the iPhone project is in [ios/](../ios/README.md). The web stack's compose file, Dockerfile, image manifest, Keycloak realm and start and stop scripts were removed in Story 26.1 (tag `archive/web-stack`).

| Script | What it does | Tested by |
|---|---|---|
| `security-scan.sh` | gitleaks on the staged change (`secrets`), or on the whole history with `LS_SECRETS_SCOPE=history` (CI); `install-tools` downloads the pinned gitleaks and checks its checksum. Writes `build/security/summary.txt`. Details in [security/README.md](../security/README.md) | `tests/security-scan.test.sh` |
| `check-actions.sh` | every GitHub Action pinned to a full commit SHA | `tests/check-actions.test.sh` |
| `check-records.sh` | a pull request carries its changelog and security report ([CONTRIBUTING](../docs/CONTRIBUTING.md#non-story-pull-requests)) | `tests/check-records.test.sh` |
| `release-notes.sh` | generates, checks and tags the epic release note from git, `ios/project.yml`, the `xcodebuild` result bundle and the scan summary ([release-notes/README.md](../docs/release-notes/README.md)) | `tests/release-notes.test.sh` |

Two more test files guard files outside this folder: `tests/ci-workflow.test.sh` (the CI workflow keeps its required steps) and `tests/ios-project.test.sh` (no team ID, the project settings, the source folders, no Swift packages, Debug-only launch arguments).

```bash
deploy/release-notes.sh shell-tests                      # every tests/*.test.sh, with counts
shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*
```

The scripts are bash, run on macOS and on the Linux CI runner, and need `git` and `jq`. Test hooks are environment variables starting with `LS_`; the CI secret scan job refuses any of them except `LS_SECRETS_SCOPE`.
