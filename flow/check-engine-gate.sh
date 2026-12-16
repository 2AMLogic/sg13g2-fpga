#!/usr/bin/env bash
# Wrapper checks for the shared engine gate (flow/klt-engine-gate.sh; the gate
# is issue #130 review, the sharing issue #195). flow/smoke/run.sh and
# layout/run.sh run it through flow/klt-flow.sh; layout/fabric-2x2/run.sh
# sources it and follows it with its own Python-binding check (KLT_PY). Every
# case below must exit 2 before PDK discovery, before any record directory is
# created and before the wrapper's flow/build/<build>/ output (its sentinel
# included) is touched:
#
#   fail-after-json     the probe prints the pinned version, then exits nonzero
#   garbage-after-json  the probe prints the pinned version, then unparsable
#                       text, and exits 0 (the jq read must still fail)
#   empty               the probe prints nothing and exits 0
#   mismatch            the probe reports a different engine
#   corrupt-pin         flow/toolchain.json does not parse (scratch copy of
#                       the tree; the committed pin is never touched)
#
# plus, for the fabric runner alone, a CLI probe that reports the pin
# followed by a Python binding that reports another engine (py-mismatch) or
# exits nonzero (py-failure), and one positive control per wrapper: a valid
# probe reaches PDK discovery, where the stub deliberately fails -- still
# before any record or build write. A CLI failure must also stop the fabric
# runner before Python is invoked. The --all cases also cover a failed
# synthesis and the ERC exit-4 convention. All three wrappers run against a
# stub KLT, the fabric one also against a stub KLT_PY; no PDK, klt, yosys,
# openroad or klayout needed.
# layout/run.sh takes the position it lays the tile out for (issue #190): the
# gate cases name one, and the scratch tree gets that position's request.
#
# Each failing stub case also writes a distinct marker to stderr, asserted to
# reach the caller alongside the wrapper's own diagnostic (issue #134): the
# gate replays the underlying command's stderr instead of discarding it.
#
# Usage: flow/check-engine-gate.sh
set -u

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)" # flow/
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

command -v jq >/dev/null || { echo "jq not on PATH" >&2; exit 1; }

SCRATCH_ID=engine-gate-check
SENTINEL=.engine-gate-sentinel
SENTINEL_TEXT=survive
PASS=0
FAIL=0

# Stub klt standing in for the real tool: version behavior selected by
# KLT_STUB_MODE, every invocation logged to KLT_STUB_LOG.
mkdir -p "$TMP/bin"
STUB="$TMP/bin/klt"
cat >"$STUB" <<'EOF'
#!/usr/bin/env bash
set -u
echo "stub: $*" >>"$KLT_STUB_LOG"
[[ " $* " == *" --check "* ]] && exit 0
case "${1:-}" in
  version)
    case "${KLT_STUB_MODE:-}" in
      ok|synth-failure|erc-not-checked|erc-failure|py-mismatch|py-failure) printf '{"klayout_version":"0.30.12"}\n'; exit 0 ;;
      fail-after-json) printf '{"klayout_version":"0.30.12"}\n'; echo 'stub: version probe failed after printing the pinned version' >&2; exit 17 ;;
      garbage-after-json) printf '{"klayout_version":"0.30.12"}\nnot json at all\n'; echo 'stub: version probe wrote garbage after the json' >&2; exit 0 ;;
      mismatch) printf '{"klayout_version":"0.30.13"}\n'; echo 'stub: version probe reported a different engine' >&2; exit 0 ;;
      empty) echo 'stub: version probe wrote nothing' >&2; exit 0 ;;
      *) echo "klt stub: unknown KLT_STUB_MODE '${KLT_STUB_MODE:-}'" >&2; exit 9 ;;
    esac ;;
  pdk)
    if [[ $KLT_STUB_MODE != ok ]]; then
      printf '{"root":"/mock-pdk"}\n'
    else
      echo 'stub: not json' >&2
      exit 1
    fi ;;
  synthesize)
    if [[ $KLT_STUB_MODE == synth-failure ]]; then
      echo 'stub: synthesis failed' >&2
      exit 17
    fi
    printf 'stub netlist\n' >flow/build/tile/synth.v
    printf '{"netlist_path":"flow/build/tile/synth.v"}\n' ;;
  place-and-route)
    touch flow/build/tile/routed.{gds,def,v}
    printf '{"gds_path":"flow/build/tile/routed.gds","def_path":"flow/build/tile/routed.def","verilog_path":"flow/build/tile/routed.v"}\n' ;;
  extract)
    if [[ " $* " == *" --parasitics "* ]]; then
      printf 'stub SPEF\n' >flow/build/tile/logic_tile_routed.spef
    fi
    printf '{}\n' ;;
  erc)
    if [[ $KLT_STUB_MODE == erc-failure ]]; then
      printf '{"erc_status":"violations","status":"not_checked"}\n'
    else
      printf '{"erc_status":"clean","status":"not_checked"}\n'
    fi
    exit 4 ;;
  sta)
    mkdir -p flow/build/tile/.klt/sta
    touch flow/build/tile/.klt/sta/sta_logic_tile_routed.tcl
    printf '{}\n' ;;
  drc|lvs) printf '{}\n' ;;
  *) echo "klt stub: unexpected invocation: $*" >&2; exit 9 ;;
