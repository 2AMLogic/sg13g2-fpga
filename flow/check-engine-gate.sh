#!/usr/bin/env bash
# Wrapper checks for the shared engine gate (flow/klt-engine-gate.sh; the gate
# is issue #130 review, the sharing issues #195 and #257). Rejected probes
# must exit 2 before PDK discovery, record creation or layout work:
#
#   fail-after-json     the probe prints the pinned version, then exits nonzero
#   garbage-after-json  the probe prints the pinned version, then unparsable
#                       text, and exits 0 (the jq read must still fail)
#   empty               the probe prints nothing and exits 0
#   mismatch            the probe reports a different engine
#   corrupt-pin         flow/toolchain.json does not parse (scratch copy of
#                       the tree; the committed pin is never touched)
#
# The two fabrics, joined top and supply controls also check KLT_PY after
# the CLI passes. Cover a wrong or missing Python version and a nonzero
# exit after printing the pin. Valid probes must reach the failing PDK stub.
# The --all cases also cover a failed synthesis and the ERC exit-4
# convention. The explicit PDK-root cases
# check that smoke and tile pass the selector to ERC without the unsupported
# root flag, while retaining the root for the other PDK-aware verbs. All
# wrappers run against stub tools. No PDK or EDA toolchain is needed.
# layout/run.sh takes the position it lays the tile out for (issue #190): the
# gate cases name one, and the scratch tree gets that position's request.
#
# Each failing stub case also writes a distinct marker to stderr, asserted to
# reach the caller alongside the wrapper's own diagnostic (issue #134): the
# gate replays the underlying command's stderr instead of discarding it.
#
# Usage: flow/check-engine-gate.sh
set -eu

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d)"
TMP="$(cd "$TMP" && pwd -P)"
trap 'rm -rf "$TMP"' EXIT
export TMPDIR="$TMP"

command -v jq >/dev/null || { echo "jq not on PATH" >&2; exit 1; }

SCRATCH_ID=engine-gate-check-new
EXISTING_ID=engine-gate-check
SENTINEL=.engine-gate-sentinel
SENTINEL_TEXT=survive
PASS=0
FAIL=0

# All wrapper runs share a disposable Git root. The checkout may already have
# records and build files with the exact names used by these checks.
mkdir "$TMP/repo"
cd "$TMP/repo"
unset GIT_DIR GIT_COMMON_DIR GIT_WORK_TREE GIT_INDEX_FILE
git init -q
mkdir -p flow/smoke layout/{fabric-2x2,fabric-2x2-cfgmem,top,loader} verification rtl/common tiles
cp "$REPO/flow/"{klt-flow.sh,klt-engine-gate.sh,capture-step.sh,toolchain.json} flow/
# The scratch copy names a klt tag no release carries, so the mismatch hint
# can only match it by reading flow/toolchain.json.
KLT_TAG=v0.0.0-engine-gate-check
jq --arg tag "$KLT_TAG" '.["klayout-tools"].release = $tag' "$REPO/flow/toolchain.json" >flow/toolchain.json
cp "$REPO/flow/smoke/"{run.sh,counter.v,*.json} flow/smoke/
cp "$REPO/layout/"{run.sh,erc-control.sh} layout/
for runner in fabric-2x2 fabric-2x2-cfgmem top; do
  cp "$REPO/layout/$runner/run.sh" "layout/$runner/"
done
cp "$REPO/verification/record-guard.sh" verification/
cp "$REPO/layout/loader/erc-negative-control.py" layout/loader/
echo fixture >tiles/logic_tile_cfg_latch.gds
cp -R "$REPO/layout/requests" layout/
cp -R "$REPO/rtl/common/rtl" rtl/common/

