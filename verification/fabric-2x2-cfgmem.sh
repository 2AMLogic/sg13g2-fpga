#!/usr/bin/env bash
# Frame streams into the assembled 2x2 fabric of latch-configured tiles
# (issue #248), zero-delay, on the fabric_2x2.lvs.v of a
# layout/fabric-2x2-cfgmem record checked from GDS through extraction and LVS. Three runs:
#   * cross_tile.bin, unmodified: 632 held bits equal cross_tile.cfg, no
#     unknown, and the cross-tile parity test passes 96 checks;
#   * perturbed.bin: loads; 1 bit differs, 32 checks fail;
#   * cross_tile.bin on a scratch netlist whose FrameData lane 3 is cut inside
#     tile X1Y1: column X2 of that row is left unknown, so the stream reaches
#     it through the assembled net and not by another path.
# Functional only: no timing. Needs iverilog at the pin and the SG13G2 cell
# models (located through `klt pdk find`).
#
# Usage: verification/fabric-2x2-cfgmem.sh --record DIR [--out DIR]
# Env: KLT=<klt command> (default klt; used for `pdk find` only).
set -euo pipefail
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"
KLT=${KLT:-klt}
die() { echo "error: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"

REC=""; OUT=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --record) REC=${2:?--record needs a directory}; shift 2 ;;
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
[[ -n "$REC" ]] || die "--record DIR is required"
if [[ -n "$OUT" && -e "$OUT" && -n "$(ls -A "$OUT")" ]]; then die "$OUT is not empty; records are append-only"; fi

NETLIST="$REC/fabric_2x2.lvs.v"
FIXDIR=verification/bitstream-2x2
TB=verification/fabric-2x2-cfgmem/tb_fabric_cfgmem.v
HARNESS=verification/gatelevel/fabric_2x2_harness.vh
EXTRACT="$REC/extract.json"
LVS="$REC/lvs.json"
SPICE="$REC/fabric_2x2.gate.spice"
LATCH_CHECK=layout/fabric-2x2-cfgmem/check-latches.py
[[ "$(jq -er .status "$EXTRACT")" == extracted ]] || die "$EXTRACT is not a successful extraction"
[[ "$(jq -er .status "$LVS")" == match ]] || die "$LVS is not a match"