esac
EOF
chmod +x "$STUB"
LOG="$TMP/stub.log"

# Stub python for the fabric runner's KLT_PY binding check: the version it
# prints is selected by KLT_STUB_MODE, every invocation logged to PY_STUB_LOG.
PYSTUB="$TMP/bin/python"
cat >"$PYSTUB" <<'EOF'
#!/usr/bin/env bash
set -u
echo "stub: $*" >>"$PY_STUB_LOG"
case "${KLT_STUB_MODE:-}" in
  ok) printf '0.30.12\n' ;;
  py-mismatch) printf '0.30.13\n'; echo 'stub: python probe reported a different engine' >&2 ;;
  py-failure) echo 'stub: python probe failed' >&2; exit 17 ;;
  *) echo "python stub: unknown KLT_STUB_MODE '${KLT_STUB_MODE:-}'" >&2; exit 9 ;;
esac
EOF
chmod +x "$PYSTUB"
PYLOG="$TMP/py-stub.log"

check_rc()       { [[ "$1" -eq "$2" ]]; }
check_absent()   { [[ ! -e "$1" ]]; }
check_sentinel() { [[ -f "$1" && "$(cat "$1")" == "$SENTINEL_TEXT" ]]; }
check_pdk()      { grep -q '^stub: pdk ' "$LOG"; }
check_no_pdk()   { ! grep -q '^stub: pdk ' "$LOG"; }
check_py_ran()   { grep -q '^stub: -c ' "$PYLOG"; }
check_py_skipped() { [[ ! -s "$PYLOG" ]]; }
check_grep()     { grep -qF -- "$2" "$1"; }
check_not_grep() { ! grep -qF -- "$2" "$1"; }
# A wrapper may carry its own arguments (layout/run.sh names its position);
# the label names it by its path under the repo root and those arguments, so
# it reads the same in every checkout.
wrapper_label() { # <wrapper argv...>
  local path=${1#"$REPO"/}; shift
  echo "$path${*:+ $*}"
}

assert() { # <label> <check-function args...>
  local label=$1; shift
  if "$@"; then
    PASS=$((PASS + 1)); echo "ok   $label"
  else
    FAIL=$((FAIL + 1)); echo "FAIL $label"
  fi
}

# one gate case: <flow/build name> <records dir> <mode> <reached pdk find:
# yes|no> <KLT_PY: probed|skipped|none> <wrapper argv...> -- <fixed strings
# that must appear in stderr...>
case_run() {
  local build=$1 recs=$2 mode=$3 want_pdk=$4 py=$5; shift 5
  local wrapper=()
  while [[ $1 != -- ]]; do wrapper+=("$1"); shift; done
  shift
  local rc=0
  : >"$LOG"; : >"$PYLOG"
  mkdir -p "$REPO/flow/build/$build"
  printf '%s' "$SENTINEL_TEXT" >"$REPO/flow/build/$build/$SENTINEL"
  rm -rf "${recs:?}/$SCRATCH_ID"
  KLT_STUB_MODE=$mode KLT_STUB_LOG="$LOG" KLT="$STUB" KLT_PY="$PYSTUB" PY_STUB_LOG="$PYLOG" \
    RECORD_ID=$SCRATCH_ID "${wrapper[@]}" >"$TMP/out" 2>"$TMP/err" || rc=$?
  local label
  label="[$(wrapper_label "${wrapper[@]}")] $mode"
  assert "$label: exits 2" check_rc "$rc" 2
  if [[ "$want_pdk" == yes ]]; then
    assert "$label: gate passed, reached pdk find" check_pdk
    assert "$label: pdk failure named" check_grep "$TMP/err" "cannot resolve the SG13G2 PDK root"
  else
    assert "$label: stopped before pdk find" check_no_pdk
  fi
  case $py in
    probed)  assert "$label: KLT_PY probed" check_py_ran ;;
    skipped) assert "$label: KLT_PY skipped" check_py_skipped ;;
  esac
  assert "$label: record absent" check_absent "$recs/$SCRATCH_ID"
  assert "$label: sentinel survives" check_sentinel "$REPO/flow/build/$build/$SENTINEL"
  local pat
  for pat in "$@"; do
    assert "$label: stderr names it ($pat)" check_grep "$TMP/err" "$pat"
  done
}

