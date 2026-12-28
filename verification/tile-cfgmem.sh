#!/usr/bin/env bash
# verification/tile-cfgmem.sh -- the in-tile configuration storage study of
# issue #239: frame transactions into the two experimental LOGIC4 tiles of
# rtl/experimental/, and their mapped area beside the base tile and the
# external loader.
#
# Stages, on the pinned tools:
#
# 1. Inputs. The committed 2x2 map is read: four tiles of 158 rows, the same
#    rows for every tile once its first bit index is taken out, 32 rows for
#    each of frames 0..3 and 30 for frame 4, and the frame and FrameData bit
#    the experimental RTL names for each held bit equal to the map's. The
#    committed single-tile streams (verification/bitstream) are unpacked into
#    frame writes by the vendored configmem_frames.py, as tb_configmem_equiv
#    takes them.
#
# 2. Simulation (Icarus). verification/tile-cfgmem/tb_logic_tile_cfgmem.v
#    drives frame transactions into the tile and compares all 158 held bits
#    with a model read from the map, the frame pass-throughs with their
#    inputs, and the tile logic under the held bits with the stamped
#    logic_tile_routed under the model: ones, walking one and zero on every
#    frame; FrameData changed and frames 5..19 strobed; a write to a used
#    frame leaving the other four alone; the storage rule of the variant (the
#    latch data-valid rule through the strobe window, the flip-flop capture
#    rule); 2000 random writes; the committed top_io and top_reg streams
#    frame by frame, held against their recorded .cfg, then the tile logic
#    under them. Four runs at the RTL: logic_tile_cfg_latch and
#    logic_tile_cfg_ff must PASS, and the two broken stores of
#    tile_cfgmem_mutants.v (every latch on frame 0's strobe; every register
#    ungated) must FAIL.
#
# 3. Synthesis (klt synthesize, the tile's library, corner and clock: the
#    request of layout/tile-cfgmem/requests/synthesize.json for the latch
#    tile, the same without latch_map for the others). Four mappings: the
#    latch tile, the flip-flop tile, the base tile as a control (it must
#    reproduce the committed record's area and cells), and
#    logic_tile_cfg_latch_qn, the latch tile with its storage as FABulous's
#    generated ConfigMem writes it (config_latch instances, QN open), kept
#    for the figure it gives. The area accounting splits each tile into the
#    stamped tile logic and the storage from Yosys's own stat, and puts them
#    beside the external loader (#229) per tile and its storage alone.
#    The two mapped tiles then run the same bench at gate level with the
#    PDK's cell models.
#
# Functional only: no timing.
#
# --out DIR keeps the logs, the mapped netlists, the envelopes and the hashes
# in DIR (must be empty or absent; results are append-only evidence).
# --netlist FILE replays the bench on a given gate-level latch-tile netlist
# instead of synthesizing one (the as-built routed netlist of a
# layout/tile-cfgmem record), skips the RTL runs and stage 3, and records the
# netlist by sha256; the reference tile is then the stamped RTL.
#
# Not part of verification/run.sh or cold-start.sh: it needs the SG13G2 cell
# models from the PDK, klt at the klayout-tools pin and yosys.
#
# Usage: verification/tile-cfgmem.sh [--out DIR] [--netlist FILE]
# Env: KLT=<klt command> (default klt), at the klayout-tools pin of
#   flow/toolchain.json: KLT="uvx --from klayout-tools==<pin> klt"
# Host prerequisites: iverilog/vvp at the pin, yosys on PATH, jq, python3,
#   the ihp-sg13g2 PDK.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO"
KLT=${KLT:-klt}
BUILD="flow/build/tile-cfgmem-syn"
RUN="flow/build/tile-cfgmem-run"
TILEREC="layout/records/20261224-83b43eb/x1y1"
LOADERREC="measurements/20261228-fabric-2x2-loader"
FIX2="verification/bitstream-2x2"
FIX="verification/bitstream"
EXP="rtl/experimental"
STAMPED="rtl/common/rtl/lut4_slice.v rtl/common/rtl/logic_tile_switch_matrix.v rtl/common/rtl/logic_tile_routed.v"
MODELS_PACK="rtl/common/fabulous/Fabric/models_pack.v"
LATCH_REQ="layout/tile-cfgmem/requests/synthesize.json"
TB="verification/tile-cfgmem/tb_logic_tile_cfgmem.v"
MUT="verification/tile-cfgmem/tile_cfgmem_mutants.v"
ADAPTER="verification/common/flow/configmem_frames.py"
SIM_TIMEOUT_SECONDS="${SIM_TIMEOUT_SECONDS:-600}"
die() { echo "error: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"

OUT=""
GIVEN_NETLIST=""
while [[ $# -gt 0 ]]; do
    case "$1" in
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        --netlist) GIVEN_NETLIST=${2:?--netlist needs a file}; shift 2 ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
if [[ -n "$GIVEN_NETLIST" ]]; then
    [[ -s "$GIVEN_NETLIST" ]] || die "$GIVEN_NETLIST is empty or missing"
    # Cleanup must preserve the caller's file, including a symlink into RUN.
    target="$(realpath -e -- "$GIVEN_NETLIST")"
    GIVEN_NETLIST="$(realpath -e -- "$(dirname -- "$GIVEN_NETLIST")")/$(basename -- "$GIVEN_NETLIST")"
    if [[ "$GIVEN_NETLIST" == "$REPO/$RUN/"* || "$target" == "$REPO/$RUN/"* ]]; then
        die "--netlist must be outside $RUN, which is cleared before each run"
    fi
fi
scratch_lock flow/build/tile-cfgmem-run.lock || exit 1
if [[ -n "$OUT" && -e "$OUT" && -n "$(ls -A "$OUT")" ]]; then
    die "$OUT is not empty; records are append-only"
fi

for f in "$FIX"/{fabric_spec.json,logic4_configmem.map,top_io.bin,top_io.cfg,top_reg.bin,top_reg.cfg}; do
    n="${f#"$FIX"/}"
    want="$(awk -v n="$n" '$2 == n { print $1 }' "$FIX/PROVENANCE.txt")"
    [[ -n "$want" && "$(sha256sum "$f" | cut -d' ' -f1)" == "$want" ]] \
        || die "$f differs from its PROVENANCE.txt sha256"
done
want="$(awk '$2 == "logic4_configmem.map" { print $1 }' "$FIX2/PROVENANCE.txt")"
[[ "$(sha256sum "$FIX2/logic4_configmem.map" | cut -d' ' -f1)" == "$want" ]] \
    || die "$FIX2/logic4_configmem.map differs from its PROVENANCE.txt sha256"

# shellcheck source=verification/common/flow/toolchain-pins.sh
source "$REPO/verification/common/flow/toolchain-pins.sh"
ICARUS_PIN="$(pin icarus-verilog version)"
ICARUS_BANNER="$(iverilog -V 2>&1 | sed -n 1p)"
icarus_banner_is_pinned "$ICARUS_BANNER" || die "iverilog $ICARUS_BANNER is not the pinned $ICARUS_PIN"
KLT_PIN="$(pin klayout-tools reported_version)"
KLT_VERSION_JSON="$($KLT version --format json)" || die "'$KLT version' failed"
KLT_VERSION="$(jq -er '.version' <<<"$KLT_VERSION_JSON")"
[[ "$KLT_VERSION" == "$KLT_PIN" ]] \
    || die "$KLT reports $KLT_VERSION, not the pinned $KLT_PIN (set KLT=\"uvx --from klayout-tools==$KLT_PIN klt\")"
KLT_COMMIT="$(jq -er '.git_commit' <<<"$KLT_VERSION_JSON")"
command -v yosys > /dev/null 2>&1 || die "yosys is not on PATH (klt synthesize runs it)"
YOSYS_BANNER="$(yosys -V)"

PDK_JSON="$($KLT pdk find --pdk ihp-sg13g2 --format json)" || die "ihp-sg13g2 PDK not found"
PDK_ROOT="$(jq -r .root <<<"$PDK_JSON")"
export PDK_ROOT
LIB="$PDK_ROOT/ihp-sg13g2/libs.ref/sg13g2_stdcell/verilog"
MODELS=("$LIB/sg13g2_stdcell.v" "$LIB/sg13g2_udp.v")
for f in "${MODELS[@]}"; do [[ -s "$f" ]] || die "missing cell model $f"; done
LIBERTY="$PDK_ROOT/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib"
[[ -s "$LIBERTY" ]] || die "missing $LIBERTY"

rm -rf "$RUN"
mkdir -p "$RUN/logs"

# dut_of <tag>: the DUT module a bench tag names.
dut_of() {
    case "$1" in
        rtl_latch|gl_latch|routed_latch) echo logic_tile_cfg_latch ;;
        rtl_ff|gl_ff) echo logic_tile_cfg_ff ;;
        mut_latch) echo logic_tile_cfg_latch_mut_stuck_frame ;;
        mut_ff) echo logic_tile_cfg_ff_mut_ungated ;;
        *) die "unknown bench $1" ;;
    esac
}

