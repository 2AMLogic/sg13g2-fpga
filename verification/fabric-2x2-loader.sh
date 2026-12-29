#!/usr/bin/env bash
# verification/fabric-2x2-loader.sh -- load FABulous frame streams into the
# assembled 2x2 fabric through cfg_loader (issue #229).
#
# Two stages, on the pinned tools:
#
# 1. Synthesis. rtl/fabric-2x2/{cfg_loader,logic4_cfg_regs}.v are mapped onto
#    sg13g2_stdcell by `klt synthesize` at the typical 1.20 V, 25 C corner --
#    the corner of the four tile records under layout/records/20261224-83b43eb
#    -- with the tile request's 20 ns clock constraint. The envelope, the mapped
#    netlist and the area are kept, and the area is put beside the four-tile
#    mapped-cell baseline (the four records' synthesize.json area_um2).
#
# 2. Replay. That netlist, wired to the committed LVS-matched fabric_2x2.lvs.v
#    of #219 and the PDK's cell models, runs verification/gatelevel/
#    tb_fabric_loader.v: the bench supplies each stream's words and transfer
#    strobes, the loader interprets frames and holds the 632 bits, and the
#    decoded fixture is only an oracle. Five runs:
#      * cross_tile.bin, unmodified: all 632 held bits equal cross_tile.cfg
#        and the cross-tile parity test (fabric_2x2_harness.vh) passes 96
#        checks with 0 unknowns;
#      * perturbed.bin: 1 bit differs from cross_tile.cfg, 32 checks fail;
#      * swapped.bin, built here by exchanging the two 8-byte frame payloads at
#        zero-based offsets 264 and 276 (column X1, frames 0 and 1; each select
#        word stays in place): 10 bits differ, 48 checks fail, all unknown;
#      * each mutant again against the assembler's own decode of its stream:
#        the loader reads the mutant exactly as the vendored decoder does
#        (0 mismatches), and the parity failures are the same;
#      * four malformed streams built here (a select word that is not one-hot,
#        a frame selected twice, one frame short of all 80, a word after
#        desync): each must be refused, loaded low and error naming the fault.
#
# Functional only: no timing.
#
# --netlist FILE (issue #234) replays the nine runs on a given gate-level
# loader netlist instead of one synthesized here -- the as-built routed
# netlist of a layout/loader record -- and skips stage 1 and the area
# accounting: synthesis and area are that record's (the #229 envelope for
# the mapped cells). The given netlist is identified by sha256 in the record.
#
# Not part of verification/run.sh or cold-start.sh: it needs the SG13G2 cell
# models from the PDK, klt at the klayout-tools pin, and yosys (for synthesis).
#
# --joined FILE (issue #250) replays the nine runs on the joined top netlist of
# a layout/top record (demo_2x2.lvs.v, the reference its LVS matched): one
# netlist holding loader and fabric, in place of the two side by side.
#
# Usage: verification/fabric-2x2-loader.sh [--out DIR] [--netlist FILE | --joined FILE]
#   --out DIR       also keep the logs, the netlist, the envelope and the
#                   hashes in DIR (must be empty or absent; results are
#                   append-only evidence)
#   --netlist FILE  a gate-level cfg_loader netlist to replay instead of
#                   synthesizing one (with it, --out keeps no envelope)
# Env: KLT=<klt command> (default klt). It must report the klayout-tools pin of
#   flow/toolchain.json; to run the pinned release without touching the host
#   install: KLT="uvx --from klayout-tools==<pin> klt" verification/fabric-2x2-loader.sh
# Host prerequisites: iverilog/vvp at the pin, yosys on PATH (klt synthesize
#   runs it), jq, python3, the ihp-sg13g2 PDK.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"
KLT=${KLT:-klt}
BUILD="flow/build/loader"
RUN="flow/build/fabric-2x2-loader"
NETLIST="layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v"
NETLIST_SHA256="c7f6521ea9d3a66ebabe69c83e76038953146a421f13e63c3ebb7a1558ba4c66"
TILEREC="layout/records/20261224-83b43eb"
FIXDIR="verification/bitstream-2x2"
LOADER_RTL="rtl/fabric-2x2/cfg_loader.v rtl/fabric-2x2/logic4_cfg_regs.v"
TB="verification/gatelevel/tb_fabric_loader.v"
HARNESS="verification/gatelevel/fabric_2x2_harness.vh"
ASSEMBLER="verification/common/flow/fasm_to_bitstream.py"
SIM_TIMEOUT_SECONDS="${SIM_TIMEOUT_SECONDS:-600}"
die() { echo "error: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"

OUT=""
GIVEN_NETLIST=""
JOINED=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        --netlist) GIVEN_NETLIST=${2:?--netlist needs a file}; shift 2 ;;
        --joined) GIVEN_NETLIST=${2:?--joined needs a file}; JOINED=1; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