# Each wrapper is an array: its path, then the arguments it takes (none for
# the smoke and fabric runs; layout/run.sh names its position).
SMOKE=("$REPO/flow/smoke/run.sh");   SMOKE_RECS="$REPO/flow/smoke/records"
LAYOUT=("$REPO/layout/run.sh" --position x1y1); LAYOUT_RECS="$REPO/layout/records"
FABRIC=("$REPO/layout/fabric-2x2/run.sh"); FABRIC_RECS="$REPO/layout/fabric-2x2/records"

# The CLI gate cases every wrapper goes through, through the one gate:
# <flow/build name> <records dir> <KLT_PY once the CLI gate passes:
# probed|none> <wrapper argv...> -- <the wrapper invocation its mismatch
# hint names>
cli_cases() {
  local build=$1 recs=$2 py=$3; shift 3
  local wrapper=()
  while [[ $1 != -- ]]; do wrapper+=("$1"); shift; done
  shift
  local hint=$1 skip=none
  [[ $py == probed ]] && skip=skipped
  case_run "$build" "$recs" ok yes "$py" "${wrapper[@]}" -- "stub: not json"
  case_run "$build" "$recs" fail-after-json no "$skip" "${wrapper[@]}" -- "probe failed" "exited 17" \
    "stub: version probe failed after printing the pinned version"
  case_run "$build" "$recs" garbage-after-json no "$skip" "${wrapper[@]}" -- "probe failed" \
    "reported no .klayout_version" "stub: version probe wrote garbage after the json"
  case_run "$build" "$recs" empty no "$skip" "${wrapper[@]}" -- "reported no .klayout_version" \
    "stub: version probe wrote nothing"
  case_run "$build" "$recs" mismatch no "$skip" "${wrapper[@]}" -- "mismatch: required 0.30.12" \
    "observed 0.30.13" 'KLT="uvx' "rerun your original wrapper" "$hint" \
    "stub: version probe reported a different engine"
}

# finding: the recovery hint must not suggest invoking the shared runner,
# which dies on the unset wrapper variables ($0 used to expand to it), nor
# the shared gate.
hint_case() { # <wrapper argv...>
  local wrapper=("$@")
  local label
  label="[$(wrapper_label "${wrapper[@]}")] mismatch"
  : >"$LOG"
  KLT_STUB_MODE=mismatch KLT_STUB_LOG="$LOG" KLT="$STUB" KLT_PY="$PYSTUB" PY_STUB_LOG="$PYLOG" \
    RECORD_ID=$SCRATCH_ID "${wrapper[@]}" >/dev/null 2>"$TMP/err" || true
  assert "$label: hint never names the shared runner" check_not_grep "$TMP/err" "klt-flow.sh"
  assert "$label: hint never names the shared gate" check_not_grep "$TMP/err" "klt-engine-gate.sh"
}

cli_cases smoke "$SMOKE_RECS" none "${SMOKE[@]}" -- flow/smoke/run.sh
hint_case "${SMOKE[@]}"
cli_cases tile "$LAYOUT_RECS" none "${LAYOUT[@]}" -- "layout/run.sh --position x1y1"
hint_case "${LAYOUT[@]}"

# The fabric runner: the same CLI cases, each stopping before its KLT_PY
# binding check is invoked, then that check behind a passing CLI probe.
cli_cases fabric-2x2 "$FABRIC_RECS" probed "${FABRIC[@]}" -- layout/fabric-2x2/run.sh
hint_case "${FABRIC[@]}"
case_run fabric-2x2 "$FABRIC_RECS" py-mismatch no probed "${FABRIC[@]}" -- \
  "mismatch in KLT_PY: required 0.30.12" "observed '0.30.13'" \
  "stub: python probe reported a different engine"
case_run fabric-2x2 "$FABRIC_RECS" py-failure no probed "${FABRIC[@]}" -- \
  "mismatch in KLT_PY" "stub: python probe failed"

