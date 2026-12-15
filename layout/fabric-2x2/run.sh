#!/usr/bin/env bash
# 2x2 LOGIC4 fabric layout: assemble four abutted copies of the committed routed
# tile (layout/fabric-2x2/assemble.py), then klt drc / extract / lvs on the
# assembled stream, klt array-check for pitch regularity, and -- per copy -- an
# LVS control of that copy on its own against the committed tile netlist
# (issue #189). No synthesis and no place-and-route: the tile is the committed
# record's routed GDS, laid out four times on its own pitch.
#
# Usage: layout/fabric-2x2/run.sh [--tile-record DIR]
#   --tile-record  the layout/records/<id>/ holding logic_tile_routed.gds and
#                  logic_tile_routed.routed.v (default: layout/records/20261030-09fa1bd)
# Env: KLT=<klt command> (default: klt), KLT_PY=<python with the pinned klayout>
#      (default: uvx --from klayout==<pin> python), RECORD_ID=<id> to override.
# Records: layout/fabric-2x2/records/<id>/ (append-only, never overwritten).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
KLT=${KLT:-klt}
TILE_RECORD="$REPO/layout/records/20261030-09fa1bd"
if [[ "${1:-}" == "--tile-record" ]]; then TILE_RECORD="$2"; fi
REQ="$HERE/requests"
PDK=ihp-sg13g2
PDK_ARGS=(--pdk "$PDK")

# Engine-version gate (flow/klt-flow.sh's, issue #130): the selected KLT's and the
# assembler's resolved KLayout engine must both be the flow/toolchain.json pin
# before PDK discovery or any record/build write.
EXPECTED_KLAYOUT=$(jq -r '.klayout.version // empty' "$REPO/flow/toolchain.json" 2>/dev/null)
PIN_RC=$?
KLT_STDERR=$(mktemp)
trap 'rm -f "$KLT_STDERR"' EXIT
replay_klt_stderr() { sed 's/^/  klt> /' "$KLT_STDERR" >&2; }
KLAYOUT_PROBE=$($KLT version --format json 2>"$KLT_STDERR")
PROBE_RC=$?
RESOLVED_KLAYOUT=$(jq -r '.klayout_version // empty' <<<"$KLAYOUT_PROBE" 2>/dev/null)
READ_RC=$?
KLT_PY=${KLT_PY:-uvx --from klayout=="$EXPECTED_KLAYOUT" python}
PY_KLAYOUT=$($KLT_PY -c 'import klayout; print(klayout.__version__)' 2>"$KLT_STDERR")
PY_RC=$?
if [[ $PIN_RC -ne 0 || -z "$EXPECTED_KLAYOUT" ]]; then
  replay_klt_stderr
  echo "cannot read .klayout.version from $REPO/flow/toolchain.json; klayout engine pin unknown" >&2
  exit 2
elif [[ $PROBE_RC -ne 0 || $READ_RC -ne 0 || -z "$RESOLVED_KLAYOUT" ]]; then
  replay_klt_stderr
  echo "klayout engine probe failed: '$KLT version --format json' did not report .klayout_version (required: $EXPECTED_KLAYOUT per flow/toolchain.json)" >&2
  exit 2
elif [[ "$RESOLVED_KLAYOUT" != "$EXPECTED_KLAYOUT" ]]; then
  replay_klt_stderr
  echo "klayout engine mismatch: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed $RESOLVED_KLAYOUT. Select the pinned engine in the environment and rerun, e.g.
  KLT=\"uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.9.0 --with klayout==$EXPECTED_KLAYOUT klt\" layout/fabric-2x2/run.sh (flow/README.md)" >&2
  exit 2
elif [[ $PY_RC -ne 0 || "$PY_KLAYOUT" != "$EXPECTED_KLAYOUT" ]]; then
  replay_klt_stderr
  echo "klayout engine mismatch in KLT_PY: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed '${PY_KLAYOUT:-none}'" >&2
  exit 2