# Stub klt standing in for the real tool: version behavior selected by
# KLT_STUB_MODE, every invocation logged to KLT_STUB_LOG.
mkdir -p "$TMP/bin"
export PATH="$TMP/bin:$PATH"
STUB=engine-gate-test-klt
cat >"$TMP/bin/$STUB" <<'EOF'
#!/usr/bin/env bash
set -u
echo "stub: $*" >>"$KLT_STUB_LOG"
[[ " $* " == *" --check "* ]] && exit 0
case "${1:-}" in
  version)
    case "${KLT_STUB_MODE:-}" in
      ok|corrupt-pin|synth-failure|erc-not-checked|erc-failure|erc-clean|py-*) printf '{"klayout_version":"0.30.12"}\n'; exit 0 ;;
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
    build=$(dirname "$2")
    printf 'stub netlist\n' >"$build/synth.v"
    printf '{"netlist_path":"%s/synth.v"}\n' "$build" ;;
  place-and-route)
    build=$(dirname "$2")
    if [[ " $* " == *" --eco "* ]]; then
      printf 'repaired DEF\n' >"$build/repaired.def"
      printf 'repaired netlist\n' >"$build/repaired.v"
      printf '{"def_path":"%s/repaired.def","verilog_path":"%s/repaired.v"}\n' "$build" "$build"
      exit "${STUB_ECO_RC:-0}"
    elif [[ " $* " == *" --from-def "* ]]; then
      # The merged stream identifies exactly which DEF the runner supplied.
      cp "$4" "$build/merged.gds" || exit 1
      printf '{"gds_path":"%s/merged.gds"}\n' "$build"
      exit 0
    fi
    touch "$build"/routed.{gds,def,v}
    printf '{"gds_path":"%s/routed.gds","def_path":"%s/routed.def","verilog_path":"%s/routed.v"}\n' "$build" "$build" "$build" ;;
  extract)
    if [[ " $* " == *" --parasitics "* ]]; then
      printf 'stub SPEF\n' >flow/build/tile/logic_tile_routed.spef
    fi
    printf '{}\n' ;;
  erc)
    if [[ " $* " == *" --pdk-root "* || " $* " != *" --pdk ihp-sg13g2 "* ]]; then
      echo 'stub: ERC requires --pdk ihp-sg13g2 and rejects --pdk-root' >&2
      exit 2
    fi
    if [[ $KLT_STUB_MODE == erc-clean ]]; then
      printf '{"erc_status":"clean","status":"clean"}\n'
      exit 0
    fi
    if [[ $KLT_STUB_MODE == erc-failure ]]; then
      printf '{"erc_status":"violations","status":"not_checked"}\n'
    else
      printf '{"erc_status":"clean","status":"not_checked"}\n'
    fi
    exit 4 ;;
  sta)
    build=$(dirname "$2")
    mkdir -p "$build/.klt/sta"
    # Like klt, name the script after the input DEF (an ECO's is not the top's).
    def=$(jq -r '.def' "$2")
    [[ -n "${STUB_STA_NO_TCL:-}" ]] || touch "$build/.klt/sta/sta_$(basename "$def" .def).tcl"
    printf '{}\n' ;;
  drc|lvs) printf '{}\n' ;;
  *) echo "klt stub: unexpected invocation: $*" >&2; exit 9 ;;
esac
EOF
chmod +x "$TMP/bin/$STUB"
LOG="$TMP/stub.log"

# Stub python for the runners' KLT_PY binding check: the version it
# prints is selected by KLT_STUB_MODE, every invocation logged to PY_STUB_LOG.
PYSTUB=engine-gate-test-python
cat >"$TMP/bin/$PYSTUB" <<'EOF'
#!/usr/bin/env bash
set -u
echo "stub: $*" >>"$PY_STUB_LOG"
case "${KLT_STUB_MODE:-}" in
  ok) printf '0.30.12\n' ;;
  py-mismatch) printf '0.30.13\n'; echo 'stub: python probe reported a different engine' >&2 ;;
  py-empty) echo 'stub: python probe wrote nothing' >&2 ;;
  py-failure) printf '0.30.12\n'; echo 'stub: python probe failed after printing the pin' >&2; exit 17 ;;
  *) echo "python stub: unknown KLT_STUB_MODE '${KLT_STUB_MODE:-}'" >&2; exit 9 ;;
esac
EOF
chmod +x "$TMP/bin/$PYSTUB"
ln -s "$PYSTUB" "$TMP/bin/uvx"
PYLOG="$TMP/py-stub.log"

