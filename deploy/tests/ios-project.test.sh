#!/usr/bin/env bash
# shellcheck disable=SC2001,SC2015,SC2016  # sed prefixes lines; "A && pass || fail" is a test idiom; $ in single quotes is awk or literal text
# Checks on the iPhone project that the compiler cannot make (Story 26.1; spine AD-1, AD-19, AD-20):
#   - DEVELOPMENT_TEAM in ios/project.yml is only "${DEVELOPMENT_TEAM}" and no team ID (DEVELOPMENT_TEAM or the
#     XcodeGen DevelopmentTeam attribute) is written anywhere in ios/;
#   - the Finmo-style settings (Swift 6, MainActor default isolation, approachable concurrency, iOS 27.0, iPhone, portrait);
#   - the app target sets SWIFT_EMIT_LOC_STRINGS: NO, so builds never write into the String Catalog (Story 26.3);
#   - the AD-1 source folders exist;
#   - no Swift package is declared (no third-party code without review);
#   - every launch-argument read in the app sits inside #if DEBUG, so a Release build has none;
#   - every Swift file under Features/Gallery/ and Features/DemoData/ has #if DEBUG as its first code line and #endif
#     as its last, so a Release build has no component gallery (Story 26.6) and no demo data (Story 27.6);
#   - outside Features/DemoData/, every reference to DemoData, DataScreen, DemoLabel or demoLabel sits inside #if DEBUG.
# Each rule is also run on a planted violation in a temporary copy and must fail there.
#
#   deploy/tests/ios-project.test.sh
# Test hook: LS_IOS_ROOT (the ios/ folder to check).

set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
IOS="${LS_IOS_ROOT:-$HERE/../../ios}"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
pass=0; fail=0

ok() { pass=$((pass + 1)); echo "ok   $1"; }
ko() { fail=$((fail + 1)); echo "FAIL $1"; [ -z "${2:-}" ] || echo "$2" | sed 's/^/     | /'; }

# ---- rules: each prints its violations and returns non-zero when there is one ----

rule_team() { # IOS
  local out bad=0
  out="$(grep -nE '^[[:space:]]*DEVELOPMENT_TEAM:' "$1/project.yml" | grep -vE 'DEVELOPMENT_TEAM:[[:space:]]*"\$\{DEVELOPMENT_TEAM\}"([[:space:]]*#.*)?$' || true)"
  [ -z "$out" ] || { echo "project.yml sets a team ID: $out"; bad=1; }
  grep -qE 'DEVELOPMENT_TEAM:[[:space:]]*"\$\{DEVELOPMENT_TEAM\}"' "$1/project.yml" || { echo "project.yml does not take DEVELOPMENT_TEAM from the environment"; bad=1; }
  # A team ID written anywhere else in ios/ (xcconfig, plist, Swift): DEVELOPMENT_TEAM followed by 10 capitals or digits.
  out="$(grep -rnE '(DEVELOPMENT_TEAM|DevelopmentTeam)[[:space:]]*[:=][[:space:]]*["'"'"']?[A-Z0-9]{10}' "$1" --include='*.yml' --include='*.xcconfig' --include='*.plist' --include='*.swift' --include='*.pbxproj' --exclude-dir='*.xcodeproj' 2>/dev/null || true)"
  [ -z "$out" ] || { echo "a team ID is written in ios/: $out"; bad=1; }
  return "$bad"
}

rule_settings() { # IOS
  local f="$1/project.yml" bad=0 want
  for want in 'SWIFT_VERSION: "6' 'SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor' 'SWIFT_APPROACHABLE_CONCURRENCY: YES' \
              'iOS: "27.0"' 'TARGETED_DEVICE_FAMILY: "1"' 'INFOPLIST_KEY_UISupportedInterfaceOrientations: UIInterfaceOrientationPortrait' \
              'LittleStepsTests:' 'LittleStepsTour:' 'type: bundle.unit-test' 'type: bundle.ui-testing'; do
    grep -qF -- "$want" "$f" || { echo "project.yml lacks: $want"; bad=1; }
  done
  return "$bad"
}

