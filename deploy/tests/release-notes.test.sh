#!/usr/bin/env bash
# shellcheck disable=SC2001  # sed prefixes every line of the captured output
# Tests for deploy/release-notes.sh. Plain bash, no framework, no network: a throwaway git repo
# holds the fixture epic, reports and tags.
#   deploy/tests/release-notes.test.sh

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$HERE/../release-notes.sh"
TEMPLATE_SRC="$HERE/../../docs/release-notes/TEMPLATE.md"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
# The script itself runs `git tag -a`, which needs an identity; CI runners have none.
export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

pass=0; fail=0
# check NAME EXPECTED_EXIT PATTERN COMMAND...
check() {
  local name="$1" want="$2" pattern="$3"; shift 3
  local out code
  out="$("$@" 2>&1)"; code=$?
  if [ "$code" -eq "$want" ] && echo "$out" | tr "\n" " " | grep -Eq -- "$pattern"; then
    pass=$((pass + 1)); echo "ok   $name"
  else
    fail=$((fail + 1)); echo "FAIL $name (exit $code, wanted $want, pattern: $pattern)"; echo "$out" | sed 's/^/     | /'
  fi
}
# has NAME FILE PATTERN : the generated note contains the pattern
has() { # NAME FILE PATTERN (line-based, so ^ and $ anchors work)
  if grep -Eq -- "$3" "$2"; then pass=$((pass + 1)); echo "ok   $1"; else fail=$((fail + 1)); echo "FAIL $1 (not found: $3)"; fi
}
hasnt() { # NAME FILE PATTERN
  if grep -Eq -- "$3" "$2"; then fail=$((fail + 1)); echo "FAIL $1 (found: $3)"; else pass=$((pass + 1)); echo "ok   $1"; fi
}

git_q() { git -C "$R" -c user.email=t@example.com -c user.name=t -c commit.gpgsign=false -c tag.gpgsign=false "$@"; }

# make_repo DIR : a fixture repo with epic 1 (two stories), one changelog and report, an iOS project, reports
make_repo() {
  R="$1"; mkdir -p "$R"/{ios/LittleSteps/Models,docs/release-notes,docs/changelogs,docs/security-reports,.specs/planning-artifacts/epics,.specs/implementation-artifacts,build/security,build/test-reports}
  git init -q -b main "$R"
  echo 'build/' > "$R/.gitignore"
  cp "$TEMPLATE_SRC" "$R/docs/release-notes/TEMPLATE.md"
  cat > "$R/.specs/planning-artifacts/epics/epic-01-first-epic.md" <<'EOT'
---
epic: 1
title: First epic
---
# Epic 1: First epic
### Story 1.1: Scaffold
### Story 1.2: Scan
EOT
  cat > "$R/.specs/planning-artifacts/epics/epic-02-second-epic.md" <<'EOT'
---
title: Second epic
---
### Story 2.1: Tokens
EOT
  local s
  for s in 1-1-scaffold 1-2-scan 2-1-tokens; do
    printf -- "---\ntitle: 'Story %s'\nstatus: 'done'\n---\n# body\nstatus: not frontmatter\n" "${s%%-*}.${s#*-}" > "$R/.specs/implementation-artifacts/spec-$s.md"
  done
  printf '# Changelog\n\n## Summary\n\nAdds the scaffold.\n\n## Added\n' > "$R/docs/changelogs/story-1-1-scaffold.md"
  printf '# Security report\n' > "$R/docs/security-reports/story-1-1-scaffold.md"
  printf 'name: App\nsettings:\n  base:\n    SWIFT_VERSION: "6.0"\ntargets:\n  App:\n    type: application\n' > "$R/ios/project.yml"
  printf 'import SwiftData\nenum AppSchemaV1: VersionedSchema {}\n' > "$R/ios/LittleSteps/Models/Schema.swift"
  printf -- '- #56  2026-12-04  A deferred item  (origin #28, Story 1.3)\n' > "$R/.specs/implementation-artifacts/deferred-work.md"
  scan_ok "$R"
  git_q add -A >/dev/null; git_q commit -qm "feat: first" >/dev/null
}