check_rc()       { [[ "$1" -eq "$2" ]]; }
check_absent()   { [[ ! -e "$1" ]]; }
check_sentinel() { [[ -f "$1" && "$(cat "$1")" == "$SENTINEL_TEXT" ]]; }
check_pdk()      { grep -q '^stub: pdk ' "$LOG"; }
check_only_version() { [[ -s "$LOG" ]] && ! grep -qvxF 'stub: version --format json' "$LOG"; }
check_py_ran()   { [[ $(wc -l <"$PYLOG") -eq 1 ]] && grep -qF "stub: $1 " "$PYLOG"; }
check_py_skipped() { [[ ! -s "$PYLOG" ]]; }
check_grep()     { grep -qF -- "$2" "$1"; }
check_not_grep() { ! grep -qF -- "$2" "$1"; }

assert() { # <label> <check-function args...>
  local label=$1; shift
  if "$@"; then
    PASS=$((PASS + 1)); echo "ok   $label"
  else
    FAIL=$((FAIL + 1)); echo "FAIL $label"
  fi
}

# one gate case: <flow/build name> <records dir> <mode> <PDK error or no>
# <KLT_PY: probed|default|skipped> <wrapper argv...> -- <fixed strings
# that must appear in stderr...>
case_run() {
  local build=$1 recs=$2 mode=$3 pdk_error=$4 py=$5; shift 5
  local wrapper=()
  while [[ $1 != -- ]]; do wrapper+=("$1"); shift; done
  shift
  local rc=0
  : >"$LOG"; : >"$PYLOG"
  KLT_STUB_MODE=$mode KLT_STUB_LOG="$LOG" KLT="$STUB" KLT_ERC="$STUB" KLT_PY="env $PYSTUB" PY_STUB_LOG="$PYLOG" \
    RECORD_ID=$SCRATCH_ID "${wrapper[@]}" >"$TMP/out" 2>"$TMP/err" || rc=$?
  local label
  label="[${wrapper[*]}] $mode"
  assert "$label: exits 2" check_rc "$rc" 2
  if [[ "$pdk_error" != no ]]; then
    assert "$label: gate passed, reached pdk find" check_pdk
    assert "$label: pdk failure named" check_grep "$TMP/err" "$pdk_error"
  else
    assert "$label: stopped before pdk find or layout" check_only_version
  fi
  case $py in
    probed)  assert "$label: KLT_PY probed" check_py_ran "-c" ;;
    default) assert "$label: default pinned Python probed" check_py_ran "--from klayout==$(jq -r .klayout.version flow/toolchain.json) python -c" ;;
    skipped) assert "$label: KLT_PY skipped" check_py_skipped ;;
  esac
  assert "$label: record absent" check_absent "$recs/$SCRATCH_ID"
  assert "$label: sentinel survives" check_sentinel "flow/build/$build/$SENTINEL"
  local pat
  for pat in "$@"; do
    assert "$label: stderr names it ($pat)" check_grep "$TMP/err" "$pat"
  done
}

SMOKE=(flow/smoke/run.sh); SMOKE_RECS=flow/smoke/records
LAYOUT=(layout/run.sh --position x1y1); LAYOUT_RECS=layout/records
FABRIC=(layout/fabric-2x2/run.sh --tile-record tiles); FABRIC_RECS=layout/fabric-2x2/records

for build in smoke tile fabric-2x2 fabric-2x2-cfgmem top supply-check; do
  mkdir -p "flow/build/$build"
  printf '%s' "$SENTINEL_TEXT" >"flow/build/$build/$SENTINEL"
done
printf '%s\n' '{"status":"preserved"}' >"$TMP/existing-summary.json"
existing_records=("$SMOKE_RECS/$EXISTING_ID" "$LAYOUT_RECS/$EXISTING_ID/x1y1" "$FABRIC_RECS/$EXISTING_ID")
for record in "${existing_records[@]}"; do
  mkdir -p "$record"
  cp "$TMP/existing-summary.json" "$record/summary.json"
done

PDK_ERROR="cannot resolve the SG13G2 PDK root"