fi

# Resolve the SG13G2 root explicitly and export it (the trap flow/klt-flow.sh
# documents: a bare `klt pdk find` can pick another variant).
PDK_FIND=$($KLT pdk find "${PDK_ARGS[@]}" --format json 2>"$KLT_STDERR")
PDK_RC=$?
PDK_ROOT=$(jq -r '.root // empty' <<<"$PDK_FIND" 2>/dev/null)
PDK_JQ_RC=$?
if [[ $PDK_RC -ne 0 || $PDK_JQ_RC -ne 0 || -z "$PDK_ROOT" ]]; then
  replay_klt_stderr
  echo "cannot resolve the SG13G2 PDK root ('$KLT pdk find' exited $PDK_RC)" >&2
  exit 2
fi
export PDK_ROOT PDK

for f in logic_tile_routed.gds logic_tile_routed.routed.v; do
  [[ -f "$TILE_RECORD/$f" ]] || { echo "missing $TILE_RECORD/$f" >&2; exit 2; }
done
TILE_REL="${TILE_RECORD#"$REPO"/}"

ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
REC="$HERE/records/$ID"
BUILD_REL=flow/build/fabric-2x2
B="$REPO/$BUILD_REL"
[[ -e "$REC" ]] && { echo "record $REC exists; records are append-only" >&2; exit 2; }
mkdir -p "$REC"
rm -rf "$B"; mkdir -p "$B"
cd "$REPO" || exit 2

# step <name> <command...>: run, save the stdout envelope + rc, never abort.
step() {
  local name=$1; shift
  echo "== $name"
  "$@" >"$REC/$name.json" 2>"$REC/$name.stderr"; local rc=$?
  echo "$rc" >"$REC/$name.rc"
  [[ -s "$REC/$name.stderr" ]] || rm -f "$REC/$name.stderr"
  echo "   exit $rc"; return $rc
}
rc_of() { cat "$REC/$1.rc" 2>/dev/null || echo null; }

# 1. assemble: $B/fabric_2x2.gds, $B/fabric_2x2.lvs.v, $B/assemble.json (paths
#    repo-relative, so the record does not embed the worktree that produced it)
echo "== assemble"
$KLT_PY "$HERE/assemble.py" --tile-gds "$TILE_REL/logic_tile_routed.gds" --tile-verilog "$TILE_REL/logic_tile_routed.routed.v" \
    --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv \
    --out-dir "$BUILD_REL" >"$REC/assemble.stdout" 2>"$REC/assemble.stderr"
ASSEMBLE_RC=$?
echo "$ASSEMBLE_RC" >"$REC/assemble.rc"
[[ -s "$REC/assemble.stderr" ]] || rm -f "$REC/assemble.stderr"
sed 's/^/   /' "$REC/assemble.stdout"
echo "   exit $ASSEMBLE_RC"
for f in assemble.json fabric_2x2.gds fabric_2x2.lvs.v; do cp "$B/$f" "$REC/$f"; done
GDS="$B/fabric_2x2.gds"
LAYERS=$(jq -c '.fabric.layers' "$REC/assemble.json")
PITCH_X=$(jq -r '.tile.pitch_um.x' "$REC/assemble.json")
PITCH_Y=$(jq -r '.tile.pitch_um.y' "$REC/assemble.json")
TILES=$(jq -r '.fabric.logic_tiles[] | ascii_downcase' "$REC/assemble.json")

# 2. DRC on the assembled fabric
jq --arg g "$GDS" '.file=$g' "$REQ/drc.json" >"$B/drc.json"
step drc $KLT drc "$B/drc.json" --format json

