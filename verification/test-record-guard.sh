#!/usr/bin/env bash
# verification/test-record-guard.sh -- committed regression test for
# verification/record-guard.sh and its use by the fabric and layout drivers:
# a run that finds the scratch lock held declines before touching scratch
# files, of two runs publishing to one destination only one succeeds and its
# record stays intact, a synthesizing loader bench stays in its own scratch
# (issue #243), and the latch-fabric drivers (which use per-run scratch)
# delete no path they were given. Fixture checks reject missing or duplicate
# entries and changed files at the first failing path.
#
# Needs bash, coreutils, flock, git, jq and python3: the drivers run in a temp
# tree with stub EDA tools and no PDK. The synthesizing bench case copies the
# committed netlist and bitstream fixtures its hash checks require.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# Resolved: the drivers compare resolved input paths against their tree.
T="$(cd "$(mktemp -d)" && pwd -P)"
trap 'rm -rf "$T"' EXIT
fail() { echo "test-record-guard: FAIL: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$SCRIPT_DIR/record-guard.sh"

mkdir -p "$T/verification" "$T/flow/build"
cp "$SCRIPT_DIR/record-guard.sh" "$T/verification/"
for name in gatelevel loader; do
    cp "$SCRIPT_DIR/fabric-2x2-$name.sh" "$T/verification/"
    mkdir -p "$T/flow/build/loader" "$T/flow/build/fabric-2x2-$name"
    echo active > "$T/flow/build/loader/active"
    echo active > "$T/flow/build/fabric-2x2-$name/active"
    (
        scratch_lock "$T/flow/build/fabric-2x2-$name.lock" || exit 1
        rc=0
        bash "$T/verification/fabric-2x2-$name.sh" --out "$T/record-$name" > "$T/$name.log" 2>&1 || rc=$?
        [[ $rc -eq 1 ]] && grep -q 'another run in this worktree holds' "$T/$name.log"
    ) || { cat "$T/$name.log" >&2; fail "$name did not decline while the lock was held"; }
    [[ -f "$T/flow/build/loader/active" && -f "$T/flow/build/fabric-2x2-$name/active" && ! -e "$T/record-$name" ]] \
        || fail "$name touched files while the lock was held"
done

# A layout launched from its own directory must contend with the bench for
# the worktree's lock, before it can clear its build.
git init -q "$T"
for name in loader; do
    mkdir -p "$T/layout/$name" "$T/flow/build/$name"
    echo active > "$T/flow/build/$name/active"
    cp "$SCRIPT_DIR/../layout/$name/run.sh" "$T/layout/$name/"
    (
        scratch_lock "$T/flow/build/$name.lock" || exit 1
        cd "$T/layout/$name" || exit 1
        if RECORD_ID=contender bash run.sh > "$T/layout.log" 2>&1; then exit 1; fi
        grep -Fq "another run in this worktree holds flow/build/$name.lock" "$T/layout.log"
    ) || { cat "$T/layout.log" >&2; fail "$name layout did not take the worktree lock"; }
    [[ "$(cat "$T/flow/build/$name/active")" == active && ! -e "$T/layout/$name/records/contender" ]] \
        || fail "$name layout touched scratch or its record"
done

# Replay must reject an input that would be removed during cleanup, even
# when named through a symlink outside the run directory.
input="$T/flow/build/fabric-2x2-loader/from-route.v"
echo routed > "$input"
ln -s "$input" "$T/alias.v"
for netlist in "$input" "$T/alias.v"; do
    if bash "$T/verification/fabric-2x2-loader.sh" --netlist "$netlist" > "$T/replay.log" 2>&1; then
        fail "replay accepted an overlapping input"
    fi
    grep -q 'must be outside flow/build/fabric-2x2-loader' "$T/replay.log" || fail "replay refused for the wrong reason"
    [[ "$(cat "$input")" == routed ]] || fail "replay changed the input"
done

# A synthesizing loader bench runs while the layout's lock is held: it reaches
# synthesis with the committed request and both RTL sources staged in its own
# scratch, and leaves the layout's scratch alone. The stub klt checks what was
# staged, then fails at dispatch.
S="$T/synth-tree"
mkdir -p "$S/verification/common/flow" "$S/flow/build/loader" "$S/rtl" \
    "$S/layout/loader/requests" "$S/layout/fabric-2x2/records/20261224-d445c14" \
    "$S/stub" "$S/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/"{verilog,lib}
cp "$SCRIPT_DIR/record-guard.sh" "$SCRIPT_DIR/fabric-2x2-loader.sh" "$S/verification/"
cp "$SCRIPT_DIR/common/flow/toolchain-pins.sh" "$S/verification/common/flow/"
cp -r "$SCRIPT_DIR/bitstream-2x2" "$S/verification/"
cp -r "$SCRIPT_DIR/../rtl/fabric-2x2" "$S/rtl/"
cp "$SCRIPT_DIR/../flow/toolchain.json" "$S/flow/"
cp "$SCRIPT_DIR/../layout/loader/requests/synthesize.json" "$S/layout/loader/requests/"
cp "$SCRIPT_DIR/../layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v" \
    "$S/layout/fabric-2x2/records/20261224-d445c14/"
for f in verilog/sg13g2_stdcell.v verilog/sg13g2_udp.v lib/sg13g2_stdcell_typ_1p20V_25C.lib; do
    echo model > "$S/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/$f"
done
cat > "$S/stub/klt" <<STUB
#!/usr/bin/env bash
case "\$1 \$2" in
    "version --format") jq -c '{version: ."klayout-tools".reported_version, git_commit: "stub"}' "$S/flow/toolchain.json" ;;
    "pdk find") echo '{"root": "$S/pdk", "variant": "stub", "version": "0"}' ;;
    synthesize\ *)
        d="\$(dirname "\$2")"
        [[ "\$2" == flow/build/fabric-2x2-loader/synth/synthesize.json ]] &&
            cmp "\$2" layout/loader/requests/synthesize.json &&
            cmp "\$d/cfg_loader.v" rtl/fabric-2x2/cfg_loader.v &&
            cmp "\$d/logic4_cfg_regs.v" rtl/fabric-2x2/logic4_cfg_regs.v &&
            touch "$S/dispatched"
        exit 1 ;;
    *) exit 1 ;;