# Run the CLI cases and, for runners that use Python, the binding cases:
# <flow/build name> <records dir> <KLT_PY once the CLI gate passes:
# probed|skipped> <wrapper argv...> -- <invocation in mismatch hint> [PDK error]
gate_cases() {
  local build=$1 recs=$2 py=$3; shift 3
  local wrapper=()
  while [[ $1 != -- ]]; do wrapper+=("$1"); shift; done
  shift
  local hint=$1
  case_run "$build" "$recs" ok "${2:-$PDK_ERROR}" "$py" "${wrapper[@]}" -- "stub: not json"
  case_run "$build" "$recs" fail-after-json no skipped "${wrapper[@]}" -- "probe failed" "exited 17" \
    "stub: version probe failed after printing the pinned version"
  case_run "$build" "$recs" garbage-after-json no skipped "${wrapper[@]}" -- "probe failed" \
    "reported no .klayout_version" "stub: version probe wrote garbage after the json"
  case_run "$build" "$recs" empty no skipped "${wrapper[@]}" -- "reported no .klayout_version" \
    "stub: version probe wrote nothing"
  case_run "$build" "$recs" mismatch no skipped "${wrapper[@]}" -- "mismatch: required 0.30.12" \
    "observed 0.30.13" 'KLT="uvx' "klayout-tools@$KLT_TAG --with" "rerun your original wrapper" "$hint" \
    "stub: version probe reported a different engine"
  if [[ $py == probed ]]; then
    case_run "$build" "$recs" py-mismatch no probed "${wrapper[@]}" -- \
      "mismatch in KLT_PY: required 0.30.12" "observed '0.30.13'" "  klt> stub: python probe reported a different engine"
    case_run "$build" "$recs" py-empty no probed "${wrapper[@]}" -- \
      "mismatch in KLT_PY" "observed 'none'" "  klt> stub: python probe wrote nothing"
    local marker=engine-gate-test-private-value
    case_run "$build" "$recs" py-failure no probed env KLT_PY="env TEST_VALUE=$marker $PYSTUB" "${wrapper[@]}" -- \
      "probe failed in KLT_PY" "exited 17" "required: 0.30.12" "  klt> stub: python probe failed after printing the pin"
    assert "[$build] py-failure: stderr omits the override value" check_not_grep "$TMP/err" "$marker"
  fi
}

# finding: the recovery hint must not suggest invoking the shared runner,
# which dies on the unset wrapper variables ($0 used to expand to it), nor
# the shared gate.
hint_case() { # <wrapper argv...>
  local wrapper=("$@")
  local label
  label="[${wrapper[*]}] mismatch"
  : >"$LOG"
  KLT_STUB_MODE=mismatch KLT_STUB_LOG="$LOG" KLT="$STUB" KLT_PY="$PYSTUB" PY_STUB_LOG="$PYLOG" \
    RECORD_ID=$EXISTING_ID "${wrapper[@]}" >/dev/null 2>"$TMP/err" || true
  assert "$label: hint printed with an existing record" check_grep "$TMP/err" "rerun your original wrapper"
  assert "$label: hint never names the shared runner" check_not_grep "$TMP/err" "klt-flow.sh"
  assert "$label: hint never names the shared gate" check_not_grep "$TMP/err" "klt-engine-gate.sh"
}

gate_cases smoke "$SMOKE_RECS" skipped "${SMOKE[@]}" -- flow/smoke/run.sh
hint_case "${SMOKE[@]}"

# Probe a separately selected ECO command only when an ECO will run. The
# primary probe passes in every case. PDK discovery is the positive control.
bad_eco="env KLT_STUB_MODE=mismatch $STUB"
case_run smoke "$SMOKE_RECS" ok no skipped env FLOW_ECO=eco.json KLT_ECO="$bad_eco" "${SMOKE[@]}" -- \
  "mismatch in KLT_ECO" "observed 0.30.13" "stub: version probe reported a different engine"
case_run smoke "$SMOKE_RECS" ok no skipped env FLOW_ECO=eco.json KLT_ECO="env KLT_STUB_MODE=fail-after-json $STUB" "${SMOKE[@]}" -- \
  "exited 17" "stub: version probe failed after printing the pinned version"