# Return the manifest line only after every producer/consumer digest agrees.
checked_input() {
    local file=$1 actual expected
    shift
    actual="$(sha256sum -- "$file")" || die "cannot hash $file"
    while (( $# )); do
        expected="$(jq -er "$2" "$1")" || die "missing $2 in $1"
        [[ "${actual%% *}" == "${expected#sha256:}" ]] || die "$file differs from $2 in $1"
        shift 2
    done
    printf '%s\n' "$actual"
}
GDS_HASH="$(checked_input "$REC/fabric_2x2.gds" "$EXTRACT" .provenance.input.content_hash)"
SPICE_HASH="$(checked_input "$SPICE" "$EXTRACT" .netlist_sha256 "$LVS" .environment.layout_sha256)"
REFERENCE_HASH="$(checked_input "$NETLIST" "$LVS" .environment.reference_sha256)"
python3 "$LATCH_CHECK" "$SPICE" "$NETLIST"
for f in cross_tile.{bin,cfg} perturbed.{bin,cfg}; do
    want="$(awk -v n="$f" '$2 == n { print $1 }' "$FIXDIR/PROVENANCE.txt")"
    [[ -n "$want" && "$(sha256sum "$FIXDIR/$f" | cut -d' ' -f1)" == "$want" ]] \
        || die "$FIXDIR/$f differs from its PROVENANCE.txt sha256"
done
# shellcheck source=verification/common/flow/toolchain-pins.sh
source "$REPO/verification/common/flow/toolchain-pins.sh"
ICARUS_BANNER="$(iverilog -V 2>&1 | sed -n 1p)"
icarus_banner_is_pinned "$ICARUS_BANNER" || die "iverilog $ICARUS_BANNER is not the pinned one"
PDK_JSON="$($KLT pdk find --pdk ihp-sg13g2 --format json)" || die "ihp-sg13g2 PDK not found"
LIB="$(jq -r .root <<<"$PDK_JSON")/ihp-sg13g2/libs.ref/sg13g2_stdcell/verilog"
MODELS=("$LIB/sg13g2_stdcell.v" "$LIB/sg13g2_udp.v")
for f in "${MODELS[@]}"; do [[ -s "$f" ]] || die "missing cell model $f"; done

# Scratch is new for each run and only it (and an unpublished stage) is
# removed: no input, earlier output or concurrent run can be in it.
mkdir -p flow/build
RUN="$(mktemp -d flow/build/fabric-2x2-cfgmem-sim.XXXXXX)"
STAGE=""
trap 'rm -rf "$RUN" "$STAGE"' EXIT
mkdir "$RUN/logs"
CUT='    assign x1y1_FrameData_O[3] = x1y1_FrameData[3];'
[[ "$(grep -cFx "$CUT" "$NETLIST")" == 1 ]] || die "the lane to cut is not in $NETLIST"
grep -vFx "$CUT" "$NETLIST" > "$RUN/cut.v"

compile() {
    iverilog -g2012 -s tb_fabric_cfgmem -I "$(dirname "$HARNESS")" -o "$RUN/$1.vvp" "$2" "${MODELS[@]}" "$TB" \
        > "$RUN/logs/$1.compile.log" 2>&1 \
        || { grep -v 'sorry: ifnone' "$RUN/logs/$1.compile.log" | tail -20 >&2; die "iverilog compile failed"; }
}
compile bench "$NETLIST"
compile bench_cut "$RUN/cut.v"

# run <name> <bench> <stream> <config line> <unknown values> <verdict> [plusarg]
run() {
    local log="$RUN/logs/$1.sim.log"
    timeout --kill-after=10 600 vvp "$RUN/$2.vvp" "+bin=$3" "+cfg=$FIXDIR/cross_tile.cfg" ${7:-} > "$log" 2>&1 \
        || { cat "$log" >&2; die "$1: vvp exited nonzero"; }
    for line in 'stream: 80 frame records, 40 written to columns X1 and X2' "$4" "unknown values: $5" "$6"; do
        grep -Exq "$line" <(sed 's/[()]/_/g' "$log") || { cat "$log" >&2; die "$1: expected '$line'"; }
    done
    echo "   $1: $(grep '^config:' "$log"); $(tail -n 2 "$log" | grep -E '^(PASS|FAIL)')"
}
run cross_tile bench "$FIXDIR/cross_tile.bin" 'config: 632 bits compared, 0 mismatches, 0 unknowns' \
    0 'PASS: tb_fabric_cfgmem _96 checks, 0 failures_'
run perturbed bench "$FIXDIR/perturbed.bin" 'config: 632 bits compared, 1 mismatches, 0 unknowns' \
    0 'FAIL: tb_fabric_cfgmem _96 checks, 32 failures_'
run cut bench_cut "$FIXDIR/cross_tile.bin" 'config: 632 bits compared, [0-9]+ mismatches, [1-9][0-9]* unknowns' \
    '[0-9]+' 'FAIL: tb_fabric_cfgmem _96 checks, [1-9][0-9]* failures_' +cut

if [[ -n "$OUT" ]]; then
    STAGE="$(record_stage "$OUT")"
    mkdir "$STAGE/logs"
    cp "$RUN/logs/"*.sim.log "$STAGE/logs/"
    {
        echo "run: $(date -u +%Y-%m-%dT%H:%M:%SZ) at $(git rev-parse HEAD)"
        echo "command: verification/fabric-2x2-cfgmem.sh --record $REC --out $OUT"
        echo "iverilog: $ICARUS_BANNER"
        echo "pdk: $(jq -r '"\(.variant) \(.version)"' <<<"$PDK_JSON")"
    } > "$STAGE/env.txt"
    {
        printf '%s\n' "$REFERENCE_HASH" "$GDS_HASH" "$SPICE_HASH"
        sha256sum "$EXTRACT" "$LVS" "$LATCH_CHECK" "$TB" "$HARNESS" verification/fabric-2x2-cfgmem.sh
        sha256sum "$FIXDIR/"{cross_tile,perturbed}.{bin,cfg}
        sha256sum "${MODELS[@]}" | sed "s#$LIB/#sg13g2_stdcell/verilog/#"
        sha256sum "$RUN/cut.v" | sed "s#$RUN/#scratch/#"
    } > "$STAGE/inputs.sha256"
    record_publish "$STAGE" "$OUT"
    echo "== logs and hashes written to $OUT"
fi
echo "== PASS: cross_tile.bin configures the assembled latch fabric (632 bits, 96 checks); perturbed.bin and a cut lane fail"