# scan_ok DIR : a passing secret scan summary
scan_ok() {
  mkdir -p "$1/build/security"
  printf 'Secret scan 2026-12-22T10:00:00Z\ngitleaks 8.30.1\n[PASS] secrets: staged changes clean\nRESULT: PASS\n' > "$1/build/security/summary.txt"
}

# Stand-ins for `xcrun xcresulttool get test-results summary|tests` (the shapes Xcode 27 prints).
cat > "$TMP/summary.json" <<'EOT'
{"devicesAndConfigurations":[{"device":{"deviceName":"iPhone 18 Pro","osVersion":"27.2","platform":"iOS Simulator"},"failedTests":0,"passedTests":13,"skippedTests":1}],
 "expectedFailures":0,"failedTests":0,"passedTests":13,"skippedTests":1,"totalTestCount":14,"result":"Passed","startTime":1000.0,"finishTime":1008.5}
EOT
cat > "$TMP/tests.json" <<'EOT'
{"testNodes":[{"name":"LittleSteps","nodeType":"Test Plan","result":"Passed","children":[{"name":"LittleStepsTests","nodeType":"Unit test bundle","result":"Passed",
 "children":[{"name":"ArchitectureTests","nodeType":"Test Suite","result":"Passed"},{"name":"RedactedTextTests","nodeType":"Test Suite","result":"Passed"}]}]}]}
EOT
export LS_XCRESULT_SUMMARY_JSON="$TMP/summary.json" LS_XCRESULT_TESTS_JSON="$TMP/tests.json"

NOTE() { echo "$R/docs/release-notes/epic-01-first-epic.md"; }
rn() { LS_ROOT="$R" "$SCRIPT" "$@"; }

# ---- generation: positive ----------------------------------------------------------------
make_repo "$TMP/a"; R="$TMP/a"
printf 'ios-project\t14\t0\t2\n' > "$R/build/test-reports/shell-tests.tsv"
check "generate epic 1" 0 "wrote docs/release-notes/epic-01-first-epic.md" rn 1
N="$(NOTE)"
has "title from the epic file" "$N" "Epic 01, First epic"
has "story entry uses the changelog summary" "$N" "Story 1\.1, Scaffold\.\*\* Adds the scaffold\."
has "story links its security report" "$N" "story-1-1-scaffold\.md\)\)"
has "story without changelog is a TODO" "$N" "Story 1\.2, Scan\.\*\* TODO\(author\)"
has "commits listed" "$N" "feat: first"
has "no epic tag: compares with repo start" "$N" "the start of the repository"
has "new versioned schema listed" "$N" "AppSchemaV1\` in \`ios/LittleSteps/Models/Schema\.swift"
has "project change flagged" "$N" "ios/project.yml\` changed in this epic"
has "scan date and tool" "$N" "2026-12-22T10:00:00Z\. Tool: gitleaks 8\.30\.1"
has "scan result" "$N" "^- Secret scan result: PASS\.$"
has "no Swift packages" "$N" "^None\.$"
has "story security reports linked" "$N" "\[story-1-1-scaffold\]"
has "layer rules result" "$N" "ArchitectureTests, AD-1\) \| PASS"
has "unit test counts with the device" "$N" "Unit tests \(xcodebuild, iPhone 18 Pro, iOS 27\.2\) \| 14 \| 0 \| 1 \| 8\.5s"
has "shell suite counts" "$N" "Shell: ios-project \| 14 \| 0 \| 0 \| 2s"
has "full suite total" "$N" "Full suite\*\* \| \*\*28\*\* \| \*\*0\*\* \| \*\*1\*\* \| \*\*10\.5s\*\*"
has "known issues from the index" "$N" "#56  2026-12-04  A deferred item"
has "starts as draft" "$N" "^Status: draft$"
hasnt "no web stack inputs" "$N" "JaCoCo|Vitest|surefire|KEV|compose|Docker"
hasnt "no unfilled placeholder" "$N" "\{\{[A-Z_]+\}\}"
hasnt "no absolute local path" "$N" "/Users/|/home/|/private/"