if [[ -n "$GIVEN_NETLIST" ]]; then
    [[ -s "$GIVEN_NETLIST" ]] || die "$GIVEN_NETLIST is empty or missing"
    # Cleanup must preserve the caller's file, including a symlink in RUN
    # or an external symlink to a file there.
    target="$(realpath -e -- "$GIVEN_NETLIST")"
    GIVEN_NETLIST="$(realpath -e -- "$(dirname -- "$GIVEN_NETLIST")")/$(basename -- "$GIVEN_NETLIST")"
    if [[ "$GIVEN_NETLIST" == "$REPO/$RUN/"* || "$target" == "$REPO/$RUN/"* ]]; then
        die "--netlist must be outside $RUN, which is cleared before each run"
    fi
fi
# One run per worktree: the scratch paths below are fixed (the records name them).
scratch_lock flow/build/fabric-2x2-loader.lock || exit 1
# A synthesizing run also writes flow/build/loader/, which
# layout/loader/run.sh owns under loader.lock: hold that lock too (on its own
# descriptor). A --netlist replay neither writes nor removes that directory.
if [[ -z "$GIVEN_NETLIST" ]]; then
    exec 8>>flow/build/loader.lock
    flock -n 8 || die "another run in this worktree holds flow/build/loader.lock; not touching its scratch files"
fi
if [[ -n "$OUT" && -e "$OUT" && -n "$(ls -A "$OUT")" ]]; then
    die "$OUT is not empty; records are append-only"
fi

got="$(sha256sum "$NETLIST" | cut -d' ' -f1)"
[[ "$got" == "$NETLIST_SHA256" ]] \
    || die "$NETLIST sha256 $got, expected $NETLIST_SHA256; not running"
for f in cross_tile.{bin,cfg} perturbed.{bin,cfg} fabric_spec.json; do
    want="$(awk -v n="$f" '$2 == n { print $1 }' "$FIXDIR/PROVENANCE.txt")"
    [[ -n "$want" && "$(sha256sum "$FIXDIR/$f" | cut -d' ' -f1)" == "$want" ]] \
        || die "$FIXDIR/$f differs from its PROVENANCE.txt sha256"
done

# shellcheck source=verification/common/flow/toolchain-pins.sh
source "$REPO/verification/common/flow/toolchain-pins.sh"
ICARUS_PIN="$(pin icarus-verilog version)"
ICARUS_BANNER="$(iverilog -V 2>&1 | sed -n 1p)"
icarus_banner_is_pinned "$ICARUS_BANNER" || die "iverilog $ICARUS_BANNER is not the pinned $ICARUS_PIN"
# klt synthesize writes the Yosys script, so the klt release is pinned like
# iverilog. The KLayout engine gate (flow/klt-engine-gate.sh) is not applied:
# synthesize runs Yosys only and touches no KLayout engine.
KLT_PIN="$(pin klayout-tools reported_version)"
KLT_VERSION_JSON="$($KLT version --format json)" || die "'$KLT version' failed"
KLT_VERSION="$(jq -er '.version' <<<"$KLT_VERSION_JSON")"
[[ "$KLT_VERSION" == "$KLT_PIN" ]] \
    || die "$KLT reports $KLT_VERSION, not the pinned $KLT_PIN (set KLT=\"uvx --from klayout-tools==$KLT_PIN klt\")"
KLT_COMMIT="$(jq -er '.git_commit' <<<"$KLT_VERSION_JSON")"
YOSYS_BANNER=""
if [[ -z "$GIVEN_NETLIST" ]]; then
    command -v yosys > /dev/null 2>&1 || die "yosys is not on PATH (klt synthesize runs it)"
    YOSYS_BANNER="$(yosys -V)"