# The app target (the "  LittleSteps:" block under targets) must set SWIFT_EMIT_LOC_STRINGS: NO.
rule_emit_loc() { # IOS
  awk '
    /^  [A-Za-z]+:/ { app = ($0 ~ /^  LittleSteps:/) }
    app && /^[[:space:]]+SWIFT_EMIT_LOC_STRINGS:[[:space:]]*NO([[:space:]]|$)/ { found = 1 }
    END { exit found ? 0 : 1 }' "$1/project.yml" || { echo "the app target does not set SWIFT_EMIT_LOC_STRINGS: NO"; return 1; }
}

rule_folders() { # IOS
  local d bad=0
  for d in App Domain Models Services Features Shared Resources; do
    [ -d "$1/LittleSteps/$d" ] || { echo "missing source folder LittleSteps/$d"; bad=1; }
  done
  return "$bad"
}

rule_packages() { # IOS
  if grep -nE '^[[:space:]]*packages:' "$1/project.yml"; then echo "project.yml declares Swift packages (AD-20: none without review)"; return 1; fi
}

# Launch-argument reads and argument-name literals ("-word") outside an #if DEBUG block.
rule_debug_args() { # IOS
  local out
  out="$(find "$1/LittleSteps" -name '*.swift' -print0 | xargs -0 awk '
    FNR == 1 { depth = 0; debug = 0 }
    /^[[:space:]]*#if[[:space:]]+DEBUG([[:space:]]|$)/ { depth++; debug = depth; next }
    /^[[:space:]]*#if/ { depth++; next }
    /^[[:space:]]*#else/ { if (debug == depth) debug = -depth; next }
    /^[[:space:]]*#endif/ { if (debug == depth || debug == -depth) debug = 0; depth--; next }
    {
      line = $0; sub(/\/\/.*/, "", line)
      if (debug <= 0 && (line ~ /ProcessInfo\.processInfo\.arguments|CommandLine\.arguments/ || line ~ /"-[A-Za-z][A-Za-z0-9-]*"/))
        print FILENAME ":" FNR ": " $0
    }')"
  [ -z "$out" ] || { echo "launch arguments read outside #if DEBUG:"; echo "$out"; return 1; }
}

