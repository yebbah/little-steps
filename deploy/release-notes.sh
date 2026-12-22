#!/usr/bin/env bash
# shellcheck disable=SC2012,SC2016,SC2086  # ls|head picks one file; backticks are Markdown; set -- splits a number list on purpose
# Epic release notes (Story 1.9; iPhone inputs since Story 26.1, spine AD-21).
#
#   deploy/release-notes.sh <epic>            create docs/release-notes/epic-NN-<slug>.md from TEMPLATE.md,
#                                             pre-filled from git, ios/project.yml and the latest reports.
#                                             Refuses to overwrite an existing note unless --force is given.
#   deploy/release-notes.sh check <file>      fail if the secret scan did not pass, a test failed, or (Status: done)
#                                             a TODO(author) remains or a story spec of the epic (spec-<epic>-*.md)
#                                             has a status other than done.
#                                             --strict applies the "done" rules whatever the Status line says,
#                                             and also fails when the note's Commit hash is not on main (#101).
#   deploy/release-notes.sh tag <epic>        run the strict check, then tag HEAD `epic-NN` (local; push it yourself).
#   deploy/release-notes.sh shell-tests       run deploy/tests/*.test.sh and write build/test-reports/shell-tests.tsv
#                                             (suite, passed, failed, seconds) for the next generated note.
#
# Reads (all optional; a missing input becomes a TODO(author) line, never a silent zero):
#   build/security/summary.txt                              deploy/security-scan.sh secrets
#   build/test-reports/LittleSteps.xcresult                 xcodebuild test -resultBundlePath (ios/README.md),
#                                                           read with `xcrun xcresulttool get test-results`
#   build/test-reports/shell-tests.tsv                      this script, shell-tests
#   ios/project.yml                                         Swift packages (none expected, AD-20)
# The note compares with the newest epic-* tag reachable from HEAD (the iPhone build order is not numeric).
# Test hooks: LS_ROOT, LS_EPICS_DIR, LS_SPECS_DIR, LS_MAIN_REF, LS_XCRESULT_SUMMARY_JSON, LS_XCRESULT_TESTS_JSON
# (files standing in for the two xcresulttool outputs).

set -euo pipefail
shopt -u patsub_replacement 2>/dev/null || true   # bash 5.2: keep & and \ in titles literal

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="${LS_ROOT:-$(cd "$SCRIPT_DIR/.." && pwd)}"
EPICS_DIR="${LS_EPICS_DIR:-$ROOT/.specs/planning-artifacts/epics}"
SPECS_DIR="${LS_SPECS_DIR:-$ROOT/.specs/implementation-artifacts}"
MAIN_REF="${LS_MAIN_REF:-main}"
NOTES_DIR="$ROOT/docs/release-notes"
TEMPLATE="$NOTES_DIR/TEMPLATE.md"
SEC_DIR="$ROOT/build/security"
TODO='TODO(author)'

die() { echo "release-notes: $*" >&2; exit 1; }
need() { command -v "$1" >/dev/null || die "$1 is required"; }

epic_number() { # arg -> two digits
  [[ "$1" =~ ^[0-9]+$ ]] || die "epic must be a number, got '$1'"
  printf '%02d' "$((10#$1))"
}

# ---- generation ---------------------------------------------------------------------------
# Each section function writes its Markdown to "$W/<NAME>".