fi

PDK_JSON="$($KLT pdk find --pdk ihp-sg13g2 --format json)" || die "ihp-sg13g2 PDK not found"
PDK_ROOT="$(jq -r .root <<<"$PDK_JSON")"
export PDK_ROOT
LIB="$PDK_ROOT/ihp-sg13g2/libs.ref/sg13g2_stdcell/verilog"
MODELS=("$LIB/sg13g2_stdcell.v" "$LIB/sg13g2_udp.v")
for f in "${MODELS[@]}"; do [[ -s "$f" ]] || die "missing cell model $f"; done

if [[ -z "$GIVEN_NETLIST" ]]; then
    rm -rf "$BUILD"
    mkdir -p "$BUILD"
fi
rm -rf "$RUN"
mkdir -p "$RUN/logs"
LIBERTY="$PDK_ROOT/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
[[ -s "$LIBERTY" ]] || die "missing $LIBERTY"

LOADER_NET="$RUN/cfg_loader_synth.v"
if [[ -n "$GIVEN_NETLIST" ]]; then
    LOADER_NET="$RUN/cfg_loader_given.v"
    cp -- "$GIVEN_NETLIST" "$LOADER_NET"
    LOADER_SHA256="$(sha256sum < "$LOADER_NET" | cut -d' ' -f1)"
    echo "== replaying on the given netlist $GIVEN_NETLIST (sha256 $LOADER_SHA256)"
else
echo "== synthesizing cfg_loader onto sg13g2_stdcell (typ 1.20 V, 25 C)"
# The request and its sources live under flow/build/loader/, the one place klt
# names output paths for (flow/README.md); the record keeps copies.
cp $LOADER_RTL "$BUILD/"
cat > "$BUILD/synthesize.json" <<'EOF'
{
  "engine": "yosys",
  "sources": ["logic4_cfg_regs.v", "cfg_loader.v"],
  "hdl_toplevel": "cfg_loader",
  "pdk": {"cell_library": "sg13g2_stdcell", "corner": "typ_1p20V_25C"},
  "constraints": {"clock_port": "clk", "clock_period_ns": 20.0}
}
EOF
$KLT synthesize "$BUILD/synthesize.json" --pdk ihp-sg13g2 --format json \
    > "$RUN/synthesize.json" 2> "$RUN/logs/synthesize.stderr" \
    || { cat "$RUN/logs/synthesize.stderr" >&2; die "klt synthesize failed"; }
[[ "$(jq -r .status "$RUN/synthesize.json")" == ok ]] || die "klt synthesize did not report ok"
jq -e '.structural.latches == 0 and .structural.comb_loops == 0 and .structural.multi_driven == 0' \
    "$RUN/synthesize.json" > /dev/null || die "the mapped loader has latches, combinational loops or a multi-driven net"
NET="$(jq -r '.netlist_path | if type == "object" then .path else . end' "$RUN/synthesize.json")"
[[ -s "$NET" ]] || die "klt synthesize named no netlist"
cp "$NET" "$RUN/cfg_loader_synth.v"
STATS="$(dirname "$NET")/$(jq -r .hdl_toplevel "$RUN/synthesize.json")_stats.json"
[[ -s "$STATS" ]] || die "no Yosys stat beside the netlist"

# Area: the loader, split by module, beside the four tile records' mapped cells.
python3 - "$RUN" "$STATS" "$TILEREC" x1y1 x1y2 x2y1 x2y2 > "$RUN/area.txt" <<'PY' || die "area accounting failed"
import json, sys
from pathlib import Path
run, stats, tilerec, *positions = sys.argv[1:]
env = json.load(open(f"{run}/synthesize.json"))
st = {k.lstrip("\\"): v for k, v in json.load(open(stats))["modules"].items()}
tiles = [json.load(open(Path(tilerec) / p / "synthesize.json")) for p in positions]
tile_area = [t["area_um2"] for t in tiles]
assert all(t["provenance"]["deck"] == env["provenance"]["deck"] for t in tiles), "another Liberty deck"
assert all(t["engine"] == env["engine"] and t["engine_version"] == env["engine_version"] for t in tiles), "another Yosys"
storage = st["logic4_cfg_regs"]
handling = st["cfg_loader"]
print(f"loader: {env['hdl_toplevel']}, {env['instance_count']} cells, {env['area_um2']:.4f} um^2, "
      f"{env['instance_counts_by_type'].get('sg13g2_dfrbpq_1', 0)} sg13g2_dfrbpq_1")
