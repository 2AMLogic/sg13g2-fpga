#!/usr/bin/env bash
# 2x2 LOGIC4 fabric layout: assemble the four position-specific tiles
# (layout/fabric-2x2/assemble.py: one tile per LOGIC4 coordinate, each bringing
# VDD and VSS to its shared die edges, so the abutment joins them with no
# stitch), then klt drc / extract / lvs / erc on the assembled stream and, per copy,
# an LVS control of that copy on its own against its committed tile netlist
# (issue #189; abutment interface ADR-0006, #190).
# No synthesis and no place-and-route: each tile is the committed record's
# routed GDS, laid out once at its own coordinate on the tile pitch.
#
# Usage: layout/fabric-2x2/run.sh [--tile-record DIR]
#   --tile-record  the layout/records/<id>/ holding one subdirectory per LOGIC4
#                  coordinate (x1y1 x1y2 x2y1 x2y2), each with logic_tile_routed.gds
#                  and logic_tile_routed.routed.v -- what `layout/run.sh --all`
#                  writes (default: layout/records/20261224-83b43eb, the tiles
#                  whose PDN reaches the die boundary)
# Env: KLT=<klt command> (default: klt), KLT_PY=<python with the pinned klayout>
#      (default: uvx --from klayout==<pin> python), RECORD_ID=<id> to override.
# Records: layout/fabric-2x2/records/<id>/ (append-only, never overwritten).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
KLT=${KLT:-klt}
TILE_RECORD="$REPO/layout/records/20261224-83b43eb"
if [[ "${1:-}" == "--tile-record" ]]; then
  [[ -n "${2:-}" ]] || { echo "--tile-record needs a directory" >&2; exit 2; }
  TILE_RECORD="$2"
fi
# Resolve once, before any cd: klt resolves a request's relative reference
# netlist against the request's own directory (flow/build/fabric-2x2/), so the
# per-copy LVS requests must carry absolute paths. The repo-relative form is
# kept for provenance (TILE_REL below).
[[ -d "$TILE_RECORD" ]] || { echo "tile record $TILE_RECORD is not a directory" >&2; exit 2; }
TILE_RECORD="$(cd "$TILE_RECORD" && pwd)"
REQ="$HERE/requests"
PDK=ihp-sg13g2
PDK_ARGS=(--pdk "$PDK")
POSITIONS="x1y1 x2y1 x1y2 x2y2"

# Engine-version gate (flow/klt-engine-gate.sh, issue #130): the selected KLT's and the
# assembler's resolved KLayout engine must both be the flow/toolchain.json pin
# before PDK discovery or any record/build write. The klt probe runs first
# through the gate the tile and smoke runners use; a failing probe stops the
# run here with the probe's own stderr replayed. Only a passing klt probe is
# followed by the Python-binding check.
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
klt_engine_gate "layout/fabric-2x2/run.sh"
KLT_PY=${KLT_PY:-uvx --from klayout=="$EXPECTED_KLAYOUT" python}
PY_KLAYOUT=$($KLT_PY -c 'import klayout; print(klayout.__version__)' 2>"$KLT_STDERR")
PY_RC=$?
if [[ $PY_RC -ne 0 || "$PY_KLAYOUT" != "$EXPECTED_KLAYOUT" ]]; then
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

TILE_ARGS=()
for t in $POSITIONS; do
  for f in logic_tile_routed.gds logic_tile_routed.routed.v; do
    [[ -f "$TILE_RECORD/$t/$f" ]] || { echo "missing $TILE_RECORD/$t/$f (one subdirectory per LOGIC4 coordinate, as layout/run.sh --all writes)" >&2; exit 2; }
  done
done
TILE_REL="${TILE_RECORD#"$REPO"/}"
# the assembler's inputs go into the record: name them repo-relative so the
# record does not embed the worktree that produced it
TILE_ARGS=()
for t in $POSITIONS; do TILE_ARGS+=(--tile-record "$t=$TILE_REL/$t"); done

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

# 0. the standalone tiles: VDD and VSS reach each shared die edge of every
#    tile, and facing tiles agree in layer and position (no assembly)
echo "== check-tiles"
$KLT_PY "$HERE/assemble.py" "${TILE_ARGS[@]}" \
    --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv \
    --check-tiles --out-dir "$REC" >"$REC/check-tiles.stdout" 2>"$REC/check-tiles.stderr"