# ---- generation: negative ----------------------------------------------------------------
check "refuses to overwrite" 1 "exists; use --force" rn 1
check "--force regenerates" 0 "wrote" rn 1 --force
check "non-numeric epic" 1 "must be a number" rn one
check "unknown epic" 1 "no epic file epic-09" rn 9
check "no scan summary gives a TODO, not a PASS" 0 "wrote" env LS_ROOT="$R" bash -c "rm -rf '$R/build/security'; '$SCRIPT' 1 --force"
has "missing summary flagged" "$N" "no build/security/summary.txt"
has "missing scan result is not PASS" "$N" "Secret scan result: TODO\(author\)"
check "no result bundle gives a TODO, not a zero" 0 "wrote" env LS_XCRESULT_SUMMARY_JSON= LS_XCRESULT_TESTS_JSON= LS_ROOT="$R" "$SCRIPT" 1 --force
has "missing result bundle flagged" "$N" "no build/test-reports/LittleSteps.xcresult"
scan_ok "$R"
rn 1 --force >/dev/null 2>&1

# ---- next epic: base is the newest epic tag, whatever its number ----------------------------
git_q tag epic-01
printf 'import SwiftData\nenum AppSchemaV2: VersionedSchema {}\n' > "$R/ios/LittleSteps/Models/SchemaV2.swift"
printf 'enum AppSchemaV3 : VersionedSchema {}\n' >> "$R/ios/LittleSteps/Models/Schema.swift"
git_q add -A >/dev/null; git_q commit -qm "feat: second" >/dev/null
check "generate epic 2" 0 "epic-02-second-epic.md" rn 2
N2="$R/docs/release-notes/epic-02-second-epic.md"
has "only the new schema listed" "$N2" "AppSchemaV2\` in \`ios/LittleSteps/Models/SchemaV2\.swift"
has "a schema added to an existing file is listed" "$N2" "AppSchemaV3\` in \`ios/LittleSteps/Models/Schema\.swift"
hasnt "old schema not repeated" "$N2" "AppSchemaV1"
has "unchanged project noted" "$N2" "ios/project.yml\` is unchanged"
has "commits since the previous tag" "$N2" "feat: second"
hasnt "earlier commits excluded" "$N2" "feat: first"
has "compared with the tag" "$N2" "tag \`epic-01\`"

# ---- check ---------------------------------------------------------------------------------
check "draft with TODOs passes" 0 "OK \(draft\)" rn check "$N"
sed 's/^Status: draft/Status: done/' "$N" > "$TMP/done.md"
check "done with TODOs fails" 1 "TODO\(author\) remain.*FAILED" rn check "$TMP/done.md"
check "--strict ignores a draft status" 1 "TODO\(author\) remain" rn check --strict "$N"
sed 's/TODO(author)[^|]*//' "$TMP/done.md" > "$TMP/clean.md"
check "finished note passes" 0 "OK \(done\)" rn check "$TMP/clean.md"
sed 's/Secret scan result: PASS/Secret scan result: FAIL/' "$TMP/clean.md" > "$TMP/scanfail.md"
check "failed scan fails" 1 "secret scan result is not PASS" rn check "$TMP/scanfail.md"
check "failed scan fails even for a draft" 1 "secret scan result is not PASS" rn check "$(sed 's/^Status: done/Status: draft/' "$TMP/scanfail.md" > "$TMP/scanfaild.md"; echo "$TMP/scanfaild.md")"
grep -v '^- Secret scan result' "$TMP/clean.md" > "$TMP/noscan.md"
check "missing scan line fails" 1 "secret scan result is not PASS" rn check "$TMP/noscan.md"
sed 's/^## Known issues/## Other/' "$TMP/clean.md" > "$TMP/nosec.md"
check "missing section fails" 1 "missing section '## Known issues'" rn check "$TMP/nosec.md"
grep -v '^Status:' "$TMP/clean.md" > "$TMP/nostatus.md"
check "missing Status line fails" 1 "no 'Status" rn check "$TMP/nostatus.md"
check "check without a file" 1 "usage" rn check
check "check with a missing file" 1 "usage" rn check "$TMP/none.md"

