#!/usr/bin/env bash
# Reset the demo data (Story 25.5).
#
#   deploy/dev-seed.sh --reset    delete the seeded demo Families and Caregivers, seed them again, and exit
#
# Runs the backend (./mvnw spring-boot:run, profile local) against the database in deploy/local.env, with
# LS_DEMO_RESET=true: the app deletes the seeded Families (the database cascade removes their rows), seeds again
# and exits without starting a web server. Nothing but the seeded rows is touched.
# It refuses, changing nothing, unless the demo flag is on: LS_DEMO=true in the environment or in deploy/local.env.
# Start the database first (deploy/dev-up.sh). Needs Java 25 (JAVA_HOME), like the IDE run.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
ENV_FILE="$SCRIPT_DIR/local.env"

# clean_value RAW: strip CR, a trailing " # comment" and surrounding quotes (as dev-up.sh does).
clean_value() {
  local v="${1%$'\r'}"
  v="$(printf '%s' "$v" | sed -e 's/[[:space:]]#.*$//' -e 's/[[:space:]]*$//')"
  case "$v" in
    \"*\") v="${v#\"}"; v="${v%\"}" ;;
    \'*\') v="${v#\'}"; v="${v%\'}" ;;
  esac
  printf '%s\n' "$v"
}

# env_value KEY: the environment wins, then deploy/local.env.
env_value() {
  local key="$1" line
  if [ -n "${!key:-}" ]; then echo "${!key}"; return; fi
  [ -f "$ENV_FILE" ] || return 0
  line="$(grep -E "^${key}=" "$ENV_FILE" | tail -n 1 || true)"
  if [ -n "$line" ]; then clean_value "${line#*=}"; fi
}

usage() {
  echo "usage: deploy/dev-seed.sh --reset" >&2
  exit 2
}

main() {
  local reset=0 arg demo key value
  for arg in "$@"; do
    case "$arg" in
      --reset) reset=1 ;;
      *) usage ;;
    esac
  done
  [ "$reset" -eq 1 ] || usage

  # Only "true" or "false": Spring and Vite read other spellings differently, so the label could silently go.
  demo="$(env_value LS_DEMO)"
  case "$demo" in
    true | false | "") ;;
    *)
      echo "dev-seed: refused, LS_DEMO must be true or false (found: $demo). Nothing was changed." >&2
      exit 1
      ;;
  esac
  if [ "$demo" != "true" ]; then
    echo "dev-seed: refused, the demo flag is off. Nothing was changed." >&2
    echo "  fix: set LS_DEMO=true in deploy/local.env (or the environment), then run it again" >&2
    exit 1
  fi
  if [ ! -f "$ENV_FILE" ]; then
    echo "dev-seed: deploy/local.env is missing. Start the stack first: deploy/dev-up.sh" >&2
    exit 1
  fi

  # The backend reads these names (application-local.properties); LS_DB_HOST stays localhost on the host.
  for key in LS_POSTGRES_PORT LS_POSTGRES_DB LS_POSTGRES_USER LS_POSTGRES_PASSWORD; do
    value="$(env_value "$key")"
    if [ -z "$value" ]; then
      echo "dev-seed: $key is not set in deploy/local.env" >&2
      exit 1
    fi
    export "$key=$value"
  done

  # The database is the one in local.env on this machine: a stray LS_DB_HOST or SPRING_DATASOURCE_* in the shell
  # would point the reset at another database.
  export LS_DB_HOST=localhost
  for key in $(compgen -e | grep '^SPRING_DATASOURCE_' || true); do unset "$key"; done

  echo "dev-seed: resetting the demo data (profile local, database on localhost:${LS_POSTGRES_PORT})"
  export LS_DEMO=true LS_DEMO_RESET=true
  cd "$ROOT/backend"
  ./mvnw -B -q spring-boot:run -Dspring-boot.run.profiles=local
  echo "dev-seed: demo data reset"
}

main "$@"
