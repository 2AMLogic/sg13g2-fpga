#!/usr/bin/env bash
# The configuration loader and the 2x2 fabric in one layout, `demo_2x2`
# (issue #250), from the two macros' committed records. Nothing inside either
# macro is re-made: the top places the two streams, routes the signals between
# them (klt place-and-route, hard macros, Metal2-Metal5), stitches the
# supplies in TopMetal1/TopMetal2 (stitch.py), and checks the result.
#
# Usage: layout/top/run.sh
# Env: KLT=<klt command> (default: klt; it must run the flow/toolchain.json
#      KLayout engine), LOADER_RECORD / FABRIC_RECORD (repo-relative record
#      directories), RECORD_ID to override, KLT_ERC=<klt command> for `klt erc`.
# `klt erc` alone runs under a later klt than the other steps: the pinned
# release holds every gate to the no-diode antenna limit, and the PDK's limit
# for a net with a connected diffusion (here the loader's drivers) arrived with
# klayout-tools#11761. The pinned release's verdict is recorded beside it
# (erc-pinned.json) and does not decide the run.
# Records: layout/top/records/<id>/ (append-only, never overwritten).
# Exit: 0 only when every step passes, every negative control fails as it
# must, and the frame stream test passes on the LVS reference netlist.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"
scratch_lock flow/build/top.lock || exit 1
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
KLT=${KLT:-klt}
klt_engine_gate "layout/top/run.sh"
KLT_PY=${KLT_PY:-uvx --from klayout=="$EXPECTED_KLAYOUT" python}
PDK=ihp-sg13g2
PDK_ROOT=$($KLT pdk find --pdk "$PDK" --format json | jq -er .root) || { echo "no SG13G2 PDK" >&2; exit 2; }
export PDK_ROOT PDK
KLT_ERC=${KLT_ERC:-uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@bd9b48408a33b82d6c2d95ffb8a5f298570ae40b --with klayout==$EXPECTED_KLAYOUT klt}
(KLT=$KLT_ERC klt_engine_gate "layout/top/run.sh" KLT_ERC) || exit $?

LOADER_RECORD=${LOADER_RECORD:-layout/loader/records/20261229T113832Z-87231f0}
FABRIC_RECORD=${FABRIC_RECORD:-layout/fabric-2x2/records/20261225-db589e1}
LOADER_GDS=$LOADER_RECORD/cfg_loader.gds
LOADER_V=$LOADER_RECORD/cfg_loader.routed.v
FABRIC_GDS=$FABRIC_RECORD/fabric_2x2.gds
FABRIC_V=$FABRIC_RECORD/fabric_2x2.lvs.v
ID="${RECORD_ID:-$(date -u +%Y%m%dT%H%M%SZ)-$(git rev-parse --short HEAD)}"
REC=layout/top/records/$ID
B=flow/build/top
[[ -e "$REC" ]] && { echo "record $REC exists; records are append-only" >&2; exit 2; }
for f in "$LOADER_GDS" "$LOADER_V" "$FABRIC_GDS" "$FABRIC_V" "$LOADER_RECORD/extract-parasitics.json"; do
  [[ -s "$f" ]] || { echo "missing $f" >&2; exit 2; }
done
mkdir -p "$REC/control" || exit 2
rm -rf flow/build/top && mkdir -p "$B/swap" || exit 2
sha256sum "$LOADER_GDS" "$LOADER_V" "$FABRIC_GDS" "$FABRIC_V" "$LOADER_RECORD/extract-parasitics.json" \
  layout/records/20261224-83b43eb/x?y?/extract-parasitics.json >"$REC/inputs.sha256" || exit 2

RC=0
fail() { echo "FAIL: $*" >&2; RC=1; }
die() { echo "FAIL: $*" >&2; exit 1; }
# step <name> <command...>: keep the stdout envelope, stderr and exit code.
step() {
  local name=$1 rc; shift
  echo "== $name"
  "$@" >"$REC/$name.json" 2>"$REC/$name.stderr"; rc=$?
  echo "$rc" >"$REC/$name.rc"
  [[ -s "$REC/$name.stderr" ]] || rm -f "${REC:?}/${name:?}.stderr"
  echo "   exit $rc"; return "$rc"
}