case_run smoke "$SMOKE_RECS" ok "$PDK_ERROR" skipped env FLOW_ECO=eco.json KLT_ECO="env $STUB" "${SMOKE[@]}" --
case_run smoke "$SMOKE_RECS" ok "$PDK_ERROR" skipped env FLOW_ECO= KLT_ECO="$bad_eco" "${SMOKE[@]}" --
gate_cases tile "$LAYOUT_RECS" skipped "${LAYOUT[@]}" -- "layout/run.sh --position x1y1"
hint_case "${LAYOUT[@]}"
case_run tile "$LAYOUT_RECS" mismatch no skipped "${LAYOUT[@]}" --pdk-root '/tmp/IHP PDK' -- \
  'layout/run.sh --position x1y1 --pdk-root /tmp/IHP\ PDK'

gate_cases fabric-2x2 "$FABRIC_RECS" probed "${FABRIC[@]}" -- layout/fabric-2x2/run.sh
hint_case "${FABRIC[@]}"
case_run fabric-2x2 "$FABRIC_RECS" ok "$PDK_ERROR" default env -u KLT_PY "${FABRIC[@]}" --
case_run fabric-2x2 "$FABRIC_RECS" ok no skipped env KLT_PY="$TMP/bin/missing-python" "${FABRIC[@]}" -- \
  "probe failed in KLT_PY" "exited 127" "  klt> " "$TMP/bin/missing-python"
gate_cases fabric-2x2-cfgmem layout/fabric-2x2-cfgmem/records probed \
  layout/fabric-2x2-cfgmem/run.sh --tile-record tiles -- layout/fabric-2x2-cfgmem/run.sh
gate_cases top layout/top/records probed layout/top/run.sh -- layout/top/run.sh "no SG13G2 PDK"
gate_cases supply-check control-records probed layout/erc-control.sh tiles/logic_tile_cfg_latch.gds \
  tile layout/requests/erc-spec.json "control-records/$SCRATCH_ID" -- layout/erc-control.sh "  klt> stub: not json"

# Corrupt only the fixture's pin. Check the same record and build paths that
# each wrapper would write on success.
pin_case() {
  local build=$1 recs=$2; shift 2
  case_run "$build" "$recs" corrupt-pin no skipped "$@" --
  assert "[$*] corrupt-pin: pin read named" check_grep "$TMP/err" "cannot read .klayout.version"
}
printf 'this line is not json\n' >>flow/toolchain.json
pin_case smoke "$SMOKE_RECS" "${SMOKE[@]}"
pin_case tile "$LAYOUT_RECS" "${LAYOUT[@]}"
pin_case fabric-2x2 "$FABRIC_RECS" "${FABRIC[@]}"
cp "$REPO/flow/toolchain.json" flow/

run_all() {
  KLT_STUB_MODE=$1 KLT_STUB_LOG="$LOG" KLT="$STUB" RECORD_ID=$1 \
    bash layout/run.sh --all >"$TMP/out" 2>"$TMP/err"
}

rc=0
run_all synth-failure || rc=$?
recs="$LAYOUT_RECS/synth-failure"
assert "all: synthesis exit 17 propagates" check_rc "$rc" 17
assert "all: failed synthesis exit is saved" check_grep "$recs/x1y1/synthesize.rc" 17
assert "all: failed synthesis keeps its empty envelope" cmp -s "$recs/x1y1/synthesize.json" /dev/null
assert "all: failed synthesis stderr is saved" check_grep "$recs/x1y1/synthesize.stderr" "stub: synthesis failed"
assert "all: skipped place-and-route is recorded" check_grep "$recs/x1y1/place-and-route.not-run" "no netlist_path"
assert "all: stops before the second position" check_absent "$recs/x2y1"

rc=0
run_all erc-not-checked || rc=$?
recs="$LAYOUT_RECS/erc-not-checked"
assert "all: clean ERC with antenna not checked permits success" check_rc "$rc" 0
for pos in x1y1 x2y1 x1y2 x2y2; do
  assert "all: $pos keeps the raw ERC exit 4" check_grep "$recs/$pos/erc.rc" 4
  assert "all: $pos reaches STA" check_grep "$recs/$pos/sta.rc" 0
done

rc=0
run_all erc-failure || rc=$?
recs="$LAYOUT_RECS/erc-failure"
assert "all: exit 4 propagates when connectivity ERC is not clean" check_rc "$rc" 4
assert "all: failing ERC leaves the second position unstarted" check_absent "$recs/x2y1"