esac
STUB
printf '#!/usr/bin/env bash\necho "Icarus Verilog version %s (stub)"\n' \
    "$(jq -r '."icarus-verilog".version' "$S/flow/toolchain.json")" > "$S/stub/iverilog"
printf '#!/usr/bin/env bash\necho "Yosys (stub)"\n' > "$S/stub/yosys"
chmod +x "$S/stub/"*
echo routed > "$S/flow/build/loader/sentinel"
(
    scratch_lock "$S/flow/build/loader.lock" || exit 1
    rc=0
    PATH="$S/stub:$PATH" KLT="$S/stub/klt" bash "$S/verification/fabric-2x2-loader.sh" \
        > "$S/synth.log" 2>&1 || rc=$?
    [[ $rc -eq 1 && -f "$S/dispatched" ]] && grep -q 'klt synthesize failed' "$S/synth.log"
) || { cat "$S/synth.log" >&2; fail "synthesizing bench did not dispatch its staged request with the layout lock held"; }
[[ "$(cat "$S/flow/build/loader/sentinel" 2>/dev/null)" == routed && "$(ls -A "$S/flow/build/loader")" == sentinel ]] \
    || fail "synthesizing bench touched the layout's scratch"

# The latch-fabric drivers, run past their scratch setup with stub tools. Their
# inputs and outputs sit where a fixed scratch directory would be, named
# directly or through a symlink: everything there must survive.
ROOT="$SCRIPT_DIR/.."
MODELS="$T/pdk/ihp-sg13g2/libs.ref/sg13g2_stdcell/verilog"
mkdir -p "$T/stub" "$MODELS" "$T/verification/common/flow" "$T/verification/bitstream-2x2" \
    "$T/verification/fabric-2x2-cfgmem" "$T/verification/gatelevel"
cp "$ROOT/flow/"{klt-engine-gate.sh,capture-step.sh,toolchain.json} "$T/flow/"
cp "$SCRIPT_DIR/common/flow/toolchain-pins.sh" "$T/verification/common/flow/"
cp "$SCRIPT_DIR/fabric-2x2-cfgmem.sh" "$T/verification/"
klayout="$(jq -r .klayout.version "$T/flow/toolchain.json")"
icarus="$(jq -r '."icarus-verilog".version' "$T/flow/toolchain.json")"