sec_stories() { # epic file
  local n="$1" file="$2" key title cl rp summary line
  : > "$W/STORIES"
  while IFS= read -r line; do
    key="${line#\#\#\# Story }"; title="${key#*: }"; key="${key%%:*}"
    local dash="${key//./-}"
    cl="$(ls "$ROOT"/docs/changelogs/story-"$dash"-*.md 2>/dev/null | head -1 || true)"
    rp="$(ls "$ROOT"/docs/security-reports/story-"$dash"-*.md 2>/dev/null | head -1 || true)"
    if [ -n "$cl" ]; then
      summary="$(awk '/^## Summary/{f=1;next} f&&/^#/{exit} f&&NF{print;exit}' "$cl")"
      [ -n "$summary" ] || summary="$TODO: summarise this story."
      printf -- '- **Story %s, %s.** %s ([changelog](../changelogs/%s)%s)\n' "$key" "$title" "$summary" "$(basename "$cl")" \
        "$([ -n "$rp" ] && printf ', [security report](../security-reports/%s)' "$(basename "$rp")")" >> "$W/STORIES"
    else
      printf -- '- **Story %s, %s.** %s no changelog exists yet.\n' "$key" "$title" "$TODO" >> "$W/STORIES"
    fi
  done < <(grep -E "^### Story ${n#0}\.[0-9]+:" "$file" || true)
  [ -s "$W/STORIES" ] || echo "- $TODO: no stories found in the epic file." > "$W/STORIES"
}

sec_changes() {
  local out
  out="$(git -C "$ROOT" log --no-merges --format='- `%h` %s' "$RANGE" 2>/dev/null || true)"
  [ -n "$out" ] || out="- $TODO: no commits found in $RANGE."
  printf '%s\n' "$out" > "$W/COMMITS"
}

sec_integration() {
  # Every VersionedSchema declaration added since the base, in a new file or an existing one.
  local added
  added="$(git -C "$ROOT" diff -U0 "$BASE_REF" HEAD -- ios/LittleSteps/Models 2>/dev/null | awk '
    /^\+\+\+ b\// { file = substr($0, 7); next }
    /^\+/ && match($0, /(enum|struct|class)[[:space:]]+[A-Za-z0-9_]+[[:space:]]*:[[:space:]]*VersionedSchema/) {
      decl = substr($0, RSTART, RLENGTH); n = split(decl, w, /[[:space:]:]+/)
      printf "- `%s` in `%s`\n", w[2], file
    }' || true)"
  if [ -n "$added" ]; then printf '%s\n' "$added" > "$W/SCHEMAS"
  else echo "None in this epic." > "$W/SCHEMAS"; fi

  if git -C "$ROOT" diff --quiet "$BASE_REF" HEAD -- ios/project.yml 2>/dev/null; then
    echo "\`ios/project.yml\` is unchanged in this epic." > "$W/PROJECT"
  else
    echo "\`ios/project.yml\` changed in this epic: run \`xcodegen generate\` after pulling. $TODO: say what changed (targets, settings, version)." > "$W/PROJECT"
  fi
}

# Swift packages named in ios/project.yml (top-level packages: key). Prints "None." or one line per package.
packages_list() {
  local f="$ROOT/ios/project.yml" rows
  [ -f "$f" ] || { echo "$TODO: no ios/project.yml"; return; }
  rows="$(awk '/^packages:/{f=1;next} /^[^ #]/{f=0} f&&/^  [A-Za-z0-9_.-]+:[ ]*$/{gsub(/[ :]/,"");print}' "$f")"
  if [ -n "$rows" ]; then printf '%s\n' "$rows" | sed 's/^/- WARNING: Swift package /; s/$/ (needs a review record, AD-20)/'
  else echo "None."; fi
}

sec_security() {
  local sum="$SEC_DIR/summary.txt" out="$W/SECURITY" date tool res
  if [ ! -f "$sum" ]; then
    {
      echo "- $TODO: no build/security/summary.txt. Run deploy/security-scan.sh secrets, then regenerate this note with --force."
      echo "- Secret scan result: $TODO"
    } > "$out"
  else
    date="$(sed -n -E 's/^Secret scan (.+)$/\1/p' "$sum" | head -1)"
    tool="$(grep -E '^gitleaks [0-9.]+' "$sum" | head -1)"
    res="$(grep -E '^RESULT:' "$sum" | head -1 | sed -E 's/^RESULT: *([A-Z]+).*/\1/')"
    {
      echo "- Scan date: ${date:-$TODO: no date in summary.txt}. Tool: ${tool:-$TODO: tool version not found}."
      echo "- Secret scan result: ${res:-$TODO: no RESULT line}."
    } > "$out"
  fi
  {
    echo "- Rule: gitleaks on every commit (pre-commit hook) and on the whole history in CI; no bypass."
    echo
    echo "Third-party Swift packages:"
    echo
    packages_list
    echo
    echo "Story security reports:"
    echo
    local r any=0
    for r in "$ROOT"/docs/security-reports/story-"${EPIC_N#0}"-*.md; do
      [ -e "$r" ] || continue
      any=1; echo "- [$(basename "$r" .md)](../security-reports/$(basename "$r"))"
    done
    [ "$any" = 1 ] || echo "- $TODO: no story security reports found."
  } >> "$out"
}