# Corrupt-pin case: append unparsable text to a scratch copy of the tree (the
# jq read must fail; the wrapper must reject before anything is written). The
# scratch wrapper runs against the scratch REPO (REPO resolves from the script
# location), so only the copy sees the corrupted pin.
pin_case() { # <flow/build name> <records dir> <wrapper argv...>, relative to the tree root
  local build=$1 recs=$2; shift 2
  local rel=$1; shift
  local tree="$TMP/repo"
  rm -rf "$tree"
  mkdir -p "$tree/flow/smoke" "$tree/layout/requests/positions/x1y1" "$tree/layout/fabric-2x2" "$tree/tiles" \
    "$tree/flow/build/$build"
  cp "$REPO/flow/klt-flow.sh" "$REPO/flow/klt-engine-gate.sh" "$REPO/flow/toolchain.json" "$tree/flow/"
  cp "$REPO/flow/smoke/run.sh" "$tree/flow/smoke/"
  cp "$REPO/layout/run.sh" "$tree/layout/"
  cp "$REPO/layout/requests/positions/x1y1/place-and-route.json" "$tree/layout/requests/positions/x1y1/"
  cp "$REPO/layout/fabric-2x2/run.sh" "$tree/layout/fabric-2x2/"
  printf 'this line is not json\n' >>"$tree/flow/toolchain.json"
  git -C "$tree" init -q
  printf '%s' "$SENTINEL_TEXT" >"$tree/flow/build/$build/$SENTINEL"
  local rc=0 label
  : >"$LOG"
  (cd "$tree" && KLT_STUB_MODE=ok KLT_STUB_LOG="$LOG" KLT="$STUB" KLT_PY="$PYSTUB" PY_STUB_LOG="$PYLOG" \
    RECORD_ID=$SCRATCH_ID "$tree/$rel" "$@") >"$TMP/out" 2>"$TMP/err" || rc=$?
  label="[$rel${*:+ $*}] corrupt-pin"
  assert "$label: exits 2" check_rc "$rc" 2
  assert "$label: pin read named" check_grep "$TMP/err" "cannot read .klayout.version"
  assert "$label: stopped before pdk find" check_no_pdk
  assert "$label: record absent" check_absent "$recs/$SCRATCH_ID"
  assert "$label: sentinel survives" check_sentinel "$tree/flow/build/$build/$SENTINEL"
}
pin_case smoke "$SMOKE_RECS" flow/smoke/run.sh
pin_case tile "$LAYOUT_RECS" layout/run.sh --position x1y1
pin_case fabric-2x2 "$TMP/repo/layout/fabric-2x2/records" layout/fabric-2x2/run.sh --tile-record tiles

# Run the flow past the engine gate in a separate tree, including its build
# scratch and each position's append-only record.
FLOW_TREE="$TMP/flow-repo"
mkdir -p "$FLOW_TREE/flow" "$FLOW_TREE/layout" "$FLOW_TREE/rtl/common"
cp "$REPO/flow/klt-flow.sh" "$REPO/flow/klt-engine-gate.sh" "$REPO/flow/toolchain.json" "$FLOW_TREE/flow/"
cp "$REPO/layout/run.sh" "$FLOW_TREE/layout/"
cp -R "$REPO/layout/requests" "$FLOW_TREE/layout/"
cp -R "$REPO/rtl/common/rtl" "$FLOW_TREE/rtl/common/"
git -C "$FLOW_TREE" init -q

run_all() {
  KLT_STUB_MODE=$1 KLT_STUB_LOG="$LOG" KLT="$STUB" RECORD_ID=$1 \
    bash "$FLOW_TREE/layout/run.sh" --all >"$TMP/out" 2>"$TMP/err"
}

rc=0
run_all synth-failure || rc=$?
recs="$FLOW_TREE/layout/records/synth-failure"
assert "all: synthesis exit 17 propagates" check_rc "$rc" 17
assert "all: failed synthesis exit is saved" check_grep "$recs/x1y1/synthesize.rc" 17
assert "all: failed synthesis stderr is saved" check_grep "$recs/x1y1/synthesize.stderr" "stub: synthesis failed"
assert "all: skipped place-and-route is recorded" check_grep "$recs/x1y1/place-and-route.not-run" "no netlist_path"
assert "all: stops before the second position" check_absent "$recs/x2y1"

rc=0
run_all erc-not-checked || rc=$?
recs="$FLOW_TREE/layout/records/erc-not-checked"
assert "all: clean ERC with antenna not checked permits success" check_rc "$rc" 0
for pos in x1y1 x2y1 x1y2 x2y2; do
  assert "all: $pos keeps the raw ERC exit 4" check_grep "$recs/$pos/erc.rc" 4
  assert "all: $pos reaches STA" check_grep "$recs/$pos/sta.rc" 0
done

rc=0
run_all erc-failure || rc=$?
recs="$FLOW_TREE/layout/records/erc-failure"
assert "all: exit 4 propagates when connectivity ERC is not clean" check_rc "$rc" 4
assert "all: failing ERC leaves the second position unstarted" check_absent "$recs/x2y1"

# Leave the tree as found (only the check's own scratch traces).
rm -f "$REPO/flow/build/smoke/$SENTINEL" "$REPO/flow/build/tile/$SENTINEL" \
  "$REPO/flow/build/fabric-2x2/$SENTINEL"
rm -rf "${SMOKE_RECS:?}/$SCRATCH_ID" "${LAYOUT_RECS:?}/$SCRATCH_ID" "${FABRIC_RECS:?}/$SCRATCH_ID"

echo
echo "engine-gate checks: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