# Run both shared-runner entry points all the way through ERC and STA.
explicit_root_case() {
  local rec=$1; shift
  local rc=0 label="[$*] explicit PDK root"
  : >"$LOG"
  KLT_STUB_MODE=erc-clean KLT_STUB_LOG="$LOG" KLT="$STUB" RECORD_ID=explicit-root \
    "$@" --pdk-root /mock-pdk >"$TMP/out" 2>"$TMP/err" || rc=$?
  assert "$label: wrapper exits 0" check_rc "$rc" 0
  assert "$label: ERC exits 0" grep -qxF 0 "$rec/erc.rc"
  assert "$label: successful ERC drops empty stderr" check_absent "$rec/erc.stderr"
  assert "$label: ERC freshness check exits 0" grep -qxF 0 "$rec/erc.check.rc"
  assert "$label: ERC gets PDK selector" grep -qE '^stub: erc .*--deck sg13g2 --pdk ihp-sg13g2 --format json$' "$LOG"
  for verb in pdk synthesize place-and-route drc sta; do
    assert "$label: $verb retains root" grep -qE "^stub: $verb .*--pdk ihp-sg13g2 --pdk-root /mock-pdk " "$LOG"
  done
  assert "$label: synthesis freshness check retains root" grep -qE '^stub: synthesize .*--pdk-root /mock-pdk --check ' "$LOG"
}
explicit_root_case "$SMOKE_RECS/explicit-root" "${SMOKE[@]}"
explicit_root_case "$LAYOUT_RECS/explicit-root/x1y1" "${LAYOUT[@]}"

# A successful ECO must supply every downstream artifact. Even if a failed
# ECO emits paths, its output and the original route must stay out of the record.
printf '{}\n' >flow/smoke/eco.json
for eco_rc in 0 17; do
  rec="$SMOKE_RECS/eco-$eco_rc"
  rc=0
  FLOW_ECO=eco.json KLT="$STUB" KLT_ECO="env STUB_ECO_RC=$eco_rc $STUB" \
    KLT_STUB_MODE=erc-clean KLT_STUB_LOG="$LOG" RECORD_ID="eco-$eco_rc" \
    "${SMOKE[@]}" >"$TMP/out" 2>"$TMP/err" || rc=$?
  assert "ECO exit $eco_rc propagates" check_rc "$rc" "$eco_rc"
  if [[ $eco_rc == 0 ]]; then
    assert "merged stream came from repaired DEF" grep -qx 'repaired DEF' "$rec/counter.gds"
    assert "record contains the repaired netlist" grep -qx 'repaired netlist' "$rec/counter.routed.v"
    assert "STA receives repaired DEF" jq -e '.def | endswith("/repaired.def")' flow/build/smoke/sta.json
    assert "record keeps the repaired DEF's STA script" test -f "$rec/sta.tcl"
  else
    assert "failed ECO publishes no stream" check_absent "$rec/counter.gds"
    assert "failed ECO publishes no netlist" check_absent "$rec/counter.routed.v"
    assert "failed ECO skips stream merge" test -f "$rec/from-def.not-run"
    assert "failed ECO skips STA" test -f "$rec/sta.not-run"
  fi
done

# An STA step that exits 0 but leaves no script to keep must fail the run.
rec="$SMOKE_RECS/sta-no-tcl"
rc=0
STUB_STA_NO_TCL=1 KLT="$STUB" KLT_STUB_MODE=erc-clean KLT_STUB_LOG="$LOG" \
  RECORD_ID=sta-no-tcl "${SMOKE[@]}" >"$TMP/out" 2>"$TMP/err" || rc=$?
assert "missing STA script fails the run" check_rc "$rc" 1
assert "missing STA script is reported" grep -qF 'sta: STA script not retained' "$TMP/err"

for record in "${existing_records[@]}"; do
  assert "$record: existing record survives" cmp -s "$TMP/existing-summary.json" "$record/summary.json"
done

echo
echo "engine-gate checks: $PASS passed, $FAIL failed"
[[ $FAIL -eq 0 ]]
