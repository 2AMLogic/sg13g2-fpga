#!/usr/bin/env bash
# verification/test-generator-log-normalize.sh -- committed regression test
# for the FABulous generator-log normalization that
# verification/fabulous-generation.sh (G1) and verification/fabric-2x2.sh
# (G2) share through verification/manifest-mask.sh (issue #183).
#
# The guarantee under test: both drivers normalize a generator log to the
# bytes their records document -- ANSI escapes stripped, every checkout- and
# host-absolute prefix rewritten to its placeholder, the hash-ordered
# tile-name list on each `Generating tile` line sorted, then sorted unique
# lines -- and the two evidence policies stay where the records put them:
# G1 drops the three tool-probe classes (the `Resolved <tool> path:` probes,
# the `<tool> not found in PATH` warnings, the `PDK_root` warning) while G2
# keeps them. And the FAB_YOSYS_PATH guard still rejects in both drivers: G1
# reads a `Resolved yosys path:` line from the ANSI-stripped raw log (its
# normalization removes exactly that line), G2 from the normalized log.
#
# Until issue #183 each driver carried a byte-identical private copy of the
# pipeline. The expected bytes below are what those copies produced for this
# fixture, so the test pins the refactor's equivalence and keeps the shared
# pipeline honest afterwards: a change to its tile-line grammar, its ordering
# or the mask rule that moved either record's generator.log fails here.
#
# The harness runs the real drivers in a temp tree laid out like the repo,
# with every pinned tool replaced by a stub: the stub FABulous prints the
# fixture log and lays out the files the drivers hash; the stub yosys,
# nextpnr-generic and bit_gen carry G2's mapping stage to its end. The
# fixture is written from the tree's own paths, so the mask is exercised on
# real absolute paths, and covers colored lines, two permutations each of two
# tile-name sets, single-tile lines, byte-identical duplicate lines, a path
# under every masked prefix (<project>, <oss-cad-suite>, <fab-venv>, <repo>,
# <home>), a fixed system path that must stay as-is, and the three
# tool-probe classes:
#
#   - accept:  each driver exits 0 and its normalized log equals the
#              expected bytes for its record;
#   - reject:  the fixture plus a colored `Resolved yosys path:` line: each
#              driver exits 1 with its own FAB_YOSYS_PATH error, G1 naming
#              the raw path (its normalized log no longer carries the line)
#              and G2 the masked one.
#
# GNORM_G1, GNORM_G2 and GNORM_MASK point the test at copies of the two
# drivers and the helper, to test a variant without touching the committed
# files (used to check that the pre-#183 drivers, with their private copies
# of the pipeline, produce the same expected bytes).
#
# Needs only bash + coreutils + python3; run directly or from CI.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
G1_SRC="${GNORM_G1:-$SCRIPT_DIR/fabulous-generation.sh}"
G2_SRC="${GNORM_G2:-$SCRIPT_DIR/fabric-2x2.sh}"
MASK_SRC="${GNORM_MASK:-$SCRIPT_DIR/manifest-mask.sh}"
for f in "$G1_SRC" "$G2_SRC" "$MASK_SRC"; do
    [[ -f "$f" ]] || { echo "test-generator-log-normalize: no file at $f" >&2; exit 1; }
done

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fail() { echo "test-generator-log-normalize: FAIL: $*" >&2; exit 1; }
dump() { sed -n '1,25p' "$T/out" >&2; }

# $HOME is masked to <home>, so it is fixed under the temp dir rather than
# left to the host: the fixture's home-relative lines must mask the same way
# everywhere the test runs.
export HOME="$T/home"
TREE="$T/tree"
BUILD="$TREE/flow/build"
OSS="$BUILD/oss-cad-suite"
VENV="$BUILD/fab-venv"
G1DIR="$BUILD/fabulous-run"
G2DIR="$BUILD/fabulous-2x2"
E=$'\x1b'

# --- the stub toolchain ------------------------------------------------------

