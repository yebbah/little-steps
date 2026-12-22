# security

How LittleSteps keeps secrets and unreviewed code out of the repository (SPEC supply-chain constraint, spine AD-20). The scan is `deploy/security-scan.sh`.

The dependency and container-image scans (Grype, Syft, CISA KEV, `exceptions.yaml`) belonged to the retired web stack and were removed in Story 26.1; they are kept under the tag `archive/web-stack`.

## Blocking rule

- **Secrets.** gitleaks (pinned, checksum verified, configuration in `deploy/gitleaks.toml`) scans the staged change before every commit (`.githooks/pre-commit`) and the whole commit history in CI. Any finding blocks the commit or the pull request. Output is redacted, so a found value is never printed. There is no exception file: a real secret is removed and rotated; a false positive is fixed in `deploy/gitleaks.toml` with a narrow allow rule, in its own reviewed pull request.
- **Signing identifiers.** A team ID, Apple ID or device ID is never committed; `deploy/tests/ios-project.test.sh` fails on a team ID in `ios/`.
- **Third-party code.** The app has no Swift packages. Adding one needs a review record (purpose, licence, maintainers, exact pinned version) in the story's security report first; the epic's release note lists every package.
- **CI tools.** Every tool CI downloads (gitleaks, XcodeGen) and every GitHub Action is pinned by version and checksum or commit SHA.

## Run it

```bash
git config core.hooksPath .githooks     # once per clone: the pre-commit scan
deploy/security-scan.sh install-tools   # once: gitleaks into .tools/
deploy/security-scan.sh secrets         # the staged change, by hand
LS_SECRETS_SCOPE=history deploy/security-scan.sh secrets   # the whole history, as CI does
```

Each run writes `build/security/summary.txt` (date, gitleaks version, result), which the story's security report and the epic's release note quote.