print(f"  configuration storage, 4 x logic4_cfg_regs: 4 x {storage['area']:.4f} = {4 * storage['area']:.4f} um^2, "
      f"{4 * storage['num_cells_by_type']['sg13g2_dfrbpq_1']} flip-flops")
print(f"  frame handling, cfg_loader: {handling['area'] - 4 * storage['area']:.4f} um^2, "
      f"{handling['num_cells_by_type']['sg13g2_dfrbpq_1']} flip-flops")
print("four-tile baseline, " + " + ".join(f"{p} {a:.4f}" for p, a in zip(positions, tile_area))
      + f" = {sum(tile_area):.4f} um^2 ({env['provenance']['deck']['name']}, yosys {env['engine_version']})")
print(f"ratio loader / four tiles: {env['area_um2'] / sum(tile_area):.3f}; "
      f"storage alone: {4 * storage['area'] / sum(tile_area):.3f}; "
      f"frame handling alone: {(handling['area'] - 4 * storage['area']) / sum(tile_area):.3f}")
PY
sed 's/^/   /' "$RUN/area.txt"
fi

echo "== building the swapped stream (payloads at 264 and 276 exchanged, select words in place) and four malformed streams"
python3 - "$FIXDIR" "$RUN" <<'PY' || die "the mutant streams could not be built"
import hashlib, sys
from pathlib import Path
fix, run = Path(sys.argv[1]), Path(sys.argv[2])
clean = (fix / "cross_tile.bin").read_bytes()
data = bytearray(clean)
a, b = bytes(data[264:272]), bytes(data[276:284])
data[264:272], data[276:284] = b, a     # each select word, at 260 and 272, stays
assert len(data) == 984 and a != b
assert data[:264] == clean[:264] and data[272:276] == clean[272:276] and data[284:] == clean[284:]
assert data != clean and data != (fix / "perturbed.bin").read_bytes()
(run / "swapped.bin").write_bytes(data)
print(f"   frame payloads {a.hex()} and {b.hex()} exchanged; sha256 {hashlib.sha256(data).hexdigest()}")

# Malformed streams for the +expect_reject runs, each one fault in an
# otherwise clean cross_tile.bin. A frame is a select word at 5 + 3k in the
# 4-byte word sequence after the 5-word header, then its two data words.
words = [int.from_bytes(clean[i:i + 4], "big") for i in range(0, len(clean), 4)]
assert len(words) == 246 and words[-1] == 1 << 20
pack = lambda ws: b"".join(w.to_bytes(4, "big") for w in ws)
last = 5 + 3 * 79                          # the select word of the last frame (X3, frame 19)
assert words[last] >> 27 == 3
rejects = {
    "bad_select": pack(words[:5] + [words[5] | 3] + words[6:]),   # two frame bits set: not one-hot
    "dup_frame":  pack(words[:last] + [words[5]] + words[last + 1:]),  # (X0, frame 0) selected twice
    "incomplete": pack(words[:last] + [words[-1]]),               # one frame short of all 80
    "trailing":   pack(words + [0xDEADBEEF]),                      # a word after the desync
}
for name, blob in rejects.items():
    (run / f"{name}.bin").write_bytes(blob)
print("   malformed streams built: " + ", ".join(rejects))
PY
python3 -I "$ASSEMBLER" decode "$RUN/swapped.bin" --snapshot "$FIXDIR/fabric_spec.json" > "$RUN/swapped.cfg" \
    || die "the assembler cannot decode the swapped stream"
python3 -I "$ASSEMBLER" decode "$FIXDIR/perturbed.bin" --snapshot "$FIXDIR/fabric_spec.json" > "$RUN/perturbed.cfg" \
    || die "the assembler cannot decode perturbed.bin"