mkdir -p "$T/stubs"
# FABulous: `script FABulous.tcl` prints the fixture log and lays out the
# generated tree the drivers hash afterwards (in the project copy they cd
# into); eFPGA.v names two LOGIC4 tiles, the coordinates G2's crossing check
# accepts. `--version` is G2's mapping log banner.
cat > "$T/stubs/FABulous" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" = "--version" ]]; then echo "FABulous CLI 0.0.0 (stub)"; exit 0; fi
cat "$GNORM_FIXTURE"
mkdir -p Fabric Tile/LOGIC4 .FABulous
printf 'module eFPGA(); Tile_X1Y0_LOGIC4 a(); Tile_X1Y1_LOGIC4 b(); endmodule\n' > Fabric/eFPGA.v
printf 'module eFPGA_top(); endmodule\n' > Fabric/eFPGA_top.v
printf '{"creator": "stub"}\n' > Tile/LOGIC4/lut4_ff_bel.json
printf 'Src,\n' > eFPGA_geometry.csv
printf 'spec' > .FABulous/bitStreamSpec.bin
exit 0
EOF

cat > "$T/stubs/yosys" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" = "-V" ]]; then echo "Yosys 0.0 (stub)"; exit 0; fi
# -p '<synth script ending in -json <path>>' <src>...: the JSON path is a
# token of the synth script, not an argv of its own; that file is what the
# G2 manifest hashes from the mapping directory.
json=""
while [ $# -gt 0 ]; do
    case "$1" in
        *"-json "*) json="${1##*-json }"; json="${json%% *}" ;;
    esac
    shift
done
mkdir -p "$(dirname "$json")"; printf '{}\n' > "$json"
EOF

cat > "$T/stubs/nextpnr-generic" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "${1:-}" = "--version" ]]; then echo "nextpnr-generic -- Next Generation Place and Route (stub)"; exit 0; fi
# -o fasm=<path>: one routed net with a LOGIC4 -> LOGIC4 crossing, in the
# feature grammar the driver's crossing check parses.
for a in "$@"; do
    case "$a" in
        fasm=*) f="${a#fasm=}"; mkdir -p "$(dirname "$f")"
                printf "# routing for net 'stub_net'\nX1Y0.LA_O.W6BEG0\nX1Y1.W6END0.LA_I0\n" > "$f" ;;
    esac
done
EOF

cat > "$T/stubs/bit_gen" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" = "genBitstream" ]] || { echo "stub bit_gen: unexpected argv: $*" >&2; exit 1; }
mkdir -p "$(dirname "$4")"; printf 'stub-bitstream\n' > "$4"
EOF
chmod +x "$T/stubs/"*

# --- the temp tree -----------------------------------------------------------

mktree() {  # a fresh repo skeleton under $TREE, the drivers and stubs installed
    rm -rf "$TREE"
    mkdir -p "$TREE/flow/build/oss-cad-suite/bin" "$TREE/flow/build/fab-venv/bin" \
        "$TREE/verification" "$TREE/rtl/common/fabulous/nextpnr" "$TREE/rtl/fabric-2x2" "$HOME"
    cp "$G1_SRC" "$TREE/verification/fabulous-generation.sh"
    cp "$G2_SRC" "$TREE/verification/fabric-2x2.sh"
    cp "$MASK_SRC" "$TREE/verification/manifest-mask.sh"
    chmod +x "$TREE/verification/"*.sh
    : > "$TREE/rtl/common/fabulous/FABulous.tcl"
    printf '1,2\n' > "$TREE/rtl/common/fabulous/fabric.csv"
    cp "$TREE/rtl/common/fabulous/fabric.csv" "$TREE/rtl/fabric-2x2/fabric.csv"
    : > "$TREE/rtl/common/fabulous/nextpnr/prims.v"
    : > "$TREE/rtl/fabric-2x2/cross_tile.v"
    cp "$T/stubs/yosys" "$T/stubs/nextpnr-generic" "$OSS/bin/"
    cp "$T/stubs/FABulous" "$T/stubs/bit_gen" "$VENV/bin/"
}

