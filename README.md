# LittleSteps

[![CI](https://github.com/yebbah/little-steps/actions/workflows/ci.yml/badge.svg)](https://github.com/yebbah/little-steps/actions/workflows/ci.yml)

LittleSteps is a native iPhone app (SwiftUI and SwiftData, iOS 27). Everything stays on the phone: there is no server, no account and no paid service, and AI runs on the device.

The web version (Spring Boot, React PWA, Docker) was retired on 2026-12-22. Its code is kept under the git tag `archive/web-stack`.

## Documentation

| What | Where | What it covers |
|---|---|---|
| Building, testing and installing the app | [ios/README.md](ios/README.md) | generate, test, install on an iPhone, the 7-day reinstall, launch arguments, folders |
| Continuous integration | [Continuous integration](#continuous-integration) below | jobs, how to run the same checks locally |
| Contributing policies | [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) | spec first, branching, security gate, finishing a story or epic |
| Workflow decision trees | [docs/workflow.md](docs/workflow.md) | spec first, story lifecycle, triage, security finding, CI, deferred items, epic finish, issue hierarchy |
| Architecture diagrams | [docs/architecture.md](docs/architecture.md) | the app's layers, data and boundaries, from the iPhone spine |
| Deferred items process | [docs/deferred-items.md](docs/deferred-items.md) | issues, target dates |
| BMAD setup | [docs/bmad-setup.md](docs/bmad-setup.md) | install, local overrides, new-workspace steps |
| Changelog | [docs/changelogs/](docs/changelogs/) | one per story or change |
| Security report | [docs/security-reports/](docs/security-reports/) | one per story or change, from the template |
| Release note | [docs/release-notes/](docs/release-notes/) | one per completed epic |
| Product and design specs | `.specs/` and `.ideas/` | planning and implementation specs |

This README is reviewed and updated in every story, and the changelog records what was touched (or "reviewed, no change").

## Prerequisites

- **A Mac with Xcode 27.** It includes the iOS 27 SDK and the simulators.
- **XcodeGen.** Install it with `brew install xcodegen`. The project file is generated from `ios/project.yml`.
- **jq and shellcheck**, for the repository scripts: `brew install jq shellcheck`.
- **A free Apple account**, only to install on an iPhone. The paid Developer Program is not needed.

## Setup

After cloning:

```bash
git config core.hooksPath .githooks          # the pre-commit secret scan
deploy/security-scan.sh install-tools        # pinned, checksum-verified gitleaks, into .tools/
cd ios && xcodegen generate                  # creates ios/LittleSteps.xcodeproj (git-ignored)
```

Then open `ios/LittleSteps.xcodeproj` in Xcode, or use the commands in [ios/README.md](ios/README.md). To install on your iPhone, follow its "Install on your iPhone" section: `export DEVELOPMENT_TEAM=<your team id>` first, and never commit the team ID.

## Development

**Build and test.** The commands are in [ios/README.md](ios/README.md). In short: `xcodegen generate`, then `xcodebuild test` on the `LittleSteps` scheme and an iPhone simulator. The `LittleStepsTour` scheme is the scripted UI walk.

**Architecture rules.** Layers, data, AI and privacy rules are in the [iPhone spine](.specs/planning-artifacts/architecture/architecture-little-steps-2026-12-22/ARCHITECTURE-SPINE.md) (AD-1 to AD-21). `ArchitectureTests` checks two of them on every test run: `Domain` imports only Foundation, and no feature names another feature's types.

**Theme.** Design tokens live in `Shared/Theme`; see [ios/LittleSteps/Shared/README.md](ios/LittleSteps/Shared/README.md).

**Logging.** Use the `Log` categories (`ios/LittleSteps/Services/Log.swift`). Values are private by default. Free text a Caregiver typed goes in `CaregiverText`, and text the model wrote goes in `AIText`; both print as `[redacted]`.

**Repository scripts.**

```bash
deploy/check-actions.sh                      # every GitHub Action pinned to a commit SHA
deploy/check-records.sh origin/main          # this branch carries its changelog and security report
deploy/security-scan.sh secrets              # gitleaks on the staged change (the pre-commit hook runs it)
deploy/release-notes.sh shell-tests          # all deploy/tests/*.test.sh, counts for the release note
shellcheck deploy/*.sh deploy/tests/*.sh .githooks/*
```

**Security scan.** Every commit is scanned for leaked secrets, and CI scans the whole history. There are no third-party Swift packages; adding one needs a review record. Details are in [security/README.md](security/README.md).

**Branches, commits and finishing a story.** The rules are in [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md).

**BMAD setup.** How BMAD is installed and customized here, and the files to carry over to a new workspace, are in [docs/bmad-setup.md](docs/bmad-setup.md).

## Continuous integration

`.github/workflows/ci.yml` runs on every push and pull request, on free GitHub-hosted runners, in three parallel jobs. Every step has a name, so a failed run says what failed.

| Job | Runs |
|---|---|
| Checks (action pinning, shellcheck, records) | `deploy/check-actions.sh`, `shellcheck`, `deploy/check-records.sh` (pull requests only), and the tests of the repository scripts (`check-actions`, `ci-workflow`, `check-records`, `ios-project`, `release-notes`) |
| Secret scan (commit history) | the pinned gitleaks (checksum verified), then `deploy/security-scan.sh secrets` over the whole history |
| iOS (xcodegen, xcodebuild test) | pull requests and `main` only (see CONTRIBUTING); on GitHub's `xcode-27` image: XcodeGen from its pinned release (checksum verified), `xcodegen generate`, then the unit tests on the first available iPhone simulator |

- **Secrets:** none are needed. CI never signs or installs the app.
- **Adding or updating an action:** pin it to the full commit SHA of the release (`gh api repos/<owner>/<repo>/commits/<tag> -q .sha`) and put the version in a comment after it. `deploy/check-actions.sh` fails on a tag or branch.
- **Run the same checks locally:** the commands under "Repository scripts" above, and the test command in [ios/README.md](ios/README.md).
- **Branch protection** is a repository setting, not code. `main` requires a pull request and all three jobs before merge; the repository owner can bypass it in an emergency. Change it under Settings, Branches.

## Release

How a story or epic is finished is in [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md).

| Step | Status |
|---|---|
| Per story: changelog and security report, pull request squash-merged to `main` | in use |
| Per epic: release note in `docs/release-notes/`, generated by `deploy/release-notes.sh <epic>`, then tag `epic-NN` | in use (steps in [docs/release-notes/README.md](docs/release-notes/README.md)) |
| App Store or TestFlight | not planned for v1; the app is installed from Xcode with a free Apple account |

## Deployment

There is no server to deploy. The app is installed on a phone from a Mac (see [ios/README.md](ios/README.md)). With a free Apple account the install lasts 7 days; installing again keeps the data. To roll back, check out an earlier commit and install again: the data stays, as long as no newer schema version has already migrated it (spine AD-13).

## Layout

```text
ios/                the iPhone app: project.yml, LittleSteps/ (App, Domain, Models, Services, Features, Shared, Resources),
                    LittleStepsTests/, LittleStepsTour/; see ios/README.md
deploy/             repository scripts: security-scan.sh (secrets), check-actions.sh, check-records.sh, release-notes.sh, and their tests
security/           how the secret scan works
.githooks/          git hooks (pre-commit runs the secret scan)
.github/            issue templates and the CI workflow (workflows/ci.yml)
.specs/, .ideas/    product and design specs, input brief and project context
.tools/             pinned gitleaks installed by the security scan (git-ignored)
build/              generated output: scan summary, test result bundles, device builds (git-ignored)
docs/               contributing policies, architecture, BMAD setup, changelogs, security reports, release notes
AGENTS.md           instructions for AI coding agents (CLAUDE.md points to it)
```

## Versions

| Tool | Version | Where it is set |
|---|---|---|
| Xcode | 27 (iOS 27 SDK) | the `xcode-27` CI image; locally, your Xcode |
| Swift | 6 language mode | `ios/project.yml` (`SWIFT_VERSION`) |
| iOS deployment target | 27.0 | `ios/project.yml` |
| XcodeGen | 2.48.0 in CI | `.github/workflows/ci.yml` (version and checksum) |
| gitleaks | 8.30.1 | `deploy/security-scan.sh` (version and checksums) |
