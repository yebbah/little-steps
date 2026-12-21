#!/usr/bin/env bash
# Tests for deploy/dev-seed.sh (Story 25.5). Plain bash, no framework, no network.
# Uses a stub backend/mvnw in a temp copy of the repo: it never starts the backend or touches a database.
#   deploy/tests/dev-seed.test.sh

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEPLOY="$HERE/.."
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

pass=0; fail=0
# check NAME EXPECTED_EXIT PATTERN COMMAND...   (pattern is matched against stdout and stderr)
check() {
  local name="$1" want="$2" pattern="$3"; shift 3
  local out code
  out="$("$@" 2>&1)"; code=$?
  if [ "$code" -eq "$want" ] && echo "$out" | tr "\n" " " | grep -Eq -- "$pattern"; then
    pass=$((pass + 1)); echo "ok   $name"
  else
    fail=$((fail + 1)); echo "FAIL $name (exit $code, wanted $want, pattern: $pattern)"; printf "%s\n" "$out" | while IFS= read -r l; do echo "     | $l"; done
  fi
}
assert() {
  local name="$1"; shift
  if "$@"; then pass=$((pass + 1)); echo "ok   $name"; else fail=$((fail + 1)); echo "FAIL $name"; fi
}

export STUB_LOG="$TMP/mvnw.log"

new_repo() { # NAME [LS_DEMO LINE] -> a repo copy with a stub backend/mvnw and a local.env
  local r="$TMP/$1"
  mkdir -p "$r/deploy" "$r/backend"
  cp "$DEPLOY/dev-seed.sh" "$DEPLOY/local.env.example" "$r/deploy/"
  cp "$DEPLOY/local.env.example" "$r/deploy/local.env"
  if [ -n "${2:-}" ]; then sed -i.bak "s/^LS_DEMO=.*/$2/" "$r/deploy/local.env"; fi
  cat > "$r/backend/mvnw" <<'STUB'
#!/usr/bin/env bash
{
  echo "mvnw $*"
  echo "cwd $(basename "$PWD")"
  echo "LS_DEMO=${LS_DEMO:-unset} LS_DEMO_RESET=${LS_DEMO_RESET:-unset}"
  echo "db $LS_POSTGRES_PORT $LS_POSTGRES_DB $LS_POSTGRES_USER ${LS_POSTGRES_PASSWORD:+password-set}"
  echo "host ${LS_DB_HOST:-unset} datasource ${SPRING_DATASOURCE_URL:-unset} ${SPRING_DATASOURCE_USERNAME:-unset}"
} >> "$STUB_LOG"
exit "${STUB_MVNW_EXIT:-0}"
STUB
  chmod +x "$r/backend/mvnw"
  echo "$r"
}

# seed REPO ARGS... (ENV=VALUE arguments are environment)
run_seed() {
  local r="$1"; shift
  local envs=() args=() a
  for a in "$@"; do case "$a" in *=*) envs+=("$a") ;; *) args+=("$a") ;; esac; done
  ( cd "$TMP" && env -u LS_DEMO -u LS_DEMO_RESET ${envs[@]+"${envs[@]}"} "$r/deploy/dev-seed.sh" ${args[@]+"${args[@]}"} )
}

# ---- refuses unless the demo flag is on -------------------------------------------------------
R="$(new_repo flag-off)"; : > "$STUB_LOG"
check "flag off in local.env: refuses with a message, exit 1" 1 "refused, the demo flag is off.*LS_DEMO=true" run_seed "$R" --reset
assert "flag off: the backend was not started" test ! -s "$STUB_LOG"

R="$(new_repo flag-false-env)"; : > "$STUB_LOG"
check "LS_DEMO=false in the environment: refuses" 1 "refused, the demo flag is off" run_seed "$R" --reset LS_DEMO=false
assert "LS_DEMO=false: the backend was not started" test ! -s "$STUB_LOG"

R="$(new_repo flag-missing)"; sed -i.bak '/^LS_DEMO=/d' "$R/deploy/local.env"; : > "$STUB_LOG"
check "LS_DEMO not set anywhere: refuses" 1 "refused, the demo flag is off" run_seed "$R" --reset
assert "LS_DEMO missing: the backend was not started" test ! -s "$STUB_LOG"

