#!/usr/bin/env bash
# shellcheck disable=SC2001  # sed prefixes every line of the captured output
# Guards .github/workflows/ci.yml against losing a required step (Story 1.8; the iOS job since Story 26.1).
# Plain bash, no network. Test hook: LS_CI_FILE (default: the repository's ci.yml).
#   deploy/tests/ci-workflow.test.sh

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CI="${LS_CI_FILE:-$HERE/../../.github/workflows/ci.yml}"
README="$HERE/../../README.md"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0; fail=0
# has NAME FILE REGEX: the file contains a line matching REGEX
has() {
  if grep -Eq -- "$3" "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1 (no line matches: $3)"; fi
}
# lacks NAME FILE REGEX
lacks() {
  if grep -Eq -- "$3" "$2"; then fail=$((fail + 1)); echo "FAIL $1 (found: $3)"; else pass=$((pass + 1)); echo "ok   $1"; fi
}

[ -f "$CI" ] || { echo "FAIL missing $CI"; exit 1; }

has "runs on push" "$CI" '^  push:'
has "runs on pull request" "$CI" '^  pull_request:'
has "iOS: runs on pull requests and main only (#238)" "$CI" "if: github.event_name == 'pull_request' \|\| github.ref == 'refs/heads/main'"
has "scripts: the records check runs on pull requests only" "$CI" "if: github.event_name == 'pull_request'"
has "scripts: the records check runs" "$CI" 'run: deploy/check-records.sh "origin/.BASE_REF"'
has "scripts: the records check has the full history" "$CI" 'fetch-depth: 0'
has "scripts: the records check tests run" "$CI" 'deploy/tests/check-records.test.sh'
has "shellcheck on deploy and hooks" "$CI" 'shellcheck deploy/\*\.sh .*\.githooks/\*'
has "action pinning check" "$CI" 'run: deploy/check-actions\.sh'
has "secret scan of the history" "$CI" 'run: deploy/security-scan\.sh secrets$'
has "secret scan reads the history in CI" "$CI" 'LS_SECRETS_SCOPE: history'
has "scan test overrides are refused" "$CI" 'these LS_\* test hooks are set'
lacks "no web jobs after #199 (backend, frontend, dependency or image scans)" "$CI" 'mvnw|npm |scan backend|scan frontend|scan images|docker|dhi\.io login'
if [ -e "$HERE/../../.github/workflows/nightly-e2e.yml" ]; then fail=$((fail + 1)); echo "FAIL the nightly browser workflow still exists (#199)"; else pass=$((pass + 1)); echo "ok   the nightly browser workflow is gone (#199)"; fi
has "read-only token" "$CI" '^  contents: read'
lacks "only GitHub-hosted free runners" "$CI" 'runs-on:[[:space:]]*(self-hosted|.*(large|xlarge|-[0-9]+-core))'
has "iOS: the job exists with its required name" "$CI" '^    name: iOS \(xcodegen, xcodebuild test\)$'
has "iOS: runs on the hosted Xcode 27 image" "$CI" '^    runs-on: xcode-27$'
has "iOS: XcodeGen is pinned to a version" "$CI" 'XCODEGEN_VERSION: "[0-9]+\.[0-9]+\.[0-9]+"'
has "iOS: XcodeGen checksum is pinned" "$CI" 'XCODEGEN_SHA256: [0-9a-f]{64}$'
has "iOS: the download is checked against it" "$CI" 'shasum -a 256 --check'
has "iOS: the project is generated" "$CI" 'run: xcodegen generate$'
has "iOS: the unit tests run" "$CI" 'xcodebuild test -project LittleSteps\.xcodeproj -scheme LittleSteps '
has "iOS: no signing in CI" "$CI" 'CODE_SIGNING_ALLOWED=NO'
lacks "iOS: XcodeGen is never installed unpinned" "$CI" 'brew install'
lacks "iOS: no team ID in CI" "$CI" 'DEVELOPMENT_TEAM'
has "the iOS project checks run" "$CI" 'deploy/tests/ios-project\.test\.sh'
has "the release-note checks run" "$CI" 'deploy/tests/release-notes\.test\.sh'
has "README shows the status badge" "$README" 'actions/workflows/ci\.yml/badge\.svg'

# Every step has a name, so a failure says what failed.
unnamed="$(awk '
  /^      - / { if (open && !named) print NR; open = 1; named = ($0 ~ /^      - name:/) ; next }
  /^    [a-z]/ { if (open && !named) print NR; open = 0 }
  /^  [a-z]/ { if (open && !named) print NR; open = 0 }
  END { if (open && !named) print NR }' "$CI")"
if [ -z "$unnamed" ]; then pass=$((pass + 1)); echo "ok   every step has a name"; else fail=$((fail + 1)); echo "FAIL steps without a name near line(s): $unnamed"; fi

# Negative: the checks above really fail when a step is removed (skipped in the nested run).
if [ -z "${LS_CI_NESTED:-}" ]; then
  grep -v 'deploy/security-scan.sh secrets' "$CI" > "$TMP/ci.yml"
  if LS_CI_NESTED=1 LS_CI_FILE="$TMP/ci.yml" "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
    fail=$((fail + 1)); echo "FAIL a workflow without the secret scan still passes"
  else
    pass=$((pass + 1)); echo "ok   a workflow without the secret scan fails"
  fi
  grep -v 'xcodebuild test -project LittleSteps' "$CI" > "$TMP/ci-noios.yml"
  if LS_CI_NESTED=1 LS_CI_FILE="$TMP/ci-noios.yml" "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
    fail=$((fail + 1)); echo "FAIL a workflow without the iOS tests still passes"
  else
    pass=$((pass + 1)); echo "ok   a workflow without the iOS tests fails"
  fi
  sed 's/shasum -a 256 --check/true/' "$CI" > "$TMP/ci-nocheck.yml"
  if LS_CI_NESTED=1 LS_CI_FILE="$TMP/ci-nocheck.yml" "${BASH_SOURCE[0]}" >/dev/null 2>&1; then
    fail=$((fail + 1)); echo "FAIL a workflow that skips the XcodeGen checksum still passes"
  else
    pass=$((pass + 1)); echo "ok   a workflow that skips the XcodeGen checksum fails"
  fi
fi

echo; echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
