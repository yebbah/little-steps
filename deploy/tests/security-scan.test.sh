#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2015  # sed prefixes output lines; 'A && pass || fail' is a deliberate test idiom where pass cannot fail
# Tests for deploy/security-scan.sh (the secret scan). Plain bash, no framework.
# The download cases stub curl; the live cases run the pinned gitleaks on throwaway git repositories.
#
#   deploy/tests/security-scan.test.sh
#
# Needs the tool: deploy/security-scan.sh install-tools

set -uo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCAN="$HERE/../security-scan.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0; fail=0; out=""; code=0

# check NAME EXPECTED_EXIT PATTERN COMMAND...   (PATTERN is a grep -E pattern on combined output)
check() {
  local name="$1" want="$2" pattern="$3"; shift 3
  out="$("$@" 2>&1)"; code=$?
  if [ "$code" -eq "$want" ] && echo "$out" | tr "\n" " " | grep -Eq -- "$pattern"; then
    pass=$((pass + 1)); echo "ok   $name"
  else
    fail=$((fail + 1)); echo "FAIL $name (exit $code, wanted $want, pattern: $pattern)"; echo "$out" | sed 's/^/     | /'
  fi
}

# ---- commands ----------------------------------------------------------------------------------
check "an unknown command is refused" 1 "unknown command: scan" "$SCAN" scan
check "the retired web scans are gone" 1 "unknown command: run" "$SCAN" run
check "help lists only secrets and install-tools" 0 "secrets.*install-tools" "$SCAN" --help
if "$SCAN" --help | grep -qE 'grype|syft|KEV|exceptions.yaml'; then fail=$((fail + 1)); echo "FAIL help still mentions the web scan tools"; else pass=$((pass + 1)); echo "ok   help no longer mentions grype, syft, KEV or exceptions"; fi
check "a missing tool gives one install step" 1 "Run: deploy/security-scan.sh install-tools" env LS_TOOLS_DIR="$TMP/no-tools" "$SCAN" secrets