# 3. extract the fabric (std cells abstracted, DEF net names), then 4. LVS
#    against the derived fabric reference
jq --arg g "$GDS" --arg o "$B/fabric_2x2.gate.spice" '.file=$g | .output=$o' "$REQ/extract.json" >"$B/extract.json"
step extract $KLT extract "$B/extract.json" --format json
jq --arg l "$B/fabric_2x2.gate.spice" --arg r "$B/fabric_2x2.lvs.v" \
   '.layout.netlist=$l | .reference.netlist=$r' "$REQ/lvs.json" >"$B/lvs.json"
step lvs $KLT lvs "$B/lvs.json" --format json

# 5. per-copy control: each placed copy extracted on its own and compared with
#    the committed tile netlist, so a fabric-level finding can be told apart
#    from a damaged copy
for t in $TILES; do
  top="logic_tile_routed_$t"
  jq --arg g "$GDS" --arg t "$top" --arg o "$B/tile-$t.gate.spice" '.file=$g | .top=$t | .output=$o' \
     "$REQ/tile-extract.json" >"$B/tile-$t.extract.json"
  step "tile-$t-extract" $KLT extract "$B/tile-$t.extract.json" --format json
  jq --arg l "$B/tile-$t.gate.spice" --arg t "$top" --arg r "$TILE_RECORD/logic_tile_routed.routed.v" \
     '.layout.netlist=$l | .layout.top=$t | .reference.netlist=$r' "$REQ/tile-lvs.json" >"$B/tile-$t.lvs.json"
  step "tile-$t-lvs" $KLT lvs "$B/tile-$t.lvs.json" --format json
done

# 6. klt's own geometric verdict: the assembled stream is invariant under a
#    translation by the tile pitch, on every layer of the stream
step array-check-x $KLT array-check "$BUILD_REL/fabric_2x2.gds" --translate "$PITCH_X,0" --layers "$LAYERS" --top fabric_2x2 --format json
step array-check-y $KLT array-check "$BUILD_REL/fabric_2x2.gds" --translate "0,$PITCH_Y" --layers "$LAYERS" --top fabric_2x2 --format json

# 7. consistency checks on the envelopes just written (cheap mode: re-hash inputs)
EXTRACTS="extract"; LVSES="lvs"
for t in $TILES; do EXTRACTS="$EXTRACTS tile-$t-extract"; LVSES="$LVSES tile-$t-lvs"; done
$KLT drc --check "$REC/drc.json" >"$REC/drc.check.txt" 2>&1; echo "$?" >"$REC/drc.check.rc"
echo "== drc --check: exit $(cat "$REC/drc.check.rc")"
for c in $EXTRACTS; do
  [[ -s "$REC/$c.json" ]] || continue
  $KLT extract --check "$REC/$c.json" >"$REC/$c.check.txt" 2>&1; echo "$?" >"$REC/$c.check.rc"
  echo "== $c --check: exit $(cat "$REC/$c.check.rc")"
done
for c in $LVSES; do
  [[ -s "$REC/$c.json" ]] || continue
  $KLT lvs --check "$REC/$c.json" >"$REC/$c.check.txt" 2>&1; echo "$?" >"$REC/$c.check.rc"
  echo "== $c --check: exit $(cat "$REC/$c.check.rc")"
done

# 8. run summary: the assembled top, input identities, pinned tool versions,
#    commands and every verdict, read from the envelopes themselves (--rawfile:
#    the envelopes are too large for the argument list)
raw() { [[ -s "$1" ]] && printf '%s' "$1" || printf '/dev/null'; }
CONTROLS="[]"
for t in $TILES; do
  CONTROLS=$(jq -c --arg t "$t" --rawfile l "$(raw "$REC/tile-$t-lvs.json")" --rawfile e "$(raw "$REC/tile-$t-extract.json")" \
                        --arg rc "$(rc_of "tile-$t-lvs")" '
    def j: try fromjson catch null;
    . + [{tile: ($t | ascii_upcase), net_count: ($e | j | .net_count),
          lvs: ($l | j | {status, mismatch_count, power_connectivity: .power_connectivity.status}), lvs_rc: ($rc | tonumber)}]' <<<"$CONTROLS")
done
STEPS="assemble drc extract lvs array-check-x array-check-y $(
  for t in $TILES; do printf 'tile-%s-extract tile-%s-lvs ' "$t" "$t"; done)"