cat > "$T/stub/klt" <<STUB
#!/usr/bin/env bash
case "\$1 \$2" in
    "version --format") echo '{"klayout_version": "$klayout"}' ;;
    "pdk find") echo '{"root": "$T/pdk", "variant": "stub", "version": "0"}' ;;
    *) exit 1 ;;
esac
STUB
cat > "$T/stub/klt-python" <<STUB
#!/usr/bin/env bash
[[ \$1 == -c ]] && echo $klayout
STUB
cat > "$T/stub/iverilog" <<STUB
#!/usr/bin/env bash
if [[ \$1 == -V ]]; then echo "Icarus Verilog version $icarus (stub)"; exit; fi
while [[ \$1 != -o ]]; do shift; done
touch "\$2"
STUB
cat > "$T/stub/vvp" <<'STUB'
#!/usr/bin/env bash
m=0 u=0 verdict='PASS: tb_fabric_cfgmem (96 checks, 0 failures)'
if [[ "$*" == *perturbed.bin* ]]; then m=1 verdict='FAIL: tb_fabric_cfgmem (96 checks, 32 failures)'; fi
if [[ "$*" == *+cut* ]]; then u=5 verdict='FAIL: tb_fabric_cfgmem (96 checks, 40 failures)'; fi
printf '%s\n' 'stream: 80 frame records, 40 written to columns X1 and X2' \
    "config: 632 bits compared, $m mismatches, $u unknowns" "unknown values: $u" "$verdict"
STUB
chmod +x "$T/stub/"*

intact() { [[ "$(cat "$1" 2>/dev/null)" == "$2" ]] || fail "$1 was deleted or changed"; }

# Layout: --tile-record inside the once-fixed scratch directory.
mkdir -p "$T/layout/fabric-2x2-cfgmem"
cp "$ROOT/layout/fabric-2x2-cfgmem/run.sh" "$T/layout/fabric-2x2-cfgmem/"
tile="$T/flow/build/fabric-2x2-cfgmem/tile"
mkdir -p "$tile"
echo active > "$T/flow/build/fabric-2x2-cfgmem/active"
echo routed > "$tile/logic_tile_cfg_latch.gds"
ln -s "$tile" "$T/tile-alias"
n=0
for record in "$tile" "$T/tile-alias"; do
    n=$((n + 1))
    if RECORD_ID="keep$n" KLT="$T/stub/klt" KLT_PY="$T/stub/klt-python" \
        bash "$T/layout/fabric-2x2-cfgmem/run.sh" --tile-record "$record" > "$T/layout.log" 2>&1; then
        fail "layout passed with stub tools"
    fi
    grep -q '== check-tiles' "$T/layout.log" || { cat "$T/layout.log" >&2; fail "layout stopped before its steps"; }
    intact "$tile/logic_tile_cfg_latch.gds" routed
    intact "$T/flow/build/fabric-2x2-cfgmem/active" active
done
[[ -z "$(compgen -G "$T/flow/build/fabric-2x2-cfgmem.??????")" ]] || fail "layout left its scratch behind"

# Simulation: --record and --out inside the once-fixed scratch directory.
old="$T/flow/build/fabric-2x2-cfgmem-sim"
rec="$old/record"
mkdir -p "$rec"
echo gds > "$rec/fabric_2x2.gds"
echo spice > "$rec/fabric_2x2.gate.spice"
printf '%s\n' 'module stub;' '    assign x1y1_FrameData_O[3] = x1y1_FrameData[3];' > "$rec/fabric_2x2.lvs.v"
digest() { sha256sum "$1" | cut -d' ' -f1; }
jq -n --arg g "$(digest "$rec/fabric_2x2.gds")" --arg s "$(digest "$rec/fabric_2x2.gate.spice")" \
    '{status: "extracted", netlist_sha256: $s, provenance: {input: {content_hash: $g}}}' > "$rec/extract.json"
jq -n --arg s "$(digest "$rec/fabric_2x2.gate.spice")" --arg v "$(digest "$rec/fabric_2x2.lvs.v")" \
    '{status: "match", environment: {layout_sha256: $s, reference_sha256: $v}}' > "$rec/lvs.json"
for f in cross_tile.{bin,cfg} perturbed.{bin,cfg}; do
    echo "$f" > "$T/verification/bitstream-2x2/$f"
    echo "$(digest "$T/verification/bitstream-2x2/$f") $f" >> "$T/verification/bitstream-2x2/PROVENANCE.txt"