sed 's/^| \*\*Full suite\*\* | \*\*\([0-9]*\)\*\* | \*\*0\*\*/| **Full suite** | **\1** | **3**/' "$TMP/clean.md" > "$TMP/suitefail.md"
check "failed tests in the suite fail the check" 1 "full suite has 3 failed" rn check "$TMP/suitefail.md"
sed 's/ArchitectureTests, AD-1) | PASS/ArchitectureTests, AD-1) | FAIL (Failed)/' "$TMP/clean.md" > "$TMP/archfail.md"
check "failed layer rules fail the check" 1 "layer rules \(ArchitectureTests\) failed" rn check "$TMP/archfail.md"
sed 's/$/\r/' "$TMP/clean.md" > "$TMP/crlf.md"
# ---- check: bookkeeping (#101) -------------------------------------------------------------
SP="$R/.specs/implementation-artifacts"
sed -i.bak "s/^status: 'done'/status: 'in-review'/" "$SP/spec-1-2-scan.md"; rm -f "$SP/spec-1-2-scan.md.bak"
check "a story spec that is not done fails a done note" 1 "spec-1-2-scan.md has status 'in-review'.*FAILED" rn check "$TMP/clean.md"
check "a story spec that is not done fails --strict too" 1 "spec-1-2-scan.md has status 'in-review'" rn check --strict "$TMP/clean.md"
sed 's/^Status: done/Status: draft/' "$TMP/clean.md" > "$TMP/cleand.md"
check "a draft note skips the story spec check" 0 "OK \(draft\)" rn check "$TMP/cleand.md"
sed -i.bak "s/^status: 'in-review'/status: 'done'/" "$SP/spec-1-2-scan.md"; rm -f "$SP/spec-1-2-scan.md.bak"
check "all story specs done passes again" 0 "OK \(done\)" rn check "$TMP/clean.md"
printf -- "---\ntitle: 'Story 1.2'\n---\n" > "$SP/spec-1-2-scan.md"
check "a story spec with no status fails" 1 "spec-1-2-scan.md has status 'missing'" rn check "$TMP/clean.md"
printf -- "---\ntitle: 'Story 1.2'\nstatus: 'done'\n---\n" > "$SP/spec-1-2-scan.md"
mkdir -p "$TMP/nospecs"
check "an epic with no story specs fails" 1 "no story specs spec-1-\*.md found" env LS_SPECS_DIR="$TMP/nospecs" LS_ROOT="$R" "$SCRIPT" check "$TMP/clean.md"
sed 's/^# Release note: Epic 01.*/# Release note/' "$TMP/clean.md" > "$TMP/notitle.md"
check "a note that names no epic fails" 1 "cannot tell which epic" rn check "$TMP/notitle.md"
check "a note without a Commit row fails --strict" 1 "no 'Commit' row" rn check --strict "$(grep -v '^| Commit |' "$TMP/clean.md" > "$TMP/nocommit.md"; echo "$TMP/nocommit.md")"
check "a Commit on main passes --strict" 0 "OK \(done\)" rn check --strict "$TMP/clean.md"
sed 's/^| Commit | [0-9a-f]* |/| Commit | 1234567 |/' "$TMP/clean.md" > "$TMP/badhash.md"
check "a Commit that does not exist fails --strict" 1 "Commit '1234567' is not a commit on main" rn check --strict "$TMP/badhash.md"
check "a done note before the merge may name a Commit not yet on main" 0 "OK \(done\)" rn check "$TMP/badhash.md"
git_q checkout -q -b side; git_q commit -q --allow-empty -m "side only"; SIDE="$(git_q rev-parse --short HEAD)"; git_q checkout -q main
sed "s/^| Commit | [0-9a-f]* |/| Commit | $SIDE |/" "$TMP/clean.md" > "$TMP/side.md"
check "a pre-squash Commit on another branch fails --strict" 1 "Commit '$SIDE' is not a commit on main" rn check --strict "$TMP/side.md"
check "CRLF note passes" 0 "OK \(done\)" rn check "$TMP/crlf.md"
check "template comment does not count as a TODO" 0 "OK \(done\)" rn check "$TMP/clean.md"