cmp -s "$RUN/perturbed.cfg" "$FIXDIR/perturbed.cfg" || die "the assembler's decode of perturbed.bin is not the committed perturbed.cfg"
for c in swapped perturbed; do
    n="$(python3 - "$RUN/$c.cfg" "$FIXDIR/cross_tile.cfg" <<'PY'
import sys
a, b = (int(open(p).read(), 16) for p in sys.argv[1:3])
print(f"{a ^ b:0632b}".count("1"))
PY
)"
    echo "$n" > "$RUN/$c.mismatches"
    echo "   $c: the assembler's decode differs from cross_tile.cfg in $n bits"
done

BENCH_ARGS=(-I "$(dirname "$TB")")
SOURCES=("$LOADER_NET" "$NETLIST")
if [[ -n "$JOINED" ]]; then
    # The flat LVS reference prefixes fabric internals with fab_. The harness
    # uses six BEL outputs, 19 mux instances and six LUT input references.
    python3 - "$HARNESS" "$RUN/fabric_2x2_harness.vh" <<'PYTHON' || die "cannot prepare the joined fabric harness"
import re
import sys
from pathlib import Path

source, target = map(Path, sys.argv[1:])
rewritten, count = re.subn(r"\bdut\.(x[0-9]y[0-9]_(?:bel_o|u_sm|lut_in))", r"dut.fab_\1", source.read_text())
if count != 31:
    sys.exit(f"{source}: expected 31 fabric references for --joined, found {count}")
target.write_text(rewritten)
PYTHON
    BENCH_ARGS=(-DJOINED -I "$RUN")
    SOURCES=("$LOADER_NET")
fi
echo "== compiling the bench (${JOINED:+joined top netlist, }SG13G2 cell models)"
iverilog -g2012 -s tb_fabric_loader "${BENCH_ARGS[@]}" -o "$RUN/bench.vvp" \
    "${SOURCES[@]}" "${MODELS[@]}" "$TB" \
    > "$RUN/logs/bench.compile.log" 2>&1 \
    || { grep -v 'sorry: ifnone' "$RUN/logs/bench.compile.log" | tail -20 >&2; die "iverilog compile failed"; }

# run <name> <stream> <oracle> <mismatches> <unknown values> <verdict>
run() {
    timeout --kill-after=10 "$SIM_TIMEOUT_SECONDS" vvp "$RUN/bench.vvp" "+bin=$2" "+cfg=$3" \
        > "$RUN/logs/$1.sim.log" 2>&1 || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: vvp exited nonzero"; }
    grep -Fxq 'loader: loaded=1 error=0000' "$RUN/logs/$1.sim.log" \
        || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: the loader did not accept the stream"; }
    grep -Fxq "config: 632 bits compared, $4 mismatches, 0 unknowns" "$RUN/logs/$1.sim.log" \
        || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: expected $4 configuration mismatches and 0 unknowns"; }
    grep -Fxq "unknown values: $5" "$RUN/logs/$1.sim.log" && grep -Fxq "$6" "$RUN/logs/$1.sim.log" \
        || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: expected '$6' with $5 unknown values"; }
    echo "   $1: config $4 mismatches; $6 (unknown values: $5)"
}
PASS='PASS: tb_fabric_loader (96 checks, 0 failures)'
FAIL32='FAIL: tb_fabric_loader (96 checks, 32 failures)'
FAIL48='FAIL: tb_fabric_loader (96 checks, 48 failures)'
echo "== replaying the streams through the loader"
run cross_tile  "$FIXDIR/cross_tile.bin"  "$FIXDIR/cross_tile.cfg" 0 0 "$PASS"
run perturbed  "$FIXDIR/perturbed.bin"   "$FIXDIR/cross_tile.cfg" "$(cat "$RUN/perturbed.mismatches")" 0 "$FAIL32"
run swapped    "$RUN/swapped.bin"        "$FIXDIR/cross_tile.cfg" "$(cat "$RUN/swapped.mismatches")" 48 "$FAIL48"
run perturbed_decode "$FIXDIR/perturbed.bin" "$RUN/perturbed.cfg" 0 0 "$FAIL32"
run swapped_decode   "$RUN/swapped.bin"    "$RUN/swapped.cfg"    0 48 "$FAIL48"
[[ "$(cat "$RUN/perturbed.mismatches")" == 1 && "$(cat "$RUN/swapped.mismatches")" == 10 ]] \
    || die "the mutants differ in $(cat "$RUN/perturbed.mismatches") and $(cat "$RUN/swapped.mismatches") bits, not 1 and 10"