# download_file: a 5xx from the release host is retried; a permanent failure stops after the last attempt (#165).
download_check() { # FAILS -> prints the exit status, the number of curl calls and the file content
  rm -f "$TMP/dl.out" "$TMP/curl-calls"
  ( FAKE_CURL_FAILS="$1"; export LS_DOWNLOAD_PAUSE=0
    # Stands in for curl (download_file runs it in a command substitution, so calls are counted in a file):
    # fails the first FAKE_CURL_FAILS calls with a 504, then writes the --output file.
    # shellcheck disable=SC2329  # called by download_file, which is evaluated below
    curl() {
      local out n
      n=$(( $(cat "$TMP/curl-calls" 2>/dev/null || echo 0) + 1 )); echo "$n" > "$TMP/curl-calls"
      while [ $# -gt 0 ]; do [ "$1" = "--output" ] && out="$2"; shift; done
      if [ "$n" -le "$FAKE_CURL_FAILS" ]; then echo "curl: (22) The requested URL returned error: 504" >&2; return 22; fi
      echo payload > "$out"
    }
    eval "$(awk '/^download_file\(\) \{/,/^}/' "$SCAN")"
    download_file "https://example.invalid/x.tar.gz" "$TMP/dl.out" 2>/dev/null; rc=$?
    echo "status=$rc calls=$(cat "$TMP/curl-calls") file=$(cat "$TMP/dl.out" 2>/dev/null || echo none)" )
}
check "download_file: first try works, one call" 0 "status=0 calls=1 file=payload" download_check 0
check "download_file: two 504s then success is retried and installed" 0 "status=0 calls=3 file=payload" download_check 2
check "download_file: three 504s then success on the last attempt" 0 "status=0 calls=4 file=payload" download_check 3
check "download_file: always failing stops after 4 attempts" 0 "status=1 calls=4 file=none" download_check 99
# ---- live (real pinned gitleaks) ---------------------------------------------------------------
if env LS_ROOT="$TMP" "$SCAN" secrets 2>&1 | grep -q "missing tool"; then
  fail=$((fail + 1)); echo "FAIL live cases need the tool. Run: deploy/security-scan.sh install-tools"
else
  new_root() { local r="$TMP/root-$RANDOM"; mkdir -p "$r"; echo "$r"; }
  # Staged fake secret in a throwaway repository. The key is assembled here, never stored.
  R="$(new_root)"; git -C "$R" init -q; git -C "$R" config user.email t@example.com; git -C "$R" config user.name t
  echo "clean" > "$R/readme.txt"; git -C "$R" add readme.txt
  check "staged clean file passes" 0 "PASS\] secrets" env LS_ROOT="$R" "$SCAN" secrets
  KEY="AKIA""IOSFODNN7EXAMPLQ"
  printf 'aws_access_key_id = %s\naws_secret_access_key = %s\n' "$KEY" "wJalrXUtnFEMI/K7MDENG/bPxRfiCYzZpLmNqRsT" > "$R/config.txt"
  git -C "$R" add config.txt
  check "staged fake secret blocks" 1 "FAIL\] secrets" env LS_ROOT="$R" "$SCAN" secrets
  out="$(LS_ROOT="$R" "$SCAN" secrets 2>&1)"
  if echo "$out" | grep -q "wJalrXUtnFEMI"; then fail=$((fail + 1)); echo "FAIL the secret value leaked into the output"; else pass=$((pass + 1)); echo "ok   no secret value in the output"; fi

  # History scope (CI): nothing staged, the secret sits in a commit.
  R="$(new_root)"; git -C "$R" init -q; git -C "$R" config user.email t@example.com; git -C "$R" config user.name t
  echo "clean" > "$R/readme.txt"; git -C "$R" add readme.txt; git -C "$R" commit -q -m clean
  check "history scope: clean history passes" 0 "PASS\] secrets: commit history clean" env LS_ROOT="$R" LS_SECRETS_SCOPE=history "$SCAN" secrets
  printf 'aws_access_key_id = %s\naws_secret_access_key = %s\n' "$KEY" "wJalrXUtnFEMI/K7MDENG/bPxRfiCYzZpLmNqRsT" > "$R/config.txt"
  git -C "$R" add config.txt; git -C "$R" commit -q -m leak
  check "history scope: a committed secret blocks" 1 "FAIL\] secrets: gitleaks found a secret in the commit history" env LS_ROOT="$R" LS_SECRETS_SCOPE=history "$SCAN" secrets
  check "an unknown secrets scope is refused, not treated as staged" 1 "LS_SECRETS_SCOPE must be staged or history" env LS_ROOT="$R" LS_SECRETS_SCOPE=History "$SCAN" secrets
  git clone -q --depth 1 "file://$R" "$R-shallow" 2>/dev/null
  check "history scope refuses a shallow clone" 1 "needs the full history" env LS_ROOT="$R-shallow" LS_SECRETS_SCOPE=history "$SCAN" secrets
  check "staged scope (default) ignores a committed secret" 0 "PASS\] secrets: staged changes clean" env LS_ROOT="$R" "$SCAN" secrets
  # The summary file the release note reads.
  R="$(new_root)"; git -C "$R" init -q; echo "clean" > "$R/readme.txt"; git -C "$R" add readme.txt
  check "no argument runs the staged secret scan" 0 "PASS\] secrets: staged changes clean" env LS_ROOT="$R" "$SCAN"
  grep -q "^RESULT: PASS$" "$R/build/security/summary.txt" && grep -q "^gitleaks [0-9]" "$R/build/security/summary.txt" \
    && { pass=$((pass + 1)); echo "ok   ... and summary.txt records the version and PASS"; } || { fail=$((fail + 1)); echo "FAIL summary.txt missing or incomplete after a pass"; }
  printf 'aws_access_key_id = %s\naws_secret_access_key = %s\n' "$KEY" "wJalrXUtnFEMI/K7MDENG/bPxRfiCYzZpLmNqRsT" > "$R/config.txt"; git -C "$R" add config.txt
  LS_ROOT="$R" "$SCAN" secrets >/dev/null 2>&1
  grep -q "^RESULT: FAIL$" "$R/build/security/summary.txt" && ! grep -q "wJalrXUtnFEMI" "$R/build/security/summary.txt" \
    && { pass=$((pass + 1)); echo "ok   a failed scan replaces the summary with FAIL, no secret value in it"; } || { fail=$((fail + 1)); echo "FAIL summary.txt after a failed scan"; }

  # The real git hook: a throwaway repo with the hook enabled, committing through git itself.
  H="$(new_root)"; git -C "$H" init -q; git -C "$H" config user.email t@example.com; git -C "$H" config user.name t
  mkdir -p "$H/deploy" "$H/.githooks"
  cp "$HERE/../security-scan.sh" "$HERE/../gitleaks.toml" "$H/deploy/"
  cp "$HERE/../../.githooks/pre-commit" "$H/.githooks/"
  git -C "$H" config core.hooksPath .githooks
  TOOLS_REAL="$(cd "$HERE/../.." && pwd)/.tools"
  echo "clean" > "$H/readme.txt"; git -C "$H" add -A
  check "hook: a clean commit goes through" 0 "PASS\] secrets" env LS_TOOLS_DIR="$TOOLS_REAL" git -C "$H" commit -m "clean"
  printf 'aws_access_key_id = %s\naws_secret_access_key = %s\n' "AKIA""IOSFODNN7EXAMPLQ" "wJalrXUtnFEMI/K7MDENG/bPxRfiCYzZpLmNqRsT" > "$H/config.txt"
  git -C "$H" add config.txt
  before="$(git -C "$H" rev-parse HEAD)"
  check "hook: a commit with a staged secret is blocked" 1 "FAIL\] secrets" env LS_TOOLS_DIR="$TOOLS_REAL" git -C "$H" commit -m "secret"
  [ "$(git -C "$H" rev-parse HEAD)" = "$before" ] && { pass=$((pass + 1)); echo "ok   ... and HEAD did not move"; } || { fail=$((fail + 1)); echo "FAIL the blocked commit was created"; }
fi

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