done
touch "$T/layout/fabric-2x2-cfgmem/check-latches.py" "$T/verification/fabric-2x2-cfgmem/tb_fabric_cfgmem.v" \
    "$T/verification/gatelevel/fabric_2x2_harness.vh"
echo model > "$MODELS/sg13g2_stdcell.v"
echo model > "$MODELS/sg13g2_udp.v"
ln -s "$rec" "$T/record-alias"
cp "$rec/extract.json" "$T/extract.saved"

replay() { # <record> <out>
    PATH="$T/stub:$PATH" KLT="$T/stub/klt" bash "$T/verification/fabric-2x2-cfgmem.sh" \
        --record "$1" --out "$2" > "$T/replay.log" 2>&1 || { cat "$T/replay.log" >&2; fail "stub replay of $1 failed"; }
}
replay "$rec" "$old/out"
grep -Fxq "$(digest "$T/verification/record-guard.sh")  verification/record-guard.sh" "$old/out/inputs.sha256" \
    || fail "replay did not record the fixture checker's digest"
published="$(cat "$old/out/env.txt")"
replay "$T/record-alias" "$T/second-out"
intact "$old/out/env.txt" "$published"
intact "$rec/fabric_2x2.gds" gds
intact "$rec/fabric_2x2.gate.spice" spice
intact "$rec/extract.json" "$(cat "$T/extract.saved")"
[[ -f "$rec/fabric_2x2.lvs.v" && -f "$rec/lvs.json" ]] || fail "replay deleted its record"
[[ -z "$(compgen -G "$old.??????")" ]] || fail "replay left its scratch behind"

# Use the replay's fixtures. A near match for cross_tile.cfg must be ignored
# and the tab before the exact name must work like the replay's single space.
fixtures="$T/verification/bitstream-2x2"
manifest="$fixtures/PROVENANCE.txt"
expect_fixture_failure() {
    local rc=0
    check_fixtures "$fixtures" cross_tile.bin cross_tile.cfg perturbed.bin 2> "$T/fixture.log" || rc=$?
    [[ $rc == 1 && "$(cat "$T/fixture.log")" == "error: $fixtures/cross_tile.cfg differs from its PROVENANCE.txt sha256" ]] \
        || fail "wrong fixture failure for $1"
}
cfg_digest="$(digest "$fixtures/cross_tile.cfg")"
printf '%s  cross_tile.bin\n%s  cross_tileXcfg\n' "$(digest "$fixtures/cross_tile.bin")" "$cfg_digest" > "$manifest"
expect_fixture_failure "missing entry"
printf '%s\tcross_tile.cfg\n' "$cfg_digest" >> "$manifest"
check_fixtures "$fixtures" cross_tile.bin cross_tile.cfg || fail "valid fixtures rejected"
printf '%s  cross_tile.cfg\n' "$cfg_digest" >> "$manifest"
expect_fixture_failure "duplicate entry"
sed -i '$d' "$manifest"
echo changed >> "$fixtures/cross_tile.cfg"
expect_fixture_failure "changed bytes"

# Both stages exist before either publishes: the overlap the up-front
# emptiness check cannot see. Once for an absent destination, once for an
# empty one.
mkdir "$T/empty"
for out in "$T/absent/record" "$T/empty"; do
    a="$(record_stage "$out")"
    b="$(record_stage "$out/")"
    [[ "$a" != "$b" ]] || fail "two runs got one staging directory"
    mkdir "$a/logs" "$b/logs"
    echo first > "$a/env.txt"
    echo second > "$b/env.txt"
    record_publish "$a" "$out" || fail "the first publish to $out failed"
    if record_publish "$b" "$out/" 2> "$T/publish.log"; then fail "a second publish to $out succeeded"; fi
    grep -q 'append-only' "$T/publish.log" || fail "the refusal did not say why"
    [[ "$(cat "$out/env.txt")" == first && "$(ls -A "$out" | sort | tr '\n' ' ')" == "env.txt logs " && -z "$(ls -A "$out/logs")" ]] \
        || fail "the published record at $out was altered"
    [[ ! -e "$a" && ! -e "$b" ]] || fail "a staging directory was left behind"
done
echo "test-record-guard: PASS"