# reject <name> <error bits>: the loader must refuse the malformed stream
# with exactly that protocol fault.
reject() {
    timeout --kill-after=10 "$SIM_TIMEOUT_SECONDS" vvp "$RUN/bench.vvp" "+bin=$RUN/$1.bin" \
        "+cfg=$FIXDIR/cross_tile.cfg" +expect_reject > "$RUN/logs/$1.sim.log" 2>&1 \
        || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: vvp exited nonzero"; }
    grep -Fxq 'loader: loaded=0 error='"$2" "$RUN/logs/$1.sim.log" \
        && grep -Fxq "REJECT: tb_fabric_loader (error=$2)" "$RUN/logs/$1.sim.log" \
        || { cat "$RUN/logs/$1.sim.log" >&2; die "$1: expected a refusal with error=$2"; }
    echo "   $1: refused, error=$2"
}
echo "== checking that the loader refuses malformed streams"
reject bad_select 0001   # a select word that is not one-hot
reject dup_frame  0010   # a frame selected twice
reject incomplete 0100   # desync before all 80 frames
reject trailing   1000   # a word after desync

if [[ -n "$OUT" ]]; then
    STAGE="$(record_stage "$OUT")"
    trap 'rm -rf "$STAGE"' EXIT
    mkdir "$STAGE/logs"
    cp "$RUN/"{swapped.bin,swapped.cfg} "$STAGE/"
    if [[ -n "$GIVEN_NETLIST" ]]; then
        cp "$LOADER_NET" "$STAGE/cfg_loader_routed.v"
    else
        cp "$RUN/"{cfg_loader_synth.v,synthesize.json,area.txt} "$STAGE/"
    fi
    cp "$RUN/"{bad_select,dup_frame,incomplete,trailing}.bin "$STAGE/"
    cp "$RUN/logs/"*.log "$STAGE/logs/"
    [[ -s "$RUN/logs/synthesize.stderr" ]] || rm -f "$STAGE/logs/synthesize.stderr"
    {
        echo "run: $(date -u +%Y-%m-%dT%H:%M:%SZ) at $(git rev-parse HEAD)"
        echo "klt: $KLT_VERSION ($KLT_COMMIT)"
        [[ -n "$GIVEN_NETLIST" ]] || echo "yosys: $YOSYS_BANNER"
        echo "iverilog: $ICARUS_BANNER"
        if [[ -n "$GIVEN_NETLIST" ]]; then
            echo "${JOINED:+joined top, }loader netlist: $GIVEN_NETLIST ($LOADER_SHA256), replayed as is; not synthesized here"
        fi
        echo "pdk: $(jq -r '"\(.variant) \(.version)"' <<<"$PDK_JSON")"
        echo "liberty: sg13g2_stdcell_typ_1p20V_25C ($(sha256sum "$LIBERTY" | cut -d' ' -f1))"
    } > "$STAGE/env.txt"
    {
        sha256sum $LOADER_RTL "$TB" "$HARNESS" verification/fabric-2x2-loader.sh verification/record-guard.sh
        [[ -n "$JOINED" ]] || sha256sum "$NETLIST"
        sha256sum "$FIXDIR/"{cross_tile,perturbed}.{bin,cfg} "$FIXDIR/fabric_spec.json" "$ASSEMBLER"
        sha256sum "${MODELS[@]}" | sed "s#$LIB/#sg13g2_stdcell/verilog/#"
        sha256sum "$LOADER_NET" "$RUN/"{swapped,bad_select,dup_frame,incomplete,trailing}.bin "$RUN/swapped.cfg" \
            | sed "s#$RUN/#scratch/#"
    } > "$STAGE/inputs.sha256"
    record_publish "$STAGE" "$OUT"
    echo "== logs, netlist, envelope and hashes written to $OUT"
fi
echo "== PASS: cross_tile.bin loads through cfg_loader into the assembled fabric (632 bits, 96 checks); both mutants load and fail functionally; four malformed streams are refused"
