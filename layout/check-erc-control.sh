#!/usr/bin/env bash
# Checks of how layout/erc-control.sh writes its record (PR #242 review), on a
# scratch tree with a stub KLT and a stub KLT_PY -- no PDK, klt or klayout:
#
#   cold start   a tree with no flow/build/ runs to a published record
#   tool error   a control that fails part way leaves no record and no
#                staging directory, and the corrected rerun succeeds
#   race         two runs given one record directory: one publishes, the
#                other exits 2 and the published record is one run's alone
#   expectation  a removed strap that disconnects the labelled rails fails
#                unless --strap-expect disconnects says so
#   coverage     a clean rail probe with VSS rails labelled and VDD rails not
#                is inconclusive, not bridged
#   replaced     a stream or spec replaced mid-run publishes nothing
#   engine       a KLT_PY off the pinned KLayout is refused
#
# Usage: layout/check-erc-control.sh
set -eu

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP"

mkdir "$TMP/repo" "$TMP/bin"
cd "$TMP/repo"
unset GIT_DIR GIT_COMMON_DIR GIT_WORK_TREE GIT_INDEX_FILE
git init -q
mkdir -p flow layout/loader
cp "$REPO/flow/klt-engine-gate.sh" "$REPO/flow/toolchain.json" flow/
cp "$REPO/layout/erc-control.sh" layout/
echo stub >layout/loader/erc-negative-control.py
printf '{"nets":[{"name":"VDD","kind":"supply"},{"name":"VSS","kind":"supply"}],"stackup":[{"name":"Metal1"}]}\n' >spec.json
echo a >a.gds
echo b >b.gds

# Stub klt: the verdict follows the control named by the stream and the spec.
cat >"$TMP/bin/klt" <<'EOS'
#!/usr/bin/env bash
set -u
case "$1 $2" in
  "version "*) echo "{\"version\":\"stub\",\"git_commit\":\"stub\",\"klayout_version\":\"$(jq -r .klayout.version flow/toolchain.json)\"}"; exit 0 ;;
  "pdk find") echo '{"root":"/nonexistent"}'; exit 0 ;;
  "erc --check")
    # STUB_SWAP=<file>: replace it once the uncut stream has been measured
    [[ -z "${STUB_SWAP:-}" ]] || echo '{"nets":[],"replaced":true}' >"$STUB_SWAP"
    echo "report: $3"; exit 0 ;;
esac
rules='[]'
case "$(basename "$2")" in
  cut.gds) rules='["erc.unlabelled_conductor"]' ;;
  cutwl.gds) rules='["erc.unconnected_net"]' ;;
  strap.gds)
    [[ "$3" == *rail-labelled* && "${STUB_STRAP:-bridged}" == disconnects ]] && rules='["erc.unconnected_net"]' ;;
esac
jq -n --argjson r "$rules" --arg top "${STUB_TOP:-}" \
  --arg in "sha256:$(sha256sum "$2" | cut -d' ' -f1)" --arg spec "sha256:$(sha256sum "$3" | cut -d' ' -f1)" '{status: "x", top: $top,
  erc_status: (if ($r | length) > 0 then "violations" else "clean" end),
  erc_findings: [$r[] as $x | ("VDD", "VSS") | {rule: $x, net: .}],
  nets: [], provenance: {deck: {content_hash: "stub"},
    input: {content_hash: $in}, spec: {content_hash: $spec}}}'
[[ $rules == '[]' ]] || exit 3
EOS
# Stub negative control: <neg.py> <in> <out> <args>
cat >"$TMP/bin/klt-py" <<'EOS'
#!/usr/bin/env bash
if [[ $1 == -c ]]; then
  echo "${STUB_PY_KLAYOUT:-$(jq -r .klayout.version flow/toolchain.json)}"; exit 0
fi
if [[ -n "${STUB_FAIL_CUT:-}" && $3 == */cut.gds ]]; then echo "stub: cut failed" >&2; exit 1; fi
sleep "${STUB_SLEEP:-0}"
cp "$2" "$3"
echo "x_um: 1.0"
if [[ " $* " == *" --remove-strap "* ]]; then
  echo "metal1_rails_labelled_vdd: ${STUB_RAILS_VDD:-2}"
  echo "metal1_rails_labelled_vss: 2"
  echo "metal1_rails_unnamed: $((2 - ${STUB_RAILS_VDD:-2}))"