for v in True TRUE 1 yes; do
  R="$(new_repo "flag-$v" "LS_DEMO=$v")"; : > "$STUB_LOG"
  check "LS_DEMO=$v in local.env: refused, only true or false is accepted" 1 "LS_DEMO must be true or false \\(found: $v\\)" run_seed "$R" --reset
  assert "LS_DEMO=$v: the backend was not started" test ! -s "$STUB_LOG"
done
R="$(new_repo flag-env-one)"; : > "$STUB_LOG"
check "LS_DEMO=1 in the environment: refused" 1 "LS_DEMO must be true or false" run_seed "$R" --reset LS_DEMO=1
assert "LS_DEMO=1 in the environment: the backend was not started" test ! -s "$STUB_LOG"

# ---- runs the reset through the backend -------------------------------------------------------
R="$(new_repo flag-on-file 'LS_DEMO=true')"; : > "$STUB_LOG"
check "flag on in local.env: runs the reset" 0 "resetting the demo data.*demo data reset" run_seed "$R" --reset
assert "runs spring-boot:run with profile local from backend/" bash -c "grep -q 'mvnw .*spring-boot:run -Dspring-boot.run.profiles=local' '$STUB_LOG' && grep -q '^cwd backend' '$STUB_LOG'"
assert "turns the demo flag and the reset on for the app" grep -q "LS_DEMO=true LS_DEMO_RESET=true" "$STUB_LOG"
assert "passes the database settings from local.env" grep -q "^db 5432 littlesteps littlesteps password-set" "$STUB_LOG"

R="$(new_repo flag-on-env)"; : > "$STUB_LOG"
check "LS_DEMO=true in the environment (local.env says false): runs" 0 "demo data reset" run_seed "$R" --reset LS_DEMO=true
assert "the environment flag reaches the app" grep -q "LS_DEMO=true LS_DEMO_RESET=true" "$STUB_LOG"

R="$(new_repo port)" ; sed -i.bak 's/^LS_POSTGRES_PORT=.*/LS_POSTGRES_PORT=6543/' "$R/deploy/local.env"; : > "$STUB_LOG"
check "uses the port from local.env" 0 "localhost:6543" run_seed "$R" --reset LS_DEMO=true
assert "port 6543 reaches the app" grep -q "^db 6543 " "$STUB_LOG"

R="$(new_repo crlf)"; printf 'LS_DEMO="true" # on\r\n' >> "$R/deploy/local.env"; : > "$STUB_LOG"
check "quotes, CR and a comment in local.env are read" 0 "demo data reset" run_seed "$R" --reset

R="$(new_repo failing 'LS_DEMO=true')"; : > "$STUB_LOG"
check "a failing backend run fails the script" 1 "" run_seed "$R" --reset STUB_MVNW_EXIT=1

R="$(new_repo stray-db 'LS_DEMO=true')"; : > "$STUB_LOG"
check "a stray database host or datasource in the shell: still runs" 0 "demo data reset" run_seed "$R" --reset \
  LS_DB_HOST=elsewhere SPRING_DATASOURCE_URL=jdbc:postgresql://elsewhere/db SPRING_DATASOURCE_USERNAME=someone
assert "the reset goes to localhost and no SPRING_DATASOURCE_* reaches the app" grep -q "^host localhost datasource unset unset" "$STUB_LOG"

# ---- other cases ------------------------------------------------------------------------------
R="$(new_repo usage 'LS_DEMO=true')"; : > "$STUB_LOG"
check "no argument: usage, exit 2" 2 "usage: deploy/dev-seed.sh --reset" run_seed "$R"
check "unknown argument: usage, exit 2" 2 "usage: deploy/dev-seed.sh --reset" run_seed "$R" --nuke
assert "usage: the backend was not started" test ! -s "$STUB_LOG"

R="$(new_repo no-env 'LS_DEMO=true')"; rm "$R/deploy/local.env"; : > "$STUB_LOG"
check "no local.env: asks to start the stack first, nothing run" 1 "local.env is missing" run_seed "$R" --reset LS_DEMO=true
assert "no local.env: the backend was not started" test ! -s "$STUB_LOG"

echo
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