write_fixture() {  # write_fixture <file> <gendir>: the log the stub FABulous prints
    local f="$1" gendir="$2"
    {
        printf '%s\n' \
            "${E}[32mINFO | Running FABulous${E}[0m" \
            "INFO | Generating tile CAP_E CAP_N CAP_S CAP_W LOGIC4" \
            "INFO | Generating tile LOGIC4 CAP_W CAP_S CAP_N CAP_E" \
            "INFO | Generating tile LOGIC4 CAP_S CAP_N" \
            "INFO | Generating tile CAP_N CAP_S LOGIC4" \
            "INFO | Generating tile CAP_E" \
            "INFO | Generating tile LOGIC4" \
            "${E}[1;33mINFO | Generating tile CAP_W${E}[0m" \
            "INFO | Generating tile CAP_W" \
            "INFO | Generating tile CAP_W" \
            "INFO | Output file: $gendir/Fabric/eFPGA.v" \
            "INFO | Execute TCL script $gendir/FABulous.tcl" \
            "INFO | Running at: $gendir" \
            "INFO | Using models pack at: $gendir/Fabric/models_pack.v" \
            "INFO | yosys models from $OSS/share/yosys/abc9_model.v" \
            "INFO | python from $VENV/bin/python" \
            "INFO | reading $TREE/rtl/fabric-2x2/cross_tile.v" \
            "INFO | Found fabric.csv in the project directory loading that file as the definition of the fabric" \
            "${E}[32mINFO | Resolved openroad path: $OSS/bin/openroad${E}[0m" \
            "INFO | Resolved iverilog path: $HOME/.local/bin/iverilog" \
            "INFO | Resolved klayout path: /usr/bin/klayout" \
            "INFO | Resolved nextpnr-generic path: None" \
            "WARNING | ghdl not found in PATH during settings initialisation. Some features may be unavailable." \
            "WARNING | PDK_root or PDK is not set. Back-end GDS features may be unavailable." \
            "WARNING | The 'run_FABulous_fabric' command is deprecated. Use 'run_fab' instead."
    } > "$f"
}

run() {  # run <g1|g2> <fixture>; sets rc, writes $T/out
    local driver
    if [[ "$1" = g1 ]]; then driver=fabulous-generation; else driver=fabric-2x2; fi
    rc=0
    GNORM_FIXTURE="$2" "$TREE/verification/$driver.sh" > "$T/out" 2>&1 || rc=$?
}

# --- the expected bytes ------------------------------------------------------
# G1: the fixture with the three tool-probe classes dropped.
cat > "$T/expected-g1.log" <<'EOF'
INFO | Execute TCL script <project>/FABulous.tcl
INFO | Found fabric.csv in the project directory loading that file as the definition of the fabric
INFO | Generating tile CAP_E
INFO | Generating tile CAP_E CAP_N CAP_S CAP_W LOGIC4
INFO | Generating tile CAP_N CAP_S LOGIC4
INFO | Generating tile CAP_W
INFO | Generating tile LOGIC4
INFO | Output file: <project>/Fabric/eFPGA.v
INFO | Running FABulous
INFO | Running at: <project>
INFO | Using models pack at: <project>/Fabric/models_pack.v
INFO | python from <fab-venv>/bin/python
INFO | reading <repo>/rtl/fabric-2x2/cross_tile.v
INFO | yosys models from <oss-cad-suite>/share/yosys/abc9_model.v
WARNING | The 'run_FABulous_fabric' command is deprecated. Use 'run_fab' instead.
EOF
# G2: the same, with the tool-probe lines kept as tool-resolution evidence.
cat > "$T/expected-g2.log" <<'EOF'
INFO | Execute TCL script <project>/FABulous.tcl
INFO | Found fabric.csv in the project directory loading that file as the definition of the fabric
INFO | Generating tile CAP_E
INFO | Generating tile CAP_E CAP_N CAP_S CAP_W LOGIC4
INFO | Generating tile CAP_N CAP_S LOGIC4
INFO | Generating tile CAP_W
INFO | Generating tile LOGIC4
INFO | Output file: <project>/Fabric/eFPGA.v
INFO | Resolved iverilog path: <home>/.local/bin/iverilog
INFO | Resolved klayout path: /usr/bin/klayout
INFO | Resolved nextpnr-generic path: None
INFO | Resolved openroad path: <oss-cad-suite>/bin/openroad
INFO | Running FABulous
INFO | Running at: <project>
INFO | Using models pack at: <project>/Fabric/models_pack.v
INFO | python from <fab-venv>/bin/python
INFO | reading <repo>/rtl/fabric-2x2/cross_tile.v
INFO | yosys models from <oss-cad-suite>/share/yosys/abc9_model.v
WARNING | PDK_root or PDK is not set. Back-end GDS features may be unavailable.
WARNING | The 'run_FABulous_fabric' command is deprecated. Use 'run_fab' instead.
WARNING | ghdl not found in PATH during settings initialisation. Some features may be unavailable.
EOF
# The two expectations differ in exactly the tool-probe policy.
for class in 'INFO | Resolved ' ' not found in PATH' 'WARNING | PDK_root or PDK is not set'; do
    grep -Fq -- "$class" "$T/expected-g2.log" || fail "harness: the G2 expectation lacks tool-probe class '$class'"
    grep -Fq -- "$class" "$T/expected-g1.log" && fail "harness: the G1 expectation carries tool-probe class '$class'"