fi
EOS
chmod +x "$TMP/bin/klt" "$TMP/bin/klt-py"
export KLT="$TMP/bin/klt" KLT_PY="$TMP/bin/klt-py"

PASS=0; FAIL=0
check() { # <description> <command...>
  local d=$1; shift
  if "$@"; then PASS=$((PASS + 1)); else FAIL=$((FAIL + 1)); echo "FAIL: $d" >&2; fi
}
run() { # <stream> <out> [args...]: sets RC
  local s=$1 o=$2; shift 2
  RC=0; bash layout/erc-control.sh "$s" top spec.json "$o" "$@" >"$TMP/log" 2>&1 || RC=$?
}
no_staging() { [[ -z "$(find records -name '.*.staging.*' 2>/dev/null)" ]]; }

run a.gds records/cold
check "cold start exits 0 (got $RC)" test "$RC" -eq 0
check "cold start publishes a passing record" test "$(jq -r .verdict records/cold/supply-check.json)" = pass
check "--check log names the published envelope" grep -qx "report: records/cold/erc.json" records/cold/erc.check.txt

STUB_FAIL_CUT=1 run a.gds records/partial
check "tool error exits 1 (got $RC)" test "$RC" -eq 1
check "tool error leaves no record" test ! -e records/partial
check "tool error leaves no staging" no_staging
run a.gds records/partial
check "rerun after a tool error exits 0 (got $RC)" test "$RC" -eq 0

export STUB_SLEEP=1
bash layout/erc-control.sh a.gds top spec.json records/race >"$TMP/race.a" 2>&1 & pa=$!
bash layout/erc-control.sh b.gds top spec.json records/race >"$TMP/race.b" 2>&1 & pb=$!
ra=0; rb=0
wait "$pa" || ra=$?
wait "$pb" || rb=$?
unset STUB_SLEEP
check "exactly one of two racing runs publishes (got $ra, $rb)" test "$((ra + rb))" -eq 2 -a "$((ra * rb))" -eq 0
winner=a.gds; [[ $rb -eq 0 ]] && winner=b.gds
check "the raced record is the winner's" test "$(jq -r .stream records/race/supply-check.json)" = "$winner"
check "the raced record holds no nested record" test ! -e records/race/record
check "the race leaves no staging" no_staging

STUB_STRAP=disconnects run a.gds records/unexpected
check "an unexpected disconnect exits 1 (got $RC)" test "$RC" -eq 1
check "a failing measurement is preserved" test "$(jq -r .verdict records/unexpected/supply-check.json)" = fail
STUB_STRAP=disconnects run a.gds records/declared --strap-expect disconnects
check "a declared disconnect exits 0 (got $RC)" test "$RC" -eq 0
check "it is recorded as a disconnect" test "$(jq -r .remove_strap.reading records/declared/supply-check.json)" = disconnects

STUB_RAILS_VDD=0 run a.gds records/blind
check "unlabelled VDD rails exit 1 (got $RC)" test "$RC" -eq 1
check "unlabelled VDD rails read inconclusive" test "$(jq -r .remove_strap.reading records/blind/supply-check.json)" = inconclusive
check "the rail coverage is recorded" test "$(jq -c .remove_strap.rail_labels records/blind/supply-check.json)" = '{"vdd":0,"vss":2,"unnamed":2}'

for f in a.gds spec.json; do
  cp "$f" "$TMP/keep"
  STUB_SWAP="$f" run a.gds records/swapped
  check "$f replaced mid-run exits 1 (got $RC)" test "$RC" -eq 1
  check "$f replaced mid-run publishes nothing" test ! -e records/swapped
  check "$f replaced mid-run leaves no staging" no_staging
  cp "$TMP/keep" "$f"
done

STUB_PY_KLAYOUT=0.0.0 run a.gds records/engine
check "an unpinned KLT_PY exits 2 (got $RC)" test "$RC" -eq 2
check "an unpinned KLT_PY publishes nothing" test ! -e records/engine

echo "erc-control checks: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
