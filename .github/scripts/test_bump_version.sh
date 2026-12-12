#!/usr/bin/env bash
# Local tests for bump_version.sh. Each case works on a temporary copy of
# pubspec.yaml; the real file is never modified.
#   usage: .github/scripts/test_bump_version.sh
set -euo pipefail

HERE="$(cd "$(dirname "$0")" && pwd)"
ROOT="$(cd "$HERE/../.." && pwd)"
BUMP="$HERE/bump_version.sh"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT

pass=0
fail=0
ok()  { pass=$((pass + 1)); echo "ok   - $1"; }
bad() { fail=$((fail + 1)); echo "FAIL - $1"; }

# expect_ok <name> <branch> <pubspec version line> <build> <expected version> <expected changed>
expect_ok() {
  local name="$1" branch="$2" vline="$3" build="$4" want="$5" want_changed="$6" f o out got changed
  f="$WORK/$name.yaml"; o="$WORK/$name.out"
  sed "s/^version:.*/$vline/" "$ROOT/pubspec.yaml" > "$f"
  : > "$o"
  if out="$(GITHUB_OUTPUT="$o" "$BUMP" "$branch" "$f" "$build" 2>&1)"; then
    got="$(grep -E '^version:' "$f")"
    changed="$(sed -n 's/^changed=//p' "$o")"
    if [ "$want_changed" = false ]; then want_line="$vline"; else want_line="version: $want"; fi
    if [ "$out" = "$want" ] && [ "$got" = "$want_line" ] && [ "$changed" = "$want_changed" ]; then
      # Only the version line may change (or nothing at all).
      n="$(diff <(sed "s/^version:.*/$vline/" "$ROOT/pubspec.yaml") "$f" | grep -c '^[<>]' || true)"
      if { [ "$want_changed" = true ] && [ "$n" = 2 ]; } || { [ "$want_changed" = false ] && [ "$n" = 0 ]; }; then
        ok "$name -> $want (changed=$changed)"
      else
        bad "$name: unexpected lines changed ($n)"
      fi
    else
      bad "$name: stdout='$out' file='$got' changed='$changed', want '$want' changed=$want_changed"
    fi
  else
    bad "$name: exited non-zero: $out"
  fi
}

# expect_fail <name> <branch> <pubspec version line or "-" to delete it> [build]
expect_fail() {
  local name="$1" branch="$2" vline="$3" build="${4-150}" f before out
  f="$WORK/$name.yaml"
  if [ "$vline" = "-" ]; then
    grep -vE '^version:' "$ROOT/pubspec.yaml" > "$f"
  else
    sed "s/^version:.*/$vline/" "$ROOT/pubspec.yaml" > "$f"
  fi
  before="$(cat "$f")"
  if out="$("$BUMP" "$branch" "$f" "$build" 2>&1)"; then
    bad "$name: expected failure, got '$out'"
  elif [ "$(cat "$f")" != "$before" ]; then
    bad "$name: failed but modified the file"
  else
    ok "$name rejected ($out)"
  fi
}

# Branch names
expect_ok   lowercase_v          release/v1.2.3            "version: 1.0.1+2"   101 "1.2.3+101"     true
expect_ok   uppercase_V          release/V1.2.3            "version: 1.0.1+2"   101 "1.2.3+101"     true
expect_ok   no_v                 release/1.2.3             "version: 1.0.1+2"   101 "1.2.3+101"     true
expect_ok   refs_prefix          refs/heads/release/v2.0.1 "version: 1.4.0+23"  124 "2.0.1+124"     true
expect_ok   zero_parts           release/v0.0.0            "version: 1.0.0+1"   2   "0.0.0+2"       true
expect_ok   multi_digit          release/v10.20.30         "version: 1.4.0+999" 1000 "10.20.30+1000" true
# Build numbers
expect_ok   next_run             release/v1.0.2            "version: 1.0.2+101" 102 "1.0.2+102"     true
expect_ok   one_above            release/v1.0.2            "version: 1.0.1+100" 101 "1.0.2+101"     true
expect_ok   rerun_same_build     release/v1.0.2            "version: 1.0.2+101" 101 "1.0.2+101"     false
expect_ok   leading_zero_build   release/v1.5.0            "version: 1.4.0+09"  10  "1.5.0+10"      true
expect_ok   trailing_comment     release/v1.5.0            "version: 1.4.0+23 # bumped by CI" 24 "1.5.0+24" true

expect_fail build_not_higher     release/v1.0.2            "version: 1.0.1+101" 101
expect_fail build_lower          release/v1.0.2            "version: 1.0.2+150" 101
expect_fail missing_build_number release/v1.5.0            "version: 1.4.0"
expect_fail missing_version_line release/v1.5.0            "-"
expect_fail garbage_build        release/v1.5.0            "version: 1.4.0+abc"
expect_fail bad_branch_prefix    feature/v1.5.0            "version: 1.4.0+23"
expect_fail releases_prefix      releases/v1.5.0           "version: 1.4.0+23"
expect_fail two_parts            release/v1.5              "version: 1.4.0+23"
expect_fail four_parts           release/v1.5.0.1          "version: 1.4.0+23"
expect_fail suffix               release/v1.5.0-rc1        "version: 1.4.0+23"
expect_fail plus_suffix          release/v1.5.0+7          "version: 1.4.0+23"
expect_fail leading_zero         release/v01.5.0           "version: 1.4.0+23"
expect_fail double_v             release/vv1.5.0           "version: 1.4.0+23"
expect_fail other_letter         release/x1.5.0            "version: 1.4.0+23"
expect_fail nested               release/foo/v1.5.0        "version: 1.4.0+23"
expect_fail space_in_name        "release/v1.5.0 "         "version: 1.4.0+23"
expect_fail empty_branch         ""                        "version: 1.4.0+23"
expect_fail missing_build_arg    release/v1.5.0            "version: 1.4.0+23"  ""
expect_fail bad_build            release/v1.5.0            "version: 1.4.0+23"  abc
expect_fail zero_build           release/v1.5.0            "version: 1.4.0+0"   0
expect_fail negative_build       release/v1.5.0            "version: 1.4.0+23"  -5
expect_fail too_large            release/v1.5.0            "version: 1.4.0+23"  2100000000
expect_fail way_too_large        release/v1.5.0            "version: 1.4.0+23"  99999999999999999999

# GITHUB_OUTPUT is filled in.
f="$WORK/gh_output.yaml"; o="$WORK/gh_output.txt"
sed "s/^version:.*/version: 1.4.0+23/" "$ROOT/pubspec.yaml" > "$f"
GITHUB_OUTPUT="$o" "$BUMP" release/v1.5.0 "$f" 130 > /dev/null
if [ "$(cat "$o")" = $'version=1.5.0+130\nversion_name=1.5.0\nbuild_number=130\nchanged=true' ]; then
  ok "GITHUB_OUTPUT written"
else
  bad "GITHUB_OUTPUT: $(cat "$o")"
fi

echo "pass=$pass fail=$fail"
[ "$fail" = 0 ]