CHECK_TILES_RC=$?
echo "$CHECK_TILES_RC" >"$REC/check-tiles.rc"
[[ -s "$REC/check-tiles.stderr" ]] || rm -f "$REC/check-tiles.stderr"
sed 's/^/   /' "$REC/check-tiles.stdout"
echo "   exit $CHECK_TILES_RC"

# 1. assemble: $B/fabric_2x2.gds, $B/fabric_2x2.lvs.v, $B/assemble.json (paths
#    repo-relative, so the record does not embed the worktree that produced it)
echo "== assemble"
$KLT_PY "$HERE/assemble.py" "${TILE_ARGS[@]}" \
    --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv \
    --out-dir "$BUILD_REL" >"$REC/assemble.stdout" 2>"$REC/assemble.stderr"
ASSEMBLE_RC=$?
echo "$ASSEMBLE_RC" >"$REC/assemble.rc"
[[ -s "$REC/assemble.stderr" ]] || rm -f "$REC/assemble.stderr"
sed 's/^/   /' "$REC/assemble.stdout"
echo "   exit $ASSEMBLE_RC"
for f in assemble.json fabric_2x2.gds fabric_2x2.lvs.v; do cp "$B/$f" "$REC/$f"; done
# Every later step reads the record's copies of the stream and the netlists
# it writes, for the reason flow/klt-flow.sh gives: klt names no path for an
# input the repository excludes, and `--check` must re-hash what an envelope names.
GDS="$REC/fabric_2x2.gds"
TILES=$(jq -r '.fabric.logic_tiles[] | ascii_downcase' "$REC/assemble.json")

# 2. DRC on the assembled fabric
jq --arg g "$GDS" '.file=$g' "$REQ/drc.json" >"$B/drc.json"
step drc $KLT drc "$B/drc.json" --format json

# 3. extract the fabric (std cells abstracted, DEF net names), then 4. LVS
#    against the derived fabric reference
jq --arg g "$GDS" --arg o "$REC/fabric_2x2.gate.spice" '.file=$g | .output=$o' "$REQ/extract.json" >"$B/extract.json"
step extract $KLT extract "$B/extract.json" --format json
jq --arg l "$REC/fabric_2x2.gate.spice" --arg r "$REC/fabric_2x2.lvs.v" \
   '.layout.netlist=$l | .reference.netlist=$r' "$REQ/lvs.json" >"$B/lvs.json"
step lvs $KLT lvs "$B/lvs.json" --format json

# 4b. ERC on the assembled fabric: antenna on every gate (the inter-tile nets
#     included) and one net per supply across the four tiles (issue #220). The
#     spec declares each tile's prefixed supply label and ties them with
#     same_net_as, so a broken join is erc.expected_short_missing. The spec is
#     named repo-relative so `klt erc --check` re-reads it from a clean
#     checkout. erc-links.json reduces the envelope to the per-supply and
#     per-inter-tile-link results (erc-links.jq).
step erc $KLT erc "$GDS" "${REQ#"$REPO"/}/erc-spec.json" --top fabric_2x2 --deck sg13g2 --pdk "$PDK" --format json
jq --slurpfile asm "$REC/assemble.json" -f "$HERE/erc-links.jq" "$REC/erc.json" >"$REC/erc-links.json"
ERC_LINKS_RC=$?
[[ -s "$REC/erc-links.json" ]] || ERC_LINKS_RC=1

# 5. per-copy control: each placed copy extracted on its own and compared with
#    its own committed tile netlist, so a fabric-level finding can be told
#    apart from a damaged copy
for t in $TILES; do
  top="logic_tile_routed_$t"
  jq --arg g "$GDS" --arg t "$top" --arg o "$REC/tile-$t.gate.spice" '.file=$g | .top=$t | .output=$o' \
     "$REQ/tile-extract.json" >"$B/tile-$t.extract.json"
  step "tile-$t-extract" $KLT extract "$B/tile-$t.extract.json" --format json
  jq --arg l "$REC/tile-$t.gate.spice" --arg t "$top" --arg r "$TILE_RECORD/$t/logic_tile_routed.routed.v" \
     '.layout.netlist=$l | .layout.top=$t | .reference.netlist=$r' "$REQ/tile-lvs.json" >"$B/tile-$t.lvs.json"
  step "tile-$t-lvs" $KLT lvs "$B/tile-$t.lvs.json" --format json
done