# xcresult_json summary|tests -> the xcresulttool JSON, or nothing when there is no result bundle.
xcresult_json() {
  local hook bundle="$ROOT/build/test-reports/LittleSteps.xcresult"
  case "$1" in summary) hook="${LS_XCRESULT_SUMMARY_JSON:-}" ;; tests) hook="${LS_XCRESULT_TESTS_JSON:-}" ;; esac
  if [ -n "$hook" ]; then cat "$hook" 2>/dev/null; return 0; fi
  [ -d "$bundle" ] || return 0
  xcrun xcresulttool get test-results "$1" --path "$bundle" --compact 2>/dev/null || true
}

# suite_result NAME -> Passed, Failed, ... for a test suite node with that name, or nothing.
suite_result() {
  printf '%s' "$TESTS_JSON" | jq -r --arg n "$1" '[.. | objects | select(.nodeType? == "Test Suite" and .name? == $n) | .result] | first // empty' 2>/dev/null || true
}

sec_quality_tests() {
  local summary arch line
  summary="$(xcresult_json summary)"
  TESTS_JSON="$(xcresult_json tests)"
  if ! printf '%s' "$summary" | jq -e '.totalTestCount | numbers' >/dev/null 2>&1; then summary=""; fi
  {
    echo "| Check | Result |"; echo "|---|---|"
    echo "| Build warnings (xcodebuild) | $TODO: record the warning count |"
    arch="$(suite_result ArchitectureTests)"
    case "$arch" in
      Passed) echo "| Layer rules (ArchitectureTests, AD-1) | PASS |" ;;
      "")     echo "| Layer rules (ArchitectureTests, AD-1) | $TODO: no ArchitectureTests result in the result bundle |" ;;
      *)      echo "| Layer rules (ArchitectureTests, AD-1) | FAIL ($arch) |" ;;
    esac
  } > "$W/QUALITY"

  {
    echo "| Suite | Tests | Failed | Skipped | Duration |"; echo "|---|---|---|---|---|"
    local tp=0 tf=0 ts=0 td=0 st
    if [ -n "$summary" ]; then
      line="$(printf '%s' "$summary" | jq -r '[.totalTestCount, .failedTests, .skippedTests,
        (((.finishTime // 0) - (.startTime // 0)) * 10 | round / 10),
        ((.devicesAndConfigurations // [])[0].device | if . then "\(.deviceName), iOS \(.osVersion)" else "simulator" end)] | @tsv')"
      IFS=$'\t' read -r t f k d dev <<< "$line"
      echo "| Unit tests (xcodebuild, $dev) | $t | $f | $k | ${d}s |"
      tp=$((tp+t)); tf=$((tf+f)); ts=$((ts+k)); td="$(awk "BEGIN{print $td+$d}")"
    else echo "| Unit tests (xcodebuild) | $TODO: no build/test-reports/LittleSteps.xcresult, run the test command in ios/README.md | | | |"; fi
    st="$ROOT/build/test-reports/shell-tests.tsv"
    if [ -f "$st" ]; then
      while IFS=$'\t' read -r suite p f s; do
        [[ "$p" =~ ^[0-9]+$ && "$f" =~ ^[0-9]+$ && "$s" =~ ^[0-9]+$ ]] || { echo "| Shell: ${suite:-?} | $TODO: malformed row in shell-tests.tsv | | | |"; continue; }
        echo "| Shell: $suite | $((p+f)) | $f | 0 | ${s}s |"; tp=$((tp+p+f)); tf=$((tf+f)); td="$(awk "BEGIN{print $td+$s}")"
      done < "$st"
    else echo "| Shell suites (deploy/tests) | $TODO: run deploy/release-notes.sh shell-tests | | | |"; fi
    echo "| **Full suite** | **$tp** | **$tf** | **$ts** | **${td}s** |"
  } > "$W/SUITE"

  {
    echo "New test files in this epic (added since $BASE_LABEL):"
    echo
    local added
    added="$(git -C "$ROOT" diff --name-only --diff-filter=A "$BASE_REF" HEAD -- ':(glob)deploy/tests/*.test.sh' ':(glob)ios/LittleStepsTests/**/*.swift' ':(glob)ios/LittleStepsTour/**/*.swift' 2>/dev/null | grep -v '/fixtures/' || true)"
    if [ -n "$added" ]; then printf '%s\n' "$added" | sed 's/^/- `/; s/$/`/'; else echo "- $TODO: no new test files found."; fi
    echo
    echo "| Kind | Count |"; echo "|---|---|"
    echo "| New positive tests | $TODO: count of new happy-path tests |"
    echo "| New negative tests | $TODO: count of new failure and rejection tests |"
    echo
    echo "Full non-regression suite (all tests, this commit):"
    echo
    cat "$W/SUITE"
    echo
    echo "Commands: the \`xcodebuild test\` command in \`ios/README.md\`, \`deploy/release-notes.sh shell-tests\`. The \`LittleStepsTour\` UI walk is run separately and recorded under Changes when it changed."
  } > "$W/TESTS"
}

sec_known() {
  local out
  out="$(grep -E '^- #[0-9]+' "$ROOT/.specs/implementation-artifacts/deferred-work.md" 2>/dev/null || true)"
  printf '%s\n' "${out:-None.}" > "$W/KNOWN_ISSUES"
}

fill_template() { # template out
  local line key
  : > "$2"
  while IFS= read -r line || [ -n "$line" ]; do
    if [[ "$line" =~ ^\{\{([A-Z_]+)\}\}$ ]]; then
      key="${BASH_REMATCH[1]}"
      cat "$W/$key" >> "$2"
    else
      line="${line//\{\{EPIC_NUM\}\}/$EPIC_N}"; line="${line//\{\{EPIC_TITLE\}\}/$EPIC_TITLE}"
      line="${line//\{\{DATE\}\}/$(date -u +%Y-%m-%d)}"; line="${line//\{\{HEAD\}\}/$HEAD_SHORT}"
      line="${line//\{\{BASE\}\}/$BASE_LABEL}"
      printf '%s\n' "$line" >> "$2"
    fi
  done < "$1"
}

cmd_generate() {
  need jq; need git
  local n force=0 file out
  n="$(epic_number "$1")"; [ "${2:-}" = "--force" ] && force=1
  EPIC_N="$n"
  file="$(ls "$EPICS_DIR"/epic-"$n"-*.md 2>/dev/null | head -1 || true)"
  [ -n "$file" ] || die "no epic file epic-$n-*.md in $EPICS_DIR"
  local slug
  slug="$(basename "$file" .md)"
  EPIC_TITLE="$(awk '/^---$/{n++;next} n==1&&/^title:/{sub(/^title:[ ]*/,"");gsub(/^["\047]|["\047]$/,"");print;exit}' "$file")"
  [ -n "$EPIC_TITLE" ] || die "$file has no title: line in its front matter"
  [ -f "$TEMPLATE" ] || die "missing $TEMPLATE"
  out="$NOTES_DIR/$slug.md"
  if [ -e "$out" ] && [ "$force" = 0 ]; then die "$out exists; use --force to regenerate (this discards edits)"; fi

  # The newest epic-* tag reachable from HEAD (other than this epic's own), else the start of the repository.
  local prev
  prev="$(git -C "$ROOT" describe --tags --abbrev=0 --match 'epic-[0-9]*' --exclude "epic-$n" HEAD 2>/dev/null || true)"
  if [ -n "$prev" ]; then
    BASE_REF="$prev"; BASE_LABEL="tag \`$prev\`"; RANGE="$prev..HEAD"
  else
    BASE_REF=4b825dc642cb6eb9a060e54bf8d69288fbee4904; BASE_LABEL="the start of the repository"; RANGE="HEAD"
  fi
  if [ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]; then
    echo "release-notes: warning: uncommitted changes; the note describes commits only (generate from a clean tree)" >&2
  fi
  HEAD_SHORT="$(git -C "$ROOT" rev-parse --short HEAD)"

  W="$(mktemp -d)"; trap 'rm -rf "$W"' EXIT
  sec_stories "$n" "$file"; sec_changes; sec_integration; sec_security; sec_quality_tests; sec_known
  mkdir -p "$NOTES_DIR"
  fill_template "$TEMPLATE" "$out"
  echo "release-notes: wrote ${out#"$ROOT"/} ($(grep -c "$TODO" "$out" || true) TODO(author) to resolve)"
}

# ---- check --------------------------------------------------------------------------------
cmd_check() {
  local file="" strict=0 a status fails=0 todos
  for a in "$@"; do case "$a" in --strict) strict=1 ;; *) file="$a" ;; esac; done
  if [ -z "$file" ] || [ ! -f "$file" ]; then die "usage: release-notes.sh check [--strict] <note.md>"; fi
  local orig="$file" tmp
  tmp="$(mktemp)"
  # CRLF tolerated; HTML comments (the template's own instructions) are not content.
  tr -d '\r' < "$orig" | awk '/<!--/{c=1} !c{print} /-->/{c=0}' > "$tmp"; file="$tmp"
  fail() { echo "FAIL $1"; fails=$((fails + 1)); }

  status="$(sed -n -E 's/^Status: *(draft|done) *$/\1/p' "$file" | head -1)"
  [ -n "$status" ] || fail "no 'Status: draft' or 'Status: done' line"
  [ "$strict" = 1 ] && status="done"

  local h
  for h in Summary "New features" Changes "Integration notes" Security "Code quality" "Test results" "Known issues"; do
    grep -q "^## $h\$" "$file" || fail "missing section '## $h'"
  done

  grep -qE '^- Secret scan result: PASS\.' "$file" || fail "the secret scan result is not PASS"

  local row suitefail
  row="$(grep -E '^\| \*\*Full suite\*\*' "$file" | head -1)"
  suitefail="$(printf '%s' "$row" | awk -F'|' '{gsub(/[* ]/,"",$4); print $4}')"
  [ -n "$row" ] || fail "no 'Full suite' row in Test results"
  [ -z "$row" ] || [ "$suitefail" = 0 ] || fail "the full suite has $suitefail failed tests"
  grep -qE 'ArchitectureTests, AD-1\) \| FAIL' "$file" && fail "the layer rules (ArchitectureTests) failed"
  todos="$(grep -c 'TODO(author)' "$file" || true)"
  if [ "$todos" -gt 0 ]; then
    if [ "$status" = "done" ]; then
      fail "$todos TODO(author) remain:"; grep -n 'TODO(author)' "$file" | sed 's/^/     line /' | cut -c1-140
    else echo "note: $todos TODO(author) remain (allowed while Status is draft)"; fi
  fi
  # Bookkeeping (#101): a done note needs every story spec of its epic done, and a strict check needs the
  # note's Commit on main. Missing evidence fails; it is never read as "nothing to check".
  if [ "$status" = "done" ]; then
    local epic spec specs=0 st
    # The title line ("# Release note: Epic 02, ...") names the epic; the file name is the fallback.
    epic="$(sed -n -E 's/^# Release note: Epic 0*([0-9]+).*$/\1/p' "$file" | head -1)"
    [ -n "$epic" ] || epic="$(basename "$orig" | sed -n -E 's/^epic-0*([0-9]+)-.*$/\1/p')"
    if [ -z "$epic" ]; then fail "cannot tell which epic the note is for (no 'Release note: Epic NN' title, no epic-NN file name)"
    else
      for spec in "$SPECS_DIR"/spec-"$epic"-*.md; do
        [ -f "$spec" ] || continue
        specs=$((specs + 1))
        st="$(awk 'NR==1 && $0!="---"{exit} NR>1 && $0=="---"{exit} /^status:/{print; exit}' "$spec" | sed -E "s/^status: *//; s/^['\"]//; s/['\"] *$//; s/ *$//")"
        [ "$st" = "done" ] || fail "story spec $(basename "$spec") has status '${st:-missing}', must be done"
      done
      [ "$specs" -gt 0 ] || fail "no story specs spec-$epic-*.md found in ${SPECS_DIR#"$ROOT"/}"
    fi
  fi
  if [ "$strict" = 1 ]; then
    local hash
    hash="$(sed -n -E 's/^\| Commit \| *([0-9a-f]{7,40}) *\|.*$/\1/p' "$file" | head -1)"
    if [ -z "$hash" ]; then fail "no 'Commit' row with a commit hash"
    elif ! git -C "$ROOT" merge-base --is-ancestor "$hash" "$MAIN_REF" 2>/dev/null; then
      fail "the Commit '$hash' is not a commit on $MAIN_REF; replace it with the squash commit"
    fi
  fi
  rm -f "$tmp"
  if [ "$fails" -gt 0 ]; then echo "release-notes check: FAILED ($fails)"; return 1; fi
  echo "release-notes check: OK ($status)"
}

cmd_tag() {
  local n slug file
  n="$(epic_number "$1")"
  file="$(ls "$NOTES_DIR"/epic-"$n"-*.md 2>/dev/null | head -1 || true)"
  [ -n "$file" ] || die "no release note for epic $n; run deploy/release-notes.sh $((10#$n))"
  [ -z "$(git -C "$ROOT" status --porcelain -- . 2>/dev/null)" ] || die "uncommitted changes; commit the finished note first"
  cmd_check --strict "$file" || die "the release note does not pass the check; not tagging"
  slug="epic-$n"
  git -C "$ROOT" rev-parse -q --verify "refs/tags/$slug" >/dev/null && die "tag $slug already exists"
  git -C "$ROOT" tag -a "$slug" -m "Epic $((10#$n)) closed" HEAD
  echo "release-notes: tagged $(git -C "$ROOT" rev-parse --short HEAD) as $slug (local; push with: git push origin $slug)"
}

cmd_shell_tests() {
  local out="$ROOT/build/test-reports/shell-tests.tsv" t s e p f log rc=0
  mkdir -p "$(dirname "$out")"; : > "$out"
  for t in "$ROOT"/deploy/tests/*.test.sh; do
    s=$SECONDS
    log="$(bash "$t" 2>&1)" || rc=1
    e=$((SECONDS - s))
    p="$(printf '%s\n' "$log" | grep -c '^ok' || true)"
    f="$(printf '%s\n' "$log" | grep -c '^FAIL' || true)"
    if [ "$f" = 0 ] && ! bash -n "$t" 2>/dev/null; then f=1; fi
    printf '%s\t%s\t%s\t%s\n' "$(basename "$t" .test.sh)" "$p" "$f" "$e" >> "$out"
    echo "$(basename "$t"): $p passed, $f failed, ${e}s"
  done
  return "$rc"
}

case "${1:-}" in
  ""|-h|--help) sed -n '2,15p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; [ -n "${1:-}" ] ;;
  check) shift; cmd_check "$@" ;;
  tag) shift; [ "$#" -ge 1 ] || die "usage: release-notes.sh tag <epic>"; cmd_tag "$1" ;;
  shell-tests) cmd_shell_tests ;;
  *) cmd_generate "$@" ;;
esac
