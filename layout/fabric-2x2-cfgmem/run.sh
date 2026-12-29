#!/usr/bin/env bash
# Experimental 2x2 fabric of latch-configured LOGIC4 tiles (issue #248):
# assemble four copies of the routed logic_tile_cfg_latch by abutment
# (assemble.py), then klt drc / extract / lvs / erc on the assembled stream with
# the requests of layout/fabric-2x2/requests/ (same top, same supply labels),
# and planted-fault controls (controls.py). No synthesis, no
# place-and-route, no STA. Single local klt runs only.
#
# Usage: layout/fabric-2x2-cfgmem/run.sh [--tile-record DIR]
# Env: KLT=<klt command> (default klt), KLT_PY=<python with the pinned klayout>,
#      RECORD_ID=<id> to override.
# Records: layout/fabric-2x2-cfgmem/records/<id>/ (append-only).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
KLT=${KLT:-klt}
TILE_REL=layout/tile-cfgmem/records/20261228-303a5aa
if [[ "${1:-}" == "--tile-record" ]]; then TILE_REL=${2:?--tile-record needs a directory}; fi
[[ -f "$TILE_REL/logic_tile_cfg_latch.gds" ]] || { echo "no logic_tile_cfg_latch.gds in $TILE_REL" >&2; exit 2; }
REQ=layout/fabric-2x2/requests
PDK=ihp-sg13g2
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
klt_engine_gate "layout/fabric-2x2-cfgmem/run.sh"
KLT_PY=${KLT_PY:-uvx --from klayout=="$EXPECTED_KLAYOUT" python}
[[ "$($KLT_PY -c 'import klayout; print(klayout.__version__)')" == "$EXPECTED_KLAYOUT" ]] \
  || { echo "KLT_PY is not klayout $EXPECTED_KLAYOUT" >&2; exit 2; }
PDK_ROOT=$($KLT pdk find --pdk "$PDK" --format json | jq -r '.root // empty')
[[ -n "$PDK_ROOT" ]] || { echo "cannot resolve the SG13G2 PDK root" >&2; exit 2; }
export PDK_ROOT PDK

ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git rev-parse --short HEAD)}"
REC="layout/fabric-2x2-cfgmem/records/$ID"
[[ -e "$REC" ]] && { echo "record $REC exists; records are append-only" >&2; exit 2; }
mkdir -p "$(dirname "$REC")" || exit 1
mkdir "$REC" || exit 1
# Scratch is new for each run and only it is removed: no input, earlier output
# or concurrent run can be in it. (The gate's EXIT trap is kept.)
mkdir -p flow/build || exit 1
B="$(mktemp -d flow/build/fabric-2x2-cfgmem.XXXXXX)" || exit 1
trap 'rm -rf "$B"; rm -f "$KLT_STDERR"' EXIT
FAILED=0

# step <name> <expected rc> <command...>: keep stdout, stderr and rc.
step() {
  local name=$1 want=$2; shift 2
  "$@" >"$REC/$name.json" 2>"$REC/$name.stderr"; local rc=$?
  echo "$rc" >"$REC/$name.rc"
  [[ -s "$REC/$name.stderr" ]] || rm -f "$REC/$name.stderr"
  echo "== $name: exit $rc (expected $want)"
  [[ $rc == "$want" ]] || FAILED=1
}
# text <name> <expected rc> <command...>: the same for a text log.
text() {
  local name=$1 want=$2; shift 2
  "$@" >"$REC/$name.txt" 2>&1; local rc=$?
  echo "$rc" >"$REC/$name.rc"
  echo "== $name: exit $rc (expected $want)"
  [[ $rc == "$want" ]] || FAILED=1
}
ASM="layout/fabric-2x2-cfgmem/assemble.py"
text check-tiles 0 $KLT_PY $ASM --record "$TILE_REL" --out-dir "$B" --check-tiles
text assemble 0 $KLT_PY $ASM --record "$TILE_REL" --out-dir "$B"
text self-test 0 $KLT_PY $ASM --record "$TILE_REL" --self-test
for f in assemble.json fabric_2x2.gds fabric_2x2.lvs.v; do cp "$B/$f" "$REC/$f" || exit 1; done

GDS="$PWD/$REC/fabric_2x2.gds"
jq --arg g "$GDS" '.file=$g' $REQ/drc.json >"$B/drc.json"
step drc 0 $KLT drc "$B/drc.json" --format json
jq --arg g "$GDS" --arg o "$PWD/$REC/fabric_2x2.gate.spice" '.file=$g | .output=$o' $REQ/extract.json >"$B/extract.json"
step extract 0 $KLT extract "$B/extract.json" --format json
jq --arg l "$PWD/$REC/fabric_2x2.gate.spice" --arg r "$PWD/$REC/fabric_2x2.lvs.v" \
   '.layout.netlist=$l | .reference.netlist=$r' $REQ/lvs.json >"$B/lvs.json"