# ---- robustness of the inputs ---------------------------------------------------------------
make_repo "$TMP/c"; R="$TMP/c"
echo '{"result":"Passed"}' > "$TMP/badsummary.json"
check "a summary without a test count gives a TODO, not a green zero" 0 "wrote" env LS_XCRESULT_SUMMARY_JSON="$TMP/badsummary.json" LS_XCRESULT_TESTS_JSON="$TMP/none.json" LS_ROOT="$R" "$SCRIPT" 1
has "unreadable summary flagged" "$(NOTE)" "Unit tests \(xcodebuild\) \| TODO\(author\)"
has "no ArchitectureTests result flagged" "$(NOTE)" "ArchitectureTests, AD-1\) \| TODO\(author\)"
printf 'Secret scan 2026-12-22T10:00:00Z\ngitleaks 8.30.1\n[FAIL] secrets\nRESULT: FAIL\n' > "$R/build/security/summary.txt"
rn 1 --force >/dev/null 2>&1
has "a failed secret scan is reported as FAIL" "$(NOTE)" "^- Secret scan result: FAIL\.$"
printf 'packages:\n  Lottie:\n    url: https://example.invalid/lottie\n    from: 1.0.0\n' >> "$R/ios/project.yml"
rn 1 --force >/dev/null 2>&1
has "a declared Swift package is warned" "$(NOTE)" "WARNING: Swift package Lottie"
jq '.failedTests = 2 | .totalTestCount = 14' "$TMP/summary.json" > "$TMP/failsummary.json"
LS_XCRESULT_SUMMARY_JSON="$TMP/failsummary.json" rn 1 --force >/dev/null 2>&1
has "failed tests in the result bundle reach the Full suite row" "$(NOTE)" "Full suite\*\* \| \*\*14\*\* \| \*\*2\*\*"
cp "$(NOTE)" "$TMP/gen-fail.md"
check "a generated note with failed tests fails the check" 1 "full suite has 2 failed" rn check "$TMP/gen-fail.md"
mkdir -p "$R/build/test-reports"; printf 'a\tx\t\t3\n' > "$R/build/test-reports/shell-tests.tsv"
check "malformed shell-tests.tsv does not abort" 0 "wrote" rn 1 --force
has "malformed row flagged" "$(NOTE)" "malformed row in shell-tests.tsv"
make_repo "$TMP/d"; R="$TMP/d"
sed -i.bak 's/^title: First epic/title: "Build \& Deploy"/' "$R/.specs/planning-artifacts/epics/epic-01-first-epic.md"
rn 1 >/dev/null 2>&1
has "quoted title with ampersand stays literal" "$(NOTE)" "^# Release note: Epic 01, Build & Deploy$"
R="$TMP/a"

# ---- tag -----------------------------------------------------------------------------------
git_q add -A >/dev/null; git_q commit -qm "docs: draft note" >/dev/null
check "tag refused while TODOs remain" 1 "does not pass the check; not tagging" rn tag 2
cp "$TMP/clean.md" "$N2"
sed -i.bak 's/Epic 01/Epic 02/' "$N2"; rm -f "$N2.bak"
check "tag refused with an uncommitted note" 1 "uncommitted changes" rn tag 2
git_q add -A >/dev/null; git_q commit -qm "docs: finish note" >/dev/null
check "tag creates epic-02" 0 "tagged .* as epic-02" rn tag 2
check "tag exists in git" 0 "epic-02" git -C "$R" tag
check "tag refused when it exists" 1 "tag epic-02 already exists" rn tag 2
check "tag without a note" 1 "no release note for epic 03" rn tag 3
check "tag needs an epic" 1 "usage" rn tag

# ---- shell-tests ----------------------------------------------------------------------------
make_repo "$TMP/b"; R="$TMP/b"; mkdir -p "$R/deploy/tests"
printf '#!/usr/bin/env bash\necho "ok   one"\necho "ok   two"\necho "FAIL three"\nexit 1\n' > "$R/deploy/tests/x.test.sh"
check "shell-tests records counts and fails when a suite fails" 1 "x\.test\.sh: 2 passed, 1 failed" rn shell-tests
check "shell-tests writes the tsv" 0 "x.2.1.[0-9]+" cat "$R/build/test-reports/shell-tests.tsv"

echo
echo "passed: $pass, failed: $fail"
[ "$fail" -eq 0 ]