# Every Swift file in a Debug-only folder (Features/Gallery/, Features/DemoData/) opens with #if DEBUG and closes with the #endif of that same #if (comments
# and blank lines aside; a trailing comment on a directive is fine). An #else or #elseif at the top level would
# put code outside Debug, so it fails. The folder must exist: a missing folder is a failure.
rule_debug_folder() { # IOS FOLDER
  local dir="$1/LittleSteps/Features/$2" f out bad=0
  [ -d "$dir" ] || { echo "missing source folder LittleSteps/Features/$2"; return 1; }
  while IFS= read -r -d '' f; do
    out="$(awk '
      { line = $0; sub(/^[[:space:]]+/, "", line); if (line ~ /^#/) sub(/[[:space:]]*\/\/.*$/, "", line); sub(/[[:space:]]+$/, "", line) }
      line == "" || line ~ /^\/\// { next }
      { n++; if (n == 1) first = line; last = line
        if (line ~ /^#if/) depth++
        else if (line ~ /^#(else|elseif)/ && depth == 1) top = 1
        else if (line ~ /^#endif/) { depth--; if (depth == 0 && !closedAt) closedAt = n } }
      END {
        if (first != "#if DEBUG") print "the first code line is not #if DEBUG"
        if (last != "#endif") print "the last code line is not #endif"
        if (closedAt != n) print "the #if DEBUG is closed before the end of the file"
        if (top) print "#else or #elseif at the top level of #if DEBUG puts code outside Debug"
      }' "$f")"
    [ -z "$out" ] || { echo "$f:"; echo "$out" | sed 's/^/  /'; bad=1; }
  done < <(find "$dir" -name '*.swift' -print0)
  return "$bad"
}
rule_gallery() { rule_debug_folder "$1" Gallery; }
rule_demodata() { rule_debug_folder "$1" DemoData; }

# References to the demo types outside Features/DemoData/ that are not inside an #if DEBUG block (same block logic as debug_args).
rule_demo_refs() { # IOS
  local out
  out="$(find "$1/LittleSteps" -name '*.swift' -not -path '*/Features/DemoData/*' -print0 | xargs -0 awk '
    FNR == 1 { depth = 0; debug = 0 }
    /^[[:space:]]*#if[[:space:]]+DEBUG([[:space:]]|$)/ { depth++; debug = depth; next }
    /^[[:space:]]*#if/ { depth++; next }
    /^[[:space:]]*#else/ { if (debug == depth) debug = -depth; next }
    /^[[:space:]]*#endif/ { if (debug == depth || debug == -depth) debug = 0; depth--; next }
    {
      line = $0; sub(/\/\/.*/, "", line)
      if (debug <= 0 && line ~ /(DemoData|DataScreen|DemoLabel|demoLabel)/) print FILENAME ":" FNR ": " $0
    }')"
  [ -z "$out" ] || { echo "demo code referenced outside #if DEBUG:"; echo "$out"; return 1; }
}

# ---- the real project ----
for r in team settings emit_loc folders packages debug_args gallery demodata demo_refs; do
  out="$("rule_$r" "$IOS" 2>&1)" && ok "ios/: rule $r holds" || ko "ios/: rule $r" "$out"
done

# ---- planted violations: each rule must fail ----
plant() { rm -rf "$TMP/ios"; cp -R "$IOS" "$TMP/ios"; rm -rf "$TMP/ios"/*.xcodeproj; }
expect_fail() { # NAME RULE
  if out="$("rule_$2" "$TMP/ios" 2>&1)"; then ko "planted: $1 is caught" "rule passed"; else ok "planted: $1 is caught"; fi
}

plant; sed -i.bak 's/DEVELOPMENT_TEAM: "${DEVELOPMENT_TEAM}"/DEVELOPMENT_TEAM: ABCDE12345/' "$TMP/ios/project.yml"
expect_fail "a team ID in project.yml" team
plant; printf 'DEVELOPMENT_TEAM = ABCDE12345\n' > "$TMP/ios/Signing.xcconfig"
expect_fail "a team ID in an xcconfig" team
plant; printf '    attributes:\n      DevelopmentTeam: ABCDE12345\n' >> "$TMP/ios/project.yml"
expect_fail "a team ID as the XcodeGen DevelopmentTeam attribute" team
plant; sed -i.bak 's/SWIFT_DEFAULT_ACTOR_ISOLATION: MainActor/SWIFT_DEFAULT_ACTOR_ISOLATION: nonisolated/' "$TMP/ios/project.yml"
expect_fail "a changed default isolation" settings
plant; sed -i.bak 's/SWIFT_EMIT_LOC_STRINGS: NO/SWIFT_EMIT_LOC_STRINGS: YES/' "$TMP/ios/project.yml"
expect_fail "SWIFT_EMIT_LOC_STRINGS set to YES" emit_loc
plant; sed -i.bak '/SWIFT_EMIT_LOC_STRINGS/d' "$TMP/ios/project.yml"
expect_fail "SWIFT_EMIT_LOC_STRINGS removed" emit_loc
plant; sed -i.bak 's/^\(.*\)SWIFT_EMIT_LOC_STRINGS: NO.*/\1X: 1/' "$TMP/ios/project.yml"; printf '  LittleStepsTests2:\n    settings:\n      base:\n        SWIFT_EMIT_LOC_STRINGS: NO\n' >> "$TMP/ios/project.yml"
expect_fail "SWIFT_EMIT_LOC_STRINGS set on another target only" emit_loc
plant; rm -rf "$TMP/ios/LittleSteps/Domain"
expect_fail "a missing Domain folder" folders
plant; printf 'packages:\n  Some:\n    url: https://example.invalid/some\n' >> "$TMP/ios/project.yml"
expect_fail "a declared Swift package" packages
plant; printf 'import Foundation\nlet planted = ProcessInfo.processInfo.arguments.contains("-planted")\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "an argument read outside #if DEBUG" debug_args
plant; printf '#if DEBUG\nlet a = 1\n#else\nlet planted = CommandLine.arguments.contains("-planted")\n#endif\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "an argument read in the #else of #if DEBUG" debug_args
plant; printf '#if DEBUG\n#if os(iOS)\nlet a = 1\n#endif\n#endif\nlet planted = "-planted"\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "an argument name after a nested #if DEBUG block" debug_args
plant; printf '#if DEBUG\nlet fine = CommandLine.arguments.contains("-fine")\n#endif\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
if out="$(rule_debug_args "$TMP/ios" 2>&1)"; then ok "an argument read inside #if DEBUG is allowed"; else ko "an argument read inside #if DEBUG is allowed" "$out"; fi

plant; printf 'import SwiftUI\n#if DEBUG\nlet a = 1\n#endif\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file with code before #if DEBUG" gallery
plant; printf '#if DEBUG\nlet a = 1\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file with no closing #endif" gallery
plant; printf 'let a = 1\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file with no #if DEBUG at all" gallery
plant; printf '#if DEBUG\nlet a = 1\n#endif\nlet b = 2\n#if DEBUG\nlet c = 3\n#endif\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file whose #if DEBUG closes early" gallery
plant; printf '// header\n\n#if DEBUG\n#if os(iOS)\nlet a = 1\n#endif\n#endif\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
if out="$(rule_gallery "$TMP/ios" 2>&1)"; then ok "a gallery file wholly inside #if DEBUG (with comments and a nested #if) is allowed"; else ko "a gallery file wholly inside #if DEBUG is allowed" "$out"; fi

plant; printf '#if DEBUG\nlet a = 1\n#else\nlet b = 2\n#endif\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file with #else at the top level" gallery
plant; printf '#if DEBUG\nlet a = 1\n#elseif os(iOS)\nlet b = 2\n#endif\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
expect_fail "a gallery file with #elseif at the top level" gallery
plant; rm -rf "$TMP/ios/LittleSteps/Features/Gallery"
expect_fail "a missing Gallery folder" gallery
plant; printf '#if DEBUG\n#if os(iOS)\nlet a = 1\n#else\nlet b = 2\n#endif\nlet c = 3\n#endif // DEBUG\n' > "$TMP/ios/LittleSteps/Features/Gallery/Planted.swift"
if out="$(rule_gallery "$TMP/ios" 2>&1)"; then ok "a nested #else and a trailing comment on the last #endif are allowed"; else ko "a nested #else and a trailing comment on the last #endif are allowed" "$out"; fi

# Features/DemoData/ (Story 27.6): the same rule, with its own planted failures.
plant; printf 'import SwiftUI\n#if DEBUG\nlet a = 1\n#endif\n' > "$TMP/ios/LittleSteps/Features/DemoData/Planted.swift"
expect_fail "a demo data file with code before #if DEBUG" demodata
plant; printf '#if DEBUG\nlet a = 1\n#endif\nlet b = 2\n' > "$TMP/ios/LittleSteps/Features/DemoData/Planted.swift"
expect_fail "a demo data file with code after the #endif" demodata
plant; printf 'let a = 1\n' > "$TMP/ios/LittleSteps/Features/DemoData/Planted.swift"
expect_fail "a demo data file with no #if DEBUG at all" demodata
plant; printf '#if DEBUG\nlet a = 1\n#else\nlet b = 2\n#endif\n' > "$TMP/ios/LittleSteps/Features/DemoData/Planted.swift"
expect_fail "a demo data file with #else at the top level" demodata
plant; rm -rf "$TMP/ios/LittleSteps/Features/DemoData"
expect_fail "a missing DemoData folder" demodata
plant; printf '#if DEBUG\nlet a = 1\n#endif\n' > "$TMP/ios/LittleSteps/Features/DemoData/Planted.swift"
if out="$(rule_demodata "$TMP/ios" 2>&1)"; then ok "a demo data file wholly inside #if DEBUG is allowed"; else ko "a demo data file wholly inside #if DEBUG is allowed" "$out"; fi
plant; printf 'let flag = "-demo-data"\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "the -demo-data argument outside #if DEBUG" debug_args
plant; printf 'func f() { _ = DemoData.prescribedSample }\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "a DemoData reference outside #if DEBUG" demo_refs
plant; printf '#if DEBUG\nfunc f() {}\n#else\nlet x = DemoLabel()\n#endif\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
expect_fail "a DemoLabel reference in the #else of #if DEBUG" demo_refs
plant; printf '#if DEBUG\nlet x = DemoData.makeDefaults()\n#endif\n' > "$TMP/ios/LittleSteps/App/Planted.swift"
if out="$(rule_demo_refs "$TMP/ios" 2>&1)"; then ok "a DemoData reference inside #if DEBUG is allowed"; else ko "a DemoData reference inside #if DEBUG is allowed" "$out"; fi

echo
echo "$pass passed, $fail failed"
[ "$fail" -eq 0 ]