LATCH_CHECK="$HERE/check-latches.py"
step latch-pins 0 python3 "$LATCH_CHECK" "$REC/fabric_2x2.gate.spice" "$REC/fabric_2x2.lvs.v"
step lvs 0 $KLT lvs "$B/lvs.json" --format json
step erc 0 $KLT erc "$REC/fabric_2x2.gds" $REQ/erc-spec.json --top fabric_2x2 --deck sg13g2 --pdk "$PDK" --format json
jq --slurpfile asm "$REC/assemble.json" -f layout/fabric-2x2/erc-links.jq "$REC/erc.json" >"$REC/erc-links.json" || FAILED=1
for c in drc extract lvs erc; do text "$c.check" 0 $KLT $c --check "$REC/$c.json"; done

# Each planted fault must produce exit 3 and its specific diagnostic.
# Scratch layouts and the extra extraction stay in $B.
text control-drc-plant 0 $KLT_PY $HERE/controls.py drc "$REC/fabric_2x2.gds" "$B/planted.gds"
jq --arg g "$PWD/$B/planted.gds" '.file=$g' $REQ/drc.json >"$B/drc-control.json"
step control-drc 3 $KLT drc "$B/drc-control.json" --format json
text control-lvs-plant 0 $KLT_PY $HERE/controls.py lvs "$REC/fabric_2x2.lvs.v" "$B/swapped.lvs.v"
jq --arg r "$PWD/$B/swapped.lvs.v" '.reference.netlist=$r' "$B/lvs.json" >"$B/lvs-control.json"
step control-lvs 3 $KLT lvs "$B/lvs-control.json" --format json
text control-supply-plant 0 $KLT_PY $HERE/controls.py supply "$REC/fabric_2x2.gds" "$B/split.gds" "$REC/assemble.json"
step control-supply 3 $KLT erc "$B/split.gds" $REQ/erc-spec.json --top fabric_2x2 --deck sg13g2 --pdk "$PDK" --format json
# Re-extract the lane-permuted layout; the simulated reference is unchanged.
text control-lanes-plant 0 $KLT_PY "$HERE/controls.py" lanes "$GDS" "$B/swapped-lanes.gds"
jq --arg g "$PWD/$B/swapped-lanes.gds" --arg o "$PWD/$B/swapped-lanes.spice" \
   '.file=$g | .output=$o' "$B/extract.json" >"$B/extract-lanes.json"
extract_lanes() {
  $KLT extract "$B/extract-lanes.json" --format json >"$B/extracted-lanes.json" &&
    jq -e '{status, netlist_sha256, input: .provenance.input}' "$B/extracted-lanes.json"
}
step control-lanes-extract 0 extract_lanes
step control-lanes 3 python3 "$LATCH_CHECK" "$B/swapped-lanes.spice" "$REC/fabric_2x2.lvs.v"

for control in drc lvs supply lanes; do
  text "control-$control.check" 0 jq -es --arg control "$control" -f "$HERE/check-control.jq" "$REC/control-$control.json"
done
# the control's envelope lists every gate (~23 MB): keep its findings only
jq '{status, erc_status, erc_finding_count, erc_findings, provenance}' "$REC/control-supply.json" >"$B/control-supply.json" \
  && cp "$B/control-supply.json" "$REC/control-supply.json" || FAILED=1

jq -n --arg record "$ID" --arg tile "$TILE_REL" \
  --slurpfile a "$REC/assemble.json" --slurpfile d "$REC/drc.json" --slurpfile l "$REC/lvs.json" \
  --slurpfile e "$REC/erc-links.json" --slurpfile cd "$REC/control-drc.json" --slurpfile cl "$REC/control-lvs.json" \
  --slurpfile cs "$REC/control-supply.json" --slurpfile pins "$REC/latch-pins.json" --slurpfile lanes "$REC/control-lanes.json" \
  --argjson rcs "$(cd "$REC" && for f in *.rc; do printf '%s=%s\n' "${f%.rc}" "$(cat "$f")"; done |
                   jq -Rn 'reduce inputs as $i ({}; ($i | split("=")) as $kv | .[$kv[0]] = ($kv[1] | tonumber))')" '
  $a[0] as $a | $d[0] as $d | $l[0] as $l | {
    record: $record, issue: 248, tile_record: $tile, top: "fabric_2x2",
    tile: $a.tile, fabric: $a.fabric, reference: $a.reference,
    tools: ($d.provenance | {klt_version, klt_git_commit, klayout_version, pdk}),
    exit_codes: $rcs,
    verdicts: {
      latch_pins: $pins[0],
      assembly: ($a.check | {status, findings, links, nets, unused_strobe_lanes, clocks,
                             supply_connectivity: .supply.connectivity, supply_shorts: .supply.shorts}),
      drc: ($d | {status, violation_count, rules_skipped: .coverage.rules_skipped}),
      lvs: ($l | {status, mismatch_count, error_count, category_counts, power_connectivity: .power_connectivity.status}),
      erc: ($e[0] | del(.links))
    },
    controls: {
      frame_lanes: ($lanes[0] | {status, latches, mismatched_pins: (.mismatches | length)}),
      drc: ($cd[0] | {status, violation_count, rules: ([.violations[]?.rule] | unique)}),
      lvs: ($cl[0] | {status, error_count, category_counts}),
      supply: ($cs[0] | {status, erc_status, erc_finding_count, findings: ([.erc_findings[]? | {rule, net, other_net}])})
    }
  }' >"$REC/summary.json" || FAILED=1
echo "record: $REC (failed=$FAILED)"
exit $FAILED