# 1. abstracts of the two macros
for m in "cfg_loader $LOADER_GDS $LOADER_V" "fabric_2x2 $FABRIC_GDS $FABRIC_V"; do
  read -r top gds v <<<"$m"
  $KLT_PY "$HERE/sockets.py" "$gds" "$v" "$top" "$B/$top.socket.json" || die "socket $top"
  step "lef-$top" $KLT lef-abstract "$gds" --socket "$B/$top.socket.json" --macro-name "$top" \
    --cell-library sg13g2_stdcell --pdk "$PDK" -o "$B/$top.lef" --format json || die "lef-abstract $top"
  cp "$B/$top.socket.json" "$B/$top.lef" "$REC/" && cp "$gds" "$B/$top.gds" || die "copy $top"
done

# 2. the connection list and the two netlists
python3 "$HERE/netlist.py" "$LOADER_V" "$FABRIC_V" "$B" || die "netlist"
cp "$B/demo_2x2.v" "$B/demo_2x2.lvs.v" "$B/links.json" "$REC/" || die "copy netlists"

# 3. place and route (signals only; the macros are fixed)
cp "$HERE/requests/place-and-route.json" "$B/" && cp "$B/place-and-route.json" "$REC/place-and-route.request.json" ||
  die "copy request"
step place-and-route $KLT place-and-route "$B/place-and-route.json" --pdk "$PDK" --threads 2 --format json ||
  die "place-and-route"
field() { jq -er "$1 | if type==\"object\" then .path else . end" "$REC/place-and-route.json"; }
ROUTED=$(field .gds_path) && DEF=$(field .def_path) && RV=$(field .verilog_path) || die "no routed outputs"
cp "$DEF" "$REC/demo_2x2.def" && cp "$RV" "$REC/demo_2x2.routed.v" || die "copy routed outputs"
# The LVS reference holds no cell the router added at the top.
! grep -q 'sg13g2_' "$REC/demo_2x2.routed.v" || die "the router added cells at the top; the reference lacks them"

# 4. supply stitch, and each macro checked against its committed stream
GDS="$REC/demo_2x2.gds"
$KLT_PY "$HERE/stitch.py" "$ROUTED" "$LOADER_GDS" "$FABRIC_GDS" "$B/place-and-route.json" "$GDS" \
  --report "$REC/stitch.json" || die "stitch"

# 5. DRC, LVS, ERC
jq --arg g "$REPO/$GDS" '.file=$g' "$HERE/requests/drc.json" >"$B/drc.json"
step drc $KLT drc "$B/drc.json" --format json || fail "drc"
[[ $(jq -r .status "$REC/drc.json") == clean ]] || fail "drc is not clean"
# lvs <extract step> <lvs step> <netlist out> <stream> <reference>
lvs() {
  step "$1" $KLT extract "$4" --deck sg13g2 --top demo_2x2 --pdk "$PDK" \
    --abstract-cells 'sg13g2_*' --def-net-names -o "$3" --format json || return 1
  jq --arg l "$REPO/$3" --arg r "$REPO/$5" '.layout.netlist=$l | .reference.netlist=$r' \
    "$HERE/requests/lvs.json" >"$B/request-$(basename "$2").json"
  step "$2" $KLT lvs "$B/request-$(basename "$2").json" --format json
}
lvs extract lvs "$REC/demo_2x2.gate.spice" "$GDS" "$REC/demo_2x2.lvs.v" || fail "lvs"
[[ $(jq -r .status "$REC/lvs.json") == match ]] || fail "lvs is not match"
erc() { # <klt command> <stream>
  $1 erc "$2" layout/top/requests/erc-spec.json --top demo_2x2 --deck sg13g2 --pdk "$PDK" --format json
}
step erc erc "$KLT_ERC" "$GDS"
step erc-pinned erc "$KLT" "$GDS"
jq -e '.erc_status == "clean" and ([.gates[] | select(.antenna_verdict == "violate")] | length == 0)' \
  "$REC/erc.json" >/dev/null || fail "erc reports a supply or antenna violation"
