#!/usr/bin/env bash
# verification/fabric-2x2-gatelevel.sh -- the cross-tile configuration test on
# the netlist of the assembled 2x2 fabric (issue #219).
#
# Applies the decoded configurations of verification/bitstream-2x2/ to the four
# cfg buses of the committed, LVS-matched fabric_2x2.lvs.v and runs
# verification/gatelevel/tb_fabric_gatelevel.v (which includes
# verification/gatelevel/fabric_2x2_harness.vh: the harness loopbacks, the
# forced LUT input pins and the parity test) three times:
#   * cross_tile.cfg must pass all 96 checks;
#   * perturbed.cfg must fail exactly 32 of them;
#   * cross_tile.cfg on a scratch copy of the netlist with x2y1_w_out[0] cut
#     between the tiles (its 9 X1Y1 loads moved to an undriven wire) must fail
#     48 of them, all unknown values.
#
# Functional only: no timing, and no FABulous frame stream is loaded.
#
# Not part of verification/run.sh or cold-start.sh: it needs the SG13G2 cell
# models from the PDK, which those do not fetch.
#
# Usage: verification/fabric-2x2-gatelevel.sh [--out DIR]
#   --out DIR   also keep the logs and hashes in DIR (must be empty or absent;
#               results are append-only evidence)
# Host prerequisites: iverilog/vvp at the flow/toolchain.json pin, klt (to
# locate the PDK; override with KLT=<cmd>), jq, the ihp-sg13g2 PDK.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"
KLT=${KLT:-klt}
RUN="flow/build/fabric-2x2-gatelevel"
NETLIST="layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v"
NETLIST_SHA256="c7f6521ea9d3a66ebabe69c83e76038953146a421f13e63c3ebb7a1558ba4c66"
FIXDIR="verification/bitstream-2x2"
TB="verification/gatelevel/tb_fabric_gatelevel.v"
SIM_TIMEOUT_SECONDS="${SIM_TIMEOUT_SECONDS:-600}"
die() { echo "error: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"

OUT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
# One run per worktree: the scratch paths below are fixed (the records name them).
scratch_lock flow/build/fabric-2x2-gatelevel.lock || exit 1
if [[ -n "$OUT" && -e "$OUT" && -n "$(ls -A "$OUT")" ]]; then
    die "$OUT is not empty; records are append-only"
fi

got="$(sha256sum "$NETLIST" | cut -d' ' -f1)"
[[ "$got" == "$NETLIST_SHA256" ]] \
    || die "$NETLIST sha256 $got, expected $NETLIST_SHA256; not running"
for c in cross_tile perturbed; do
    want="$(awk -v n="$c.cfg" '$2 == n { print $1 }' "$FIXDIR/PROVENANCE.txt")"
    [[ "$(sha256sum "$FIXDIR/$c.cfg" | cut -d' ' -f1)" == "$want" ]] \
        || die "$FIXDIR/$c.cfg differs from its PROVENANCE.txt sha256"
done

# shellcheck source=verification/common/flow/toolchain-pins.sh
source "$REPO/verification/common/flow/toolchain-pins.sh"
ICARUS_PIN="$(pin icarus-verilog version)"
ICARUS_BANNER="$(iverilog -V 2>&1 | sed -n 1p)"
icarus_banner_is_pinned "$ICARUS_BANNER" || die "iverilog $ICARUS_BANNER is not the pinned $ICARUS_PIN"

PDK_JSON="$($KLT pdk find --pdk ihp-sg13g2 --format json)" || die "ihp-sg13g2 PDK not found"
LIB="$(jq -r .root <<<"$PDK_JSON")/ihp-sg13g2/libs.ref/sg13g2_stdcell/verilog"
MODELS=("$LIB/sg13g2_stdcell.v" "$LIB/sg13g2_udp.v")
for f in "${MODELS[@]}"; do [[ -s "$f" ]] || die "missing cell model $f"; done

rm -rf "$RUN"; mkdir -p "$RUN"
# The cut: x2y1_w_out[0] keeps its X2Y1 driver; the cell inputs that read it
# (all in X1Y1) move to a wire nothing drives.
sed -E -e 's/(\.A[0-3]\()x2y1_w_out\[0\]\)/\1cut_x2y1_w_out_0)/' \
    -e '/^    wire \[3:0\] x2y1_w_out;/a\    wire cut_x2y1_w_out_0;' "$NETLIST" > "$RUN/cut.v"
[[ "$(grep -c '(cut_x2y1_w_out_0)' "$RUN/cut.v")" -eq 9 ]] || die "the cut did not move exactly 9 loads"

compile() {  # compile <name> <netlist>
    iverilog -g2012 -s tb_fabric_gatelevel -I "$(dirname "$TB")" -o "$RUN/$1.vvp" "$2" "${MODELS[@]}" "$TB" \
        > "$RUN/$1.compile.log" 2>&1 \
        || { tail -20 "$RUN/$1.compile.log" >&2; die "iverilog compile failed ($RUN/$1.compile.log)"; }
}
compile fabric "$NETLIST"
compile cut "$RUN/cut.v"

run() {  # run <name> <image> <cfg> <expected verdict line> <expected unknowns>
    timeout --kill-after=10 "$SIM_TIMEOUT_SECONDS" vvp "$RUN/$2.vvp" "+cfg=$FIXDIR/$3.cfg" \
        > "$RUN/$1.sim.log" 2>&1 || { cat "$RUN/$1.sim.log" >&2; die "$1: vvp exited nonzero"; }
    grep -Fxq "$4" "$RUN/$1.sim.log" && grep -Fxq "unknown values: $5" "$RUN/$1.sim.log" \
        || { cat "$RUN/$1.sim.log" >&2; die "$1: expected '$4' with $5 unknown values"; }
    echo "   $1: $4 (unknown values: $5)"
}
run cross_tile fabric cross_tile 'PASS: tb_fabric_gatelevel (96 checks, 0 failures)' 0
run perturbed  fabric perturbed  'FAIL: tb_fabric_gatelevel (96 checks, 32 failures)' 0
run cut        cut    cross_tile 'FAIL: tb_fabric_gatelevel (96 checks, 48 failures)' 48

if [[ -n "$OUT" ]]; then
    STAGE="$(record_stage "$OUT")"
    trap 'rm -rf "$STAGE"' EXIT
    cp "$RUN/"{cross_tile,perturbed,cut}.sim.log "$STAGE/"
    {
        echo "run: $(date -u +%Y-%m-%dT%H:%M:%SZ) at $(git rev-parse HEAD)"
        echo "iverilog: $ICARUS_BANNER"
        echo "pdk: $(jq -r '"\(.variant) \(.version)"' <<<"$PDK_JSON")"
    } > "$STAGE/env.txt"
    {
        sha256sum "$NETLIST" "$TB" "$(dirname "$TB")/fabric_2x2_harness.vh" \
            verification/fabric-2x2-gatelevel.sh verification/record-guard.sh "$FIXDIR/"{cross_tile,perturbed}.cfg
        sha256sum "${MODELS[@]}" | sed "s#$LIB/#sg13g2_stdcell/verilog/#"
        sha256sum "$RUN/cut.v" | sed "s#$RUN/#scratch/#"
    } > "$STAGE/inputs.sha256"
    record_publish "$STAGE" "$OUT"
    echo "== logs written to $OUT"
fi
echo "== PASS: cross_tile passes on the fabric netlist; both negative controls fail as expected"