# bench <tag> <sources...>: compile the bench with the DUT the tag names and
# run it; print its verdict line.
bench() {
    local tag=$1 dut; shift
    dut="$(dut_of "$tag")"
    local flags=()
    [[ $tag == *_ff ]] && flags=(-DDUT_FF)
    iverilog -g2012 -s tb -o "$RUN/$tag.vvp" -DDUT="$dut" ${flags[@]+"${flags[@]}"} "$@" "$TB" \
        > "$RUN/logs/$tag.compile.log" 2>&1 \
        || { grep -v 'sorry: ifnone' "$RUN/logs/$tag.compile.log" | tail -20 >&2; die "$tag: iverilog compile failed"; }
    timeout --kill-after=10 "$SIM_TIMEOUT_SECONDS" vvp "$RUN/$tag.vvp" "+map=$FIX2/logic4_configmem.map" "+vec=$RUN/tile.vec" \
        > "$RUN/logs/$tag.sim.log" 2>&1 || { cat "$RUN/logs/$tag.sim.log" >&2; die "$tag: vvp exited nonzero"; }
    grep -E '^(PASS|FAIL): tb_logic_tile_cfgmem' "$RUN/logs/$tag.sim.log" | tail -1 || true
}
# expect <PASS|FAIL> <tag>: run the bench and require that verdict for the tag's DUT.
expect() {
    local verdict
    verdict="$(bench "$2" "${@:3}")"
    [[ "$verdict" == "$1: tb_logic_tile_cfgmem ($(dut_of "$2"), "* ]] \
        || { cat "$RUN/logs/$2.sim.log" >&2; die "$2: expected a $1 for $(dut_of "$2"), got '$verdict'"; }
    if [[ "$1" == PASS ]]; then
        [[ "$verdict" == *" 0 failures)" ]] || die "$2: $verdict"
    else
        [[ "$verdict" == *" failures)" ]] || die "$2: $verdict"
    fi
    echo "   $2: $verdict"
}