# 6. consistency checks on the envelopes just written (cheap mode: re-hash inputs)
EXTRACTS="extract"; LVSES="lvs"
for t in $TILES; do EXTRACTS="$EXTRACTS tile-$t-extract"; LVSES="$LVSES tile-$t-lvs"; done
$KLT drc --check "$REC/drc.json" >"$REC/drc.check.txt" 2>&1; echo "$?" >"$REC/drc.check.rc"
echo "== drc --check: exit $(cat "$REC/drc.check.rc")"
if [[ -s "$REC/erc.json" ]]; then
  $KLT erc --check "$REC/erc.json" >"$REC/erc.check.txt" 2>&1; echo "$?" >"$REC/erc.check.rc"
else
  echo skipped >"$REC/erc.check.rc"
fi
echo "== erc --check: exit $(cat "$REC/erc.check.rc")"
for c in $EXTRACTS; do
  [[ -s "$REC/$c.json" ]] || { echo skipped >"$REC/$c.check.rc"; echo "== $c --check: skipped (no envelope)"; continue; }
  $KLT extract --check "$REC/$c.json" >"$REC/$c.check.txt" 2>&1; echo "$?" >"$REC/$c.check.rc"
  echo "== $c --check: exit $(cat "$REC/$c.check.rc")"
done
for c in $LVSES; do
  [[ -s "$REC/$c.json" ]] || { echo skipped >"$REC/$c.check.rc"; echo "== $c --check: skipped (no envelope)"; continue; }
  $KLT lvs --check "$REC/$c.json" >"$REC/$c.check.txt" 2>&1; echo "$?" >"$REC/$c.check.rc"
  echo "== $c --check: exit $(cat "$REC/$c.check.rc")"
done