jq -n --arg record "$ID" --arg tile_record "$TILE_REL" --argjson controls "$CONTROLS" \
      --rawfile asm "$(raw "$REC/assemble.json")" --rawfile drc "$(raw "$REC/drc.json")" --rawfile ext "$(raw "$REC/extract.json")" \
      --rawfile lvs "$(raw "$REC/lvs.json")" --rawfile ax "$(raw "$REC/array-check-x.json")" --rawfile ay "$(raw "$REC/array-check-y.json")" \
      --argjson rcs "$(for s in $STEPS; do printf '%s=%s\n' "$s" "$(rc_of "$s")"; done |
                      jq -Rn 'reduce inputs as $i ({}; .[$i | split("=")[0]] = ($i | split("=")[1] | tonumber))')" \
      --argjson checks "$(for s in drc $EXTRACTS $LVSES; do printf '%s=%s\n' "$s" "$(rc_of "$s.check")"; done |
                        jq -Rn 'reduce inputs as $i ({}; .[$i | split("=")[0]] = ($i | split("=")[1] | tonumber))')" '
  def j: try fromjson catch null;
  ($asm | j) as $a | ($drc | j) as $d | ($ext | j) as $e | ($lvs | j) as $l | ($ax | j) as $x | ($ay | j) as $y |
  {
    schema_version: 1, record: $record, issue: 189, top: "fabric_2x2",
    inputs: $a.inputs, tile_record: $tile_record,
    tile: ($a.tile | {cell, bbox_um, pitch_um, geometry_sha256}),
    fabric: ($a.fabric | {top, gds_sha256, bbox_um, logic_tiles}),
    reference: ($a.reference | {sha256, top, form, cells_per_tile, cell_count, port_count}),
    tools: {klt: ($d.provenance | {klt_version, klt_git_commit, klayout_version, pdk}),
            assembler: ($a | {klayout_version, python_version})},
    commands: {
      assemble: "KLT_PY layout/fabric-2x2/assemble.py --tile-gds <tile-record>/logic_tile_routed.gds --tile-verilog <tile-record>/logic_tile_routed.routed.v --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv --out-dir flow/build/fabric-2x2",
      drc: "klt drc (layout/fabric-2x2/requests/drc.json: deck sg13g2, top fabric_2x2, engine curated)",
      extract: "klt extract (layout/fabric-2x2/requests/extract.json: --abstract-cells sg13g2_*, --def-net-names)",
      lvs: "klt lvs (layout/fabric-2x2/requests/lvs.json: reference.form gate-level-verilog against the flat fabric reference)",
      tile_control: "klt extract + klt lvs (layout/fabric-2x2/requests/tile-extract.json, tile-lvs.json) per copy, reference = the committed logic_tile_routed.routed.v",
      array_check: "klt array-check --translate <pitch>,0 | 0,<pitch> --layers <every layer in the stream> --top fabric_2x2"
    },
    exit_codes: $rcs,
    check_exit_codes: $checks,
    verdicts: {
      assembly: ($a.check | {status, findings, fabric_links, fabric_links_joined, joins, shared_edges}),
      drc: ($d | {status, violation_count, rules_checked: (.coverage.rules_checked | length), rules_skipped: .coverage.rules_skipped}),
      extract: ($e | {status, net_count, pin_count}),
      lvs: ($l | {status, mismatch_count, error_count, category_counts, counts, power_connectivity: .power_connectivity.status,
                  anchored_pins: ([.mismatches[] | select(.category == "topology.top_level_pins_anchored") | .details.pin_count][0] // 0)}),
      array_check: {x: $x.status, y: $y.status}
    },
    tile_control: $controls
  }' >"$REC/summary.json"
echo "records: $REC"