for c in drc lvs erc; do
  tool=$KLT; [[ $c == erc ]] && tool=$KLT_ERC
  $tool "$c" --check "$REC/$c.json" >"$REC/$c.check.txt" 2>&1; rc=$?
  echo "$rc" >"$REC/$c.check.rc"; echo "== $c --check: exit $rc"
  [[ $rc -eq 0 ]] || fail "$c --check"
done

# 6. negative controls: each must fail
$KLT_PY "$HERE/open-wire.py" "$GDS" "$REC/demo_2x2.def" 'x1y1_cfg[0]' "$B/open.gds" >"$REC/control/open.txt" ||
  die "open-wire"
lvs control/open-extract control/open-lvs "$B/open.gate.spice" "$B/open.gds" "$REC/demo_2x2.lvs.v"
[[ $(jq -r .status "$REC/control/open-lvs.json") == mismatch ]] || fail "LVS did not report the opened wire"
python3 "$HERE/netlist.py" "$LOADER_V" "$FABRIC_V" "$B/swap" --swap 'x1y1_cfg[0]' 'x2y2_cfg[5]' >/dev/null ||
  die "swapped reference"
cp "$B/swap/demo_2x2.lvs.v" "$REC/control/swapped.lvs.v" || die "copy swapped reference"
lvs control/swap-extract control/swap-lvs "$B/swap.gate.spice" "$GDS" "$REC/control/swapped.lvs.v"
[[ $(jq -r .status "$REC/control/swap-lvs.json") == mismatch ]] || fail "LVS did not report the swapped wires"
$KLT_PY "$HERE/stitch.py" "$ROUTED" "$LOADER_GDS" "$FABRIC_GDS" "$B/place-and-route.json" "$B/cut.gds" \
  --cut VDD --report "$REC/control/cut-stitch.json" >/dev/null || die "cut stitch"
step control/cut-erc erc "$KLT_ERC" "$B/cut.gds"
jq -e '.erc_status == "violations" and any(.erc_findings[]; .rule == "erc.unconnected_net" and .net == "VDD")' \
  "$REC/control/cut-erc.json" >/dev/null || fail "the supply check did not report the cut supply"

# 7. the frame stream test on the LVS reference netlist
echo "== frame stream test"
verification/fabric-2x2-loader.sh --joined "$REC/demo_2x2.lvs.v" --out "$REC/bench" >"$REC/bench.txt" 2>&1; rc=$?
echo "$rc" >"$REC/bench.rc"
[[ $rc -eq 0 ]] || fail "frame stream test"

# 8. wires at the top and timing
step extract-parasitics $KLT extract "$GDS" --deck sg13g2 --top demo_2x2 --pdk "$PDK" \
  --abstract-cells cfg_loader --abstract-cells fabric_2x2 --abstract-cells 'sg13g2_*' \
  --abstract-cell-lef "$B/cfg_loader.lef" --abstract-cell-lef "$B/fabric_2x2.lef" \
  --def-net-names --def-pins "$REC/demo_2x2.def" --parasitics --no-netlist --format json ||
  fail "extract-parasitics"
python3 "$HERE/timing.py" "$REC" "$LOADER_RECORD" "$REC/extract-parasitics.json" || fail "timing"

python3 "$HERE/summarize.py" "$REC" || fail "summarize"
# Large files no `--check` reads are kept compressed (after summarize read them).
gzip -n -9 "$REC/erc-pinned.json" "$REC/extract-parasitics.json" "$REC/control/cut-erc.json" || fail "gzip"
echo "record: $REC (exit $RC)"
exit "$RC"