# 7. run summary: the assembled top, input identities, pinned tool versions,
#    commands and every verdict, read from the envelopes themselves (--rawfile:
#    the envelopes are too large for the argument list)
raw() { [[ -s "$1" ]] && printf '%s' "$1" || printf '/dev/null'; }
CONTROLS="[]"
for t in $TILES; do
  CONTROLS=$(jq -c --arg t "$t" --rawfile l "$(raw "$REC/tile-$t-lvs.json")" --rawfile e "$(raw "$REC/tile-$t-extract.json")" \
                        --arg rc "$(rc_of "tile-$t-lvs")" '
    def j: try fromjson catch null;
    . + [{tile: ($t | ascii_upcase), net_count: ($e | j | .net_count),
          lvs: ($l | j | {status, mismatch_count, power_connectivity: .power_connectivity.status}), lvs_rc: ($rc | tonumber? // null)}]' <<<"$CONTROLS")
done
STEPS="assemble drc extract lvs erc $(
  for t in $TILES; do printf 'tile-%s-extract tile-%s-lvs ' "$t" "$t"; done)"
jq -n --arg record "$ID" --arg tile_record "$TILE_REL" --argjson controls "$CONTROLS" \
       --rawfile tiles "$(raw "$REC/tiles.json")" \
        --rawfile asm "$(raw "$REC/assemble.json")" --rawfile drc "$(raw "$REC/drc.json")" --rawfile ext "$(raw "$REC/extract.json")" \
       --rawfile lvs "$(raw "$REC/lvs.json")" --rawfile erc "$(raw "$REC/erc-links.json")" \
       --argjson rcs "$(for s in $STEPS; do printf '%s=%s\n' "$s" "$(rc_of "$s")"; done |
                       jq -Rn 'reduce inputs as $i ({}; ($i | split("=")) as $kv | .[$kv[0]] = ($kv[1] | tonumber? // (if . == "null" then null else . end)))')" \
       --argjson checks "$(for s in drc erc $EXTRACTS $LVSES; do printf '%s=%s\n' "$s" "$(rc_of "$s.check")"; done |
                         jq -Rn 'reduce inputs as $i ({}; ($i | split("=")) as $kv | .[$kv[0]] = ($kv[1] | tonumber? // (if . == "null" then null else . end)))')" '
  def j: try fromjson catch null;
  ($asm | j) as $a | ($drc | j) as $d | ($ext | j) as $e | ($lvs | j) as $l |
  {
    schema_version: 4, record: $record, issue: 190, top: "fabric_2x2",
    inputs: $a.inputs, tile_record: $tile_record,
    tiles: ($a.tiles | to_entries | map({key: .key, value: (.value | {cell, geometry_sha256, netlist_sha256, pin_labels})}) | from_entries),
    pitch_um: $a.pitch_um,
    standalone_tiles: ((if $tiles == "/dev/null" then null else ($tiles | j | .check) end) // null),
    fabric: ($a.fabric | {top, gds_sha256, bbox_um, logic_tiles}),
    reference: ($a.reference | {sha256, top, form, cells_per_tile, cell_count, port_count}),
    tools: {klt: ($d.provenance | {klt_version, klt_git_commit, klayout_version, pdk}),
            assembler: ($a | {klayout_version, python_version})},
    commands: {
      check_tiles: "KLT_PY layout/fabric-2x2/assemble.py --tile-record <pos>=<tile-record>/<pos> (x4) --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv --check-tiles (standalone tiles: every supply reaches each shared die edge; facing straps agree)",
      assemble: "KLT_PY layout/fabric-2x2/assemble.py --tile-record <pos>=<tile-record>/<pos> (x4) --fabric-csv rtl/fabric-2x2/fabric.csv --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv --out-dir flow/build/fabric-2x2 (no stitch: the tile straps reach their die bounds)",
      drc: "klt drc (layout/fabric-2x2/requests/drc.json: deck sg13g2, top fabric_2x2, engine curated)",
      extract: "klt extract (layout/fabric-2x2/requests/extract.json: --abstract-cells sg13g2_*, --def-net-names)",
      lvs: "klt lvs (layout/fabric-2x2/requests/lvs.json: reference.form gate-level-verilog against the flat fabric reference)",
      erc: "klt erc (layout/fabric-2x2/requests/erc-spec.json: deck sg13g2, pdk ihp-sg13g2, top fabric_2x2), reduced by layout/fabric-2x2/erc-links.jq to erc-links.json",
      tile_control: "klt extract + klt lvs (layout/fabric-2x2/requests/tile-extract.json, tile-lvs.json) per copy, reference = the committed logic_tile_routed.routed.v of that position"
    },
    exit_codes: $rcs,
    check_exit_codes: $checks,
    verdicts: {
      assembly: ($a.check | {status, findings, fabric_links, fabric_links_joined, joins, shared_edges,
                             supply: {connectivity: .supply.connectivity, shorts: .supply.shorts,
                                      edges: [.supply.shared_edges[] | {between, joined, contacts: ([.contacts[].net] | unique)}]}}),
      drc: ($d | {status, violation_count, rules_checked: (.coverage.rules_checked | length), rules_skipped: .coverage.rules_skipped}),
      extract: ($e | {status, net_count, pin_count}),
      lvs: ($l | {status, mismatch_count, error_count, category_counts, counts, power_connectivity: .power_connectivity.status,
                  anchored_pins: ([.mismatches[] | select(.category == "topology.top_level_pins_anchored") | .details.pin_count][0] // 0)}),
      erc: ($erc | j | if . == null then null else del(.links) + {links: (.links | length)} end),
    },
    tile_control: $controls
  }' >"$REC/summary.json"
SUMMARY_RC=$?
echo "records: $REC"

# 8. exit status: a required command, the standalone tile check, a consistency
#    check (or a check skipped because its envelope is missing) or the summary
#    writer that did not succeed is a failure the caller must see; the step
#    diagnostics stay in $REC.
FAILED=0
if [[ $SUMMARY_RC -ne 0 || ! -s "$REC/summary.json" ]]; then
  echo "summary writer failed (exit $SUMMARY_RC) or wrote nothing: $REC/summary.json" >&2; FAILED=1
fi
[[ $ERC_LINKS_RC -eq 0 ]] || { echo "erc-links reduction failed (exit $ERC_LINKS_RC): $REC/erc-links.json" >&2; FAILED=1; }
[[ "$CHECK_TILES_RC" == 0 ]] || { echo "check-tiles: exit $CHECK_TILES_RC (see $REC/check-tiles.stdout)" >&2; FAILED=1; }
for s in $STEPS; do
  [[ "$(rc_of "$s")" == 0 ]] || { echo "step $s: exit $(rc_of "$s") (see $REC/$s.stderr)" >&2; FAILED=1; }
done
for s in drc erc $EXTRACTS $LVSES; do
  [[ "$(rc_of "$s.check")" == 0 ]] || { echo "check $s: $(rc_of "$s.check")" >&2; FAILED=1; }
done
exit $FAILED