done

# --- accept: each driver normalizes to its record's bytes ---------------------

mktree
write_fixture "$T/fixture.log" "$G1DIR"
run g1 "$T/fixture.log"
[[ "$rc" -eq 0 ]] || { dump; fail "fabulous-generation.sh: exited $rc on the fixture (want 0); output above"; }
if ! cmp -s "$BUILD/g1-generator.log" "$T/expected-g1.log"; then
    diff -u "$T/expected-g1.log" "$BUILD/g1-generator.log" >&2 || true
    fail "fabulous-generation.sh: the normalized log is not the G1 record's bytes (diff above)"
fi
write_fixture "$T/fixture.log" "$G2DIR"
run g2 "$T/fixture.log"
[[ "$rc" -eq 0 ]] || { dump; fail "fabric-2x2.sh: exited $rc on the fixture (want 0); output above"; }
if ! cmp -s "$BUILD/g2-generator.log" "$T/expected-g2.log"; then
    diff -u "$T/expected-g2.log" "$BUILD/g2-generator.log" >&2 || true
    fail "fabric-2x2.sh: the normalized log is not the G2 record's bytes (diff above)"
fi

# --- reject: FABulous ignored FAB_YOSYS_PATH ----------------------------------

mktree
write_fixture "$T/fixture-yosys.log" "$G1DIR"
printf '%s\n' "${E}[32mINFO | Resolved yosys path: $HOME/.local/bin/yosys${E}[0m" >> "$T/fixture-yosys.log"
run g1 "$T/fixture-yosys.log"
[[ "$rc" -eq 1 ]] || { dump; fail "fabulous-generation.sh: a Resolved yosys path line exited $rc (want 1, the raw-log guard); output above"; }
grep -Fq -- "error: FABulous ignored FAB_YOSYS_PATH and resolved yosys from PATH ($HOME/.local/bin/yosys)." "$T/out" \
    || { dump; fail "fabulous-generation.sh: no FAB_YOSYS_PATH error naming the raw path; output above"; }
grep -q 'Resolved yosys path:' "$BUILD/g1-generator.log" \
    && fail "fabulous-generation.sh: its normalization kept the Resolved yosys line it documents as dropped"
write_fixture "$T/fixture-yosys.log" "$G2DIR"
printf '%s\n' "${E}[32mINFO | Resolved yosys path: $HOME/.local/bin/yosys${E}[0m" >> "$T/fixture-yosys.log"
run g2 "$T/fixture-yosys.log"
[[ "$rc" -eq 1 ]] || { dump; fail "fabric-2x2.sh: a Resolved yosys path line exited $rc (want 1); output above"; }
grep -Fq -- "error: FABulous ignored FAB_YOSYS_PATH and resolved yosys from PATH (<home>/.local/bin/yosys)." "$T/out" \
    || { dump; fail "fabric-2x2.sh: no FAB_YOSYS_PATH error naming the masked path; output above"; }
grep -Fxq -- "INFO | Resolved yosys path: <home>/.local/bin/yosys" "$BUILD/g2-generator.log" \
    || fail "fabric-2x2.sh: the normalized log does not carry the Resolved yosys line it is checked on"

echo "test-generator-log-normalize: PASS (G1 and G2: fixture normalized to the records' bytes; G1 drops the tool-probe lines, G2 keeps them; resolved-yosys fallback rejected)"