echo "== unpacking the committed single-tile streams into frame writes"
python3 -I "$ADAPTER" "$FIX" > "$RUN/tile.vec" 2> "$RUN/logs/vec.gen.log" \
    || { cat "$RUN/logs/vec.gen.log" >&2; die "configmem_frames.py failed"; }
echo "   $(grep -c '^S ' "$RUN/tile.vec") streams, $(grep -c '^F ' "$RUN/tile.vec") frame records"

if [[ -z "$GIVEN_NETLIST" ]]; then
echo "== checking the 2x2 map against the experimental RTL's frame and bit of each held bit"
python3 - "$FIX2/logic4_configmem.map" > "$RUN/map.txt" <<'PY' || die "the map check failed"
import collections, sys
rows = [tuple(map(int, l.split())) for l in open(sys.argv[1]) if l.strip()]
assert all(len(r) == 4 for r in rows) and len(rows) == 632, "632 rows of <col> <row> <bit> <position>"
by = collections.defaultdict(dict)
for c, r, cb, pos in rows:
    by[(c, r)][cb - min(x[2] for x in rows if x[:2] == (c, r))] = pos
first = by[(1, 1)]
assert len(first) == 158 and all(by[t] == first for t in by), "every tile carries the same 158 rows"
frames = collections.Counter(p // 32 for p in first.values())
assert frames == {0: 32, 1: 32, 2: 32, 3: 32, 4: 30}, frames
for k, p in first.items():
    q, b = (4, k + 2) if k < 30 else (3 - (k - 30) // 32, (k - 30) % 32)
    assert (q, b) == (p // 32, p % 32), f"cfg[{k}]: RTL frame {q} bit {b}, map frame {p // 32} bit {p % 32}"
print("map: 632 rows, 4 tiles x 158 identical rows; frames", dict(sorted(frames.items())),
      "(frame 4 bits 31..2; its bits 0 and 1 and frames 5..19 hold no bit)")
print("rtl: the frame and FrameData bit logic_tile_cfg_{latch,ff}.v name for each of the 158 held bits equal the map's")
PY
sed 's/^/   /' "$RUN/map.txt"

echo "== simulating the experimental tiles at the RTL (held bits vs the map model, tile logic vs the stamped tile)"
expect PASS rtl_latch $STAMPED $MODELS_PACK $EXP/logic_tile_cfg_latch.v $EXP/logic_tile_cfg_ff.v
expect PASS rtl_ff $STAMPED $MODELS_PACK $EXP/logic_tile_cfg_latch.v $EXP/logic_tile_cfg_ff.v
expect FAIL mut_latch $STAMPED $MODELS_PACK $EXP/logic_tile_cfg_latch.v $EXP/logic_tile_cfg_ff.v $MUT
expect FAIL mut_ff $STAMPED $MODELS_PACK $EXP/logic_tile_cfg_latch.v $EXP/logic_tile_cfg_ff.v $MUT
fi

area_accounting() {
python3 - "$RUN" "$TILEREC" "$LOADERREC" > "$RUN/area.txt" <<'PY' || die "area accounting failed"
import json, re, sys
from pathlib import Path
run, tilerec, loaderrec = sys.argv[1:]
def env(name):
    return json.load(open(f"{run}/{name}.synthesize.json"))
def stats(name):
    st = json.load(open(f"{run}/{name}.stats.json"))
    return {k.lstrip("\\"): v for k, v in st["modules"].items()}
base_env = env("base")
rec = json.load(open(Path(tilerec) / "synthesize.json"))
assert base_env["area_um2"] == rec["area_um2"], "the base tile control is not the record's area"
assert base_env["instance_counts_by_type"] == rec["instance_counts_by_type"], "the base tile control is not the record's cells"
assert base_env["provenance"]["deck"] == rec["provenance"]["deck"] and base_env["engine_version"] == rec["engine_version"]
base = base_env["area_um2"]
loader_env = json.load(open(Path(loaderrec) / "synthesize.json"))
m = re.search(r"4 x ([\d.]+) = ([\d.]+) um\^2", (Path(loaderrec) / "area.txt").read_text())
loader_store, loader_stores = float(m.group(1)), float(m.group(2))
loader_total = loader_env["area_um2"]
loader_handling = loader_total - loader_stores
print(f"library {env('latch')['provenance']['deck']['name']}, yosys {env('latch')['engine_version']}, "
      f"clock target {env('latch')['clock_targets']['delay_target_ps'] / 1000:g} ns; areas in um^2 of mapped cells")
print(f"base tile control, mapped in this run: {base:.4f}, {base_env['instance_count']} cells = the record's ({tilerec})")
for name, top, store in (("latch", "logic_tile_cfg_latch", "logic4_cfg_latch_store"),
                         ("ff", "logic_tile_cfg_ff", "logic4_cfg_ff_store"),
                         ("latch_qn", "logic_tile_cfg_latch_qn", "logic4_cfg_latch_qn_store")):
    e, st = env(name), stats(name)
    logic = st["logic_tile_routed"]["area"]
    assert logic == base, f"{name}: the stamped tile logic maps to {logic}, not {base}"
    s = st[store]
    print(f"{name} tile: {e['area_um2']:.4f}, {e['instance_count']} cells: storage {s['area']:.4f} ("
          + ", ".join(f"{k} x {v}" for k, v in sorted(s['num_cells_by_type'].items()))
          + f") + tile logic {logic:.4f}; increase over the base tile {e['area_um2'] - base:.4f} "
          f"({(e['area_um2'] / base - 1) * 100:.1f} %)")
ff = env("ff")
assert stats("ff")["logic4_cfg_ff_store"]["area"] == loader_store, "the flip-flop store is not the loader's storage block"
print(f"external loader (#229): {loader_total:.4f} for four tiles = {loader_total / 4:.4f} per tile "
      f"(storage {loader_store:.4f} + frame handling {loader_handling / 4:.4f}); "
      f"the flip-flop tile's storage is that storage block, cell for cell")
for name in ("latch", "ff", "latch_qn"):
    e = env(name)
    print(f"ratio {name} tile / base tile: {e['area_um2'] / base:.3f}; "
          f"{name} tile / loader per tile: {e['area_um2'] / (loader_total / 4):.3f}")
print(f"ratio latch storage / flip-flop storage: {stats('latch')['logic4_cfg_latch_store']['area'] / loader_store:.4f}")
PY
sed 's/^/   /' "$RUN/area.txt"
}

if [[ -n "$GIVEN_NETLIST" ]]; then
    cp -- "$GIVEN_NETLIST" "$RUN/logic_tile_cfg_latch_given.v"
    NET_SHA256="$(sha256sum < "$RUN/logic_tile_cfg_latch_given.v" | cut -d' ' -f1)"
    # The routed netlist is flat, so the reference tile of the bench is the
    # stamped RTL beside it.
    echo "== replaying the bench on the given netlist $GIVEN_NETLIST (sha256 $NET_SHA256)"
    expect PASS routed_latch "$RUN/logic_tile_cfg_latch_given.v" "${MODELS[@]}" $STAMPED
else
echo "== synthesizing the two tiles, the base tile as a control, and the literal-ConfigMem form onto sg13g2_stdcell"
rm -rf "$BUILD"
mkdir -p "$BUILD"
synthesize() {  # synthesize <name> <top> <sources...>; the request is $LATCH_REQ
    local name=$1 top=$2; shift 2
    local sources=("$@")
    local dir="$BUILD/$name"
    mkdir -p "$dir"
    cp $STAMPED "$dir/"
    for s in "${sources[@]}"; do cp "$s" "$dir/"; done
    cp "$LATCH_REQ" "$dir/synthesize.json"
    $KLT synthesize "$dir/synthesize.json" --pdk ihp-sg13g2 --format json \
        > "$RUN/$name.synthesize.json" 2> "$RUN/logs/$name.synthesize.stderr" \
        || { cat "$RUN/logs/$name.synthesize.stderr" >&2; die "klt synthesize failed for $name"; }
    [[ "$(jq -r .status "$RUN/$name.synthesize.json")" == ok ]] || die "klt synthesize did not report ok for $name"
    jq -e '.structural.latches == 0 and .structural.comb_loops == 0 and .structural.multi_driven == 0' \
        "$RUN/$name.synthesize.json" > /dev/null || die "the mapped $name tile has latches, combinational loops or a multi-driven net"
    local net
    net="$(jq -r '.netlist_path | if type == "object" then .path else . end' "$RUN/$name.synthesize.json")"
    [[ -s "$net" ]] || die "klt synthesize named no netlist for $name"
    cp "$net" "$RUN/${top}_synth.v"
    cp "$(dirname "$net")/$top"_stats.json "$RUN/$name.stats.json"
    echo "   $name: $(jq -r '"\(.instance_count) cells, \(.area_um2) um^2"' "$RUN/$name.synthesize.json")"
}
# The latch request is the trial flow's own, so the area and the layout use
# one request; the others are it without the latch_map, with their top and sources.
jq 'del(.latch_map) | .sources = ["lut4_slice.v", "logic_tile_switch_matrix.v", "logic_tile_routed.v", "logic_tile_cfg_ff.v"] | .hdl_toplevel = "logic_tile_cfg_ff"' \
    "$LATCH_REQ" > "$BUILD/synthesize-ff.json"
jq '.sources = ["lut4_slice.v", "logic_tile_switch_matrix.v", "logic_tile_routed.v", "models_pack.v", "logic_tile_cfg_latch_qn.v"] | .hdl_toplevel = "logic_tile_cfg_latch_qn"' \
    "$LATCH_REQ" > "$BUILD/synthesize-latch_qn.json"
cp layout/requests/synthesize.json "$BUILD/synthesize-base.json"
synthesize latch logic_tile_cfg_latch "$EXP/logic_tile_cfg_latch.v"
LATCH_REQ="$BUILD/synthesize-ff.json" synthesize ff logic_tile_cfg_ff "$EXP/logic_tile_cfg_ff.v"
LATCH_REQ="$BUILD/synthesize-latch_qn.json" synthesize latch_qn logic_tile_cfg_latch_qn "$MODELS_PACK" "$EXP/logic_tile_cfg_latch_qn.v"
LATCH_REQ="$BUILD/synthesize-base.json" synthesize base logic_tile_routed
area_accounting
echo "== simulating the mapped tiles with the SG13G2 cell models (gate level, zero delay)"
expect PASS gl_latch "$RUN/logic_tile_cfg_latch_synth.v" "${MODELS[@]}"
expect PASS gl_ff "$RUN/logic_tile_cfg_ff_synth.v" "${MODELS[@]}"
fi

if [[ -n "$OUT" ]]; then
    STAGE="$(record_stage "$OUT")"
    trap 'rm -rf "$STAGE"' EXIT
    mkdir "$STAGE/logs"
    if [[ -n "$GIVEN_NETLIST" ]]; then
        cp "$RUN/logic_tile_cfg_latch_given.v" "$STAGE/logic_tile_cfg_latch.routed.v"
        cp "$RUN/logs/routed_latch."* "$STAGE/logs/"
    else
        cp "$RUN/"{tile.vec,map.txt,area.txt} "$RUN/"*.synthesize.json "$STAGE/"
        cp "$RUN/"{logic_tile_cfg_latch,logic_tile_cfg_ff,logic_tile_cfg_latch_qn,logic_tile_routed}_synth.v "$STAGE/"
        cp "$RUN/"{latch,ff,latch_qn,base}.stats.json "$STAGE/"
        cp "$RUN/logs/"* "$STAGE/logs/"
        [[ -s "$RUN/logs/vec.gen.log" ]] || rm -f "$STAGE/logs/vec.gen.log"
        for n in latch ff latch_qn base; do [[ -s "$RUN/logs/$n.synthesize.stderr" ]] || rm -f "$STAGE/logs/$n.synthesize.stderr"; done
    fi
    {
        echo "run: $(date -u +%Y-%m-%dT%H:%M:%SZ) at $(git rev-parse HEAD)"
        echo "klt: $KLT_VERSION ($KLT_COMMIT)"
        echo "yosys: $YOSYS_BANNER"
        echo "iverilog: $ICARUS_BANNER"
        if [[ -n "$GIVEN_NETLIST" ]]; then
            echo "netlist: $GIVEN_NETLIST ($NET_SHA256), replayed as is; not synthesized here"
        fi
        echo "pdk: $(jq -r '"\(.variant) \(.version)"' <<<"$PDK_JSON")"
        echo "liberty: sg13g2_stdcell_typ_1p20V_25C ($(sha256sum "$LIBERTY" | cut -d' ' -f1))"
    } > "$STAGE/env.txt"
    {
        sha256sum $EXP/logic_tile_cfg_latch.v $EXP/logic_tile_cfg_ff.v $EXP/logic_tile_cfg_latch_qn.v $STAMPED $MODELS_PACK
        sha256sum "$TB" "$MUT" verification/tile-cfgmem.sh verification/record-guard.sh "$ADAPTER"
        sha256sum "$LATCH_REQ" layout/requests/synthesize.json
        sha256sum "$FIX2/logic4_configmem.map" "$FIX"/{fabric_spec.json,logic4_configmem.map,top_io.bin,top_io.cfg,top_reg.bin,top_reg.cfg}
        sha256sum "$TILEREC/synthesize.json" "$LOADERREC/synthesize.json" "$LOADERREC/area.txt"
        sha256sum "${MODELS[@]}" | sed "s#$LIB/#sg13g2_stdcell/verilog/#"
        sha256sum "$RUN/tile.vec" | sed "s#$RUN/#scratch/#"
        if [[ -n "$GIVEN_NETLIST" ]]; then
            sha256sum "$RUN/logic_tile_cfg_latch_given.v" | sed "s#$RUN/#scratch/#"
        else
            sha256sum "$RUN/"*_synth.v | sed "s#$RUN/#scratch/#"
        fi
    } > "$STAGE/inputs.sha256"
    record_publish "$STAGE" "$OUT"
    echo "== logs, netlists, envelopes and hashes written to $OUT"
fi
echo "== PASS: both storage options hold all 158 bits of frame transactions as the committed map says and configure the stamped tile logic; both broken stores fail"
