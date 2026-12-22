#!/usr/bin/env bash
# Secret scan (spine AD-20): the single entry point run by .githooks/pre-commit and by CI.
#
#   deploy/security-scan.sh                same as `secrets`
#   deploy/security-scan.sh secrets        gitleaks on staged changes only (LS_SECRETS_SCOPE=history: the commit
#                                          history, set by CI where nothing is staged)
#   deploy/security-scan.sh install-tools  download the pinned gitleaks, verify its checksum
#
# Each run writes build/security/summary.txt (date, gitleaks version, result) for the epic release note.
# There is no switch that skips the scan. Never commit with --no-verify.
# The dependency and image scans of the retired web stack were removed in Story 26.1 (archive/web-stack).
#
# Test hooks (used by deploy/tests): LS_ROOT, LS_TOOLS_DIR, LS_DOWNLOAD_PAUSE.

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${LS_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
TOOLS_DIR="${LS_TOOLS_DIR:-$SCRIPT_DIR/../.tools}"
OUT_DIR="$ROOT/build/security"

# ---- pinned tool --------------------------------------------------------------------------
GITLEAKS_VERSION=8.30.1

# SHA-256 of each release archive, copied from the publisher's checksums file.
sha256_for() {
  case "$1" in
    gitleaks_8.30.1_darwin_arm64.tar.gz) echo b40ab0ae55c505963e365f271a8d3846efbc170aa17f2607f13df610a9aeb6a5 ;;
    gitleaks_8.30.1_darwin_x64.tar.gz)  echo dfe101a4db2255fc85120ac7f3d25e4342c3c20cf749f2c20a18081af1952709 ;;
    gitleaks_8.30.1_linux_arm64.tar.gz) echo e4a487ee7ccd7d3a7f7ec08657610aa3606637dab924210b3aee62570fb4b080 ;;
    gitleaks_8.30.1_linux_x64.tar.gz)   echo 551f6fc83ea457d62a0d98237cbad105af8d557003051f41f3e7ca7b3f2470eb ;;
    *) return 1 ;;
  esac
}

die() { echo "security-scan: $*" >&2; exit 1; }

platform() {
  case "$(uname -s)" in Darwin) OS=darwin ;; Linux) OS=linux ;; *) die "unsupported OS $(uname -s)" ;; esac
  case "$(uname -m)" in arm64|aarch64) ARCH=arm64 ;; x86_64|amd64) ARCH=amd64 ;; *) die "unsupported CPU $(uname -m)" ;; esac
}

tool_bin() { # name version -> path of the pinned binary
  echo "$TOOLS_DIR/$1-$2/$1"
}

require_tool() {
  [ -x "$(tool_bin gitleaks "$GITLEAKS_VERSION")" ] || die "missing tool gitleaks. Run: deploy/security-scan.sh install-tools"
}

# download_file URL DEST : curl with up to 4 attempts and growing pauses. A 5xx from GitHub releases is
# usually brief (#165). The checksum check that follows is unchanged. LS_DOWNLOAD_PAUSE sets the pause unit (s).
download_file() {
  local url="$1" dest="$2" attempt err=""
  for attempt in 1 2 3 4; do
    if err="$(curl --fail --silent --show-error --location --output "$dest" "$url" 2>&1)"; then return 0; fi
    [ "$attempt" -lt 4 ] || break
    echo "download attempt $attempt of 4 failed ($err); retrying" >&2
    sleep $((attempt * ${LS_DOWNLOAD_PAUSE:-5}))
  done
  echo "download failed after 4 attempts: $url ($err)" >&2
  return 1
}

install_one() { # name version
  local name="$1" version="$2" arch="$ARCH" file url expected actual dir tmp
  [ "$name" = gitleaks ] && [ "$arch" = amd64 ] && arch=x64
  file="${name}_${version}_${OS}_${arch}.tar.gz"
  expected="$(sha256_for "$file")" || die "no pinned checksum for $file"
  dir="$TOOLS_DIR/$name-$version"
  if [ -x "$dir/$name" ]; then echo "$name $version already installed"; return; fi
  url="https://github.com/gitleaks/gitleaks/releases/download/v$version/$file"
  tmp="$(mktemp -d)"
  echo "downloading $file"
  if ! download_file "$url" "$tmp/$file"; then
    rm -rf "$tmp"; die "download failed: $url"
  fi
  if command -v shasum >/dev/null 2>&1; then
    actual="$(shasum -a 256 "$tmp/$file" | awk '{print $1}')"
  else
    actual="$(sha256sum "$tmp/$file" | awk '{print $1}')"
  fi
  if [ "$actual" != "$expected" ]; then
    rm -rf "$tmp"
    die "checksum mismatch for $file (expected $expected, got $actual). Not installed."
  fi
  mkdir -p "$dir"
  tar -xzf "$tmp/$file" -C "$dir" "$name"
  rm -rf "$tmp"
  echo "$name $version installed, checksum verified"
}

cmd_install_tools() {
  platform
  mkdir -p "$TOOLS_DIR"
  install_one gitleaks "$GITLEAKS_VERSION"
}

# write_summary RESULT-LINE EXIT-CODE : build/security/summary.txt for deploy/release-notes.sh.
write_summary() {
  mkdir -p "$OUT_DIR"
  {
    echo "Secret scan $(date -u +%Y-%m-%dT%H:%M:%SZ)"
    echo "gitleaks $GITLEAKS_VERSION"
    echo "$1"
    if [ "$2" = 0 ]; then echo "RESULT: PASS"; else echo "RESULT: FAIL"; fi
  } > "$OUT_DIR/summary.txt"
}

# ---- scan ---------------------------------------------------------------------------------
cmd_secrets() {
  require_tool
  cd "$ROOT"
  git rev-parse --git-dir >/dev/null 2>&1 || die "not a git repository: $ROOT"
  local gitleaks scope="staged changes"
  gitleaks="$(tool_bin gitleaks "$GITLEAKS_VERSION")"
  local args=(git --config "$SCRIPT_DIR/gitleaks.toml" --redact --no-banner --log-level warn)
  # CI sets LS_SECRETS_SCOPE=history: nothing is staged there, so scan the commits instead.
  case "${LS_SECRETS_SCOPE:-staged}" in
    history)
      scope="commit history"
      # A shallow clone would silently scan less than the whole history.
      [ "$(git rev-parse --is-shallow-repository)" = false ] \
        || die "LS_SECRETS_SCOPE=history needs the full history (checkout with fetch-depth: 0)" ;;
    staged) args+=(--pre-commit --staged) ;;
    *) die "LS_SECRETS_SCOPE must be staged or history, not '${LS_SECRETS_SCOPE}'" ;;
  esac
  local result rc=0
  if env -u GITLEAKS_CONFIG -u GITLEAKS_CONFIG_TOML "$gitleaks" "${args[@]}" "$ROOT"; then
    result="[PASS] secrets: $scope clean"
  else
    result="[FAIL] secrets: gitleaks found a secret in the $scope (values redacted above)"
    rc=1
  fi
  echo "$result"
  write_summary "$result" "$rc"
  return "$rc"
}

case "${1:-secrets}" in
  secrets)       cmd_secrets ;;
  install-tools) cmd_install_tools ;;
  -h|--help|help) sed -n '2,/^set -euo/p' "$0" | sed '$d' ;;
  *)             die "unknown command: $1 (try --help)" ;;
esac
