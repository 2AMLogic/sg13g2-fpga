#!/usr/bin/env bash
# Synthesize / place-and-route / DRC / LVS / ERC of the stamped tile
# (rtl/common/rtl/logic_tile_routed.v) on IHP SG13G2 (issue #9), laid out for
# one abutment position of the 2x2 fabric (issue #190, ADR-0006). Runs the
# shared runner flow/klt-flow.sh.
# Timing (issue #10): klt extract --parasitics -> SPEF, then one klt sta request
# over the routed DEF at the corners in layout/requests/sta*.json (period and
# constraints: layout/timing-period.md). Single local klt runs only.
#
# The tile is position-specific: its clk and cfg[*] ports sit on the two edges
# that face out of the fabric from that corner, so a tile for X1Y1 is not a
# tile for X2Y1. The pin plan is layout/pin-plan.py; each position's request
# is layout/requests/positions/<position>/place-and-route.json.
#
# Usage: layout/run.sh --position {x1y1,x1y2,x2y1,x2y2} [--all | --pdk-root DIR]
#   --position    the LOGIC4 coordinate of the 2x2 grid this tile is laid out for
#   --all         run the four positions in sequence under one record id
#                 (stops after the first failed position's record is written)
# Env: KLT=<klt command> (default: klt), RECORD_ID=<id> to override.
# Records: layout/records/<id>/<position>/ (see flow/klt-flow.sh); one id holds
# the four positions when they are run with one RECORD_ID.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
POSITIONS="x1y1 x2y1 x1y2 x2y2"
POSITION=()
ALL=0
ARGS=()
printf -v WRAPPER '%q ' layout/run.sh "$@"
while [[ $# -gt 0 ]]; do
  case "$1" in
    --position) POSITION=("$2"); shift 2 ;;
    --all) ALL=1; shift ;;
    *) ARGS+=("$1"); shift ;;
  esac
done
if [[ $ALL -eq 1 ]]; then
  POSITION=($POSITIONS)
elif [[ ${#POSITION[@]} -ne 1 ]]; then
  echo "usage: layout/run.sh --position {x1y1,x1y2,x2y1,x2y2} [--all | --pdk-root DIR]" >&2
  exit 2
fi
ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
for pos in "${POSITION[@]}"; do
  case " $POSITIONS " in *" $pos "*) ;; *) echo "unknown position '$pos' (one of: $POSITIONS)" >&2; exit 2 ;; esac
  REQ="$HERE/requests/positions/$pos/place-and-route.json"
  [[ -f "$REQ" ]] || { echo "missing $REQ (layout/pin-plan.py --emit writes it)" >&2; exit 2; }
  echo "=== $pos"
  FLOW_TOP=logic_tile_routed FLOW_BUILD=tile \
     FLOW_STA=1 FLOW_SPEF=1 FLOW_STA_REQS="sta sta-info" \
     FLOW_SOURCES="lut4_slice.v logic_tile_switch_matrix.v logic_tile_routed.v" \
     FLOW_REQ_DIR="$HERE/requests" FLOW_REC_DIR="$HERE" FLOW_SRC_DIR="$REPO/rtl/common/rtl" \
     FLOW_PNR_REQ="positions/$pos/place-and-route.json" FLOW_RECORD_SUBDIR="$pos" RECORD_ID="$ID" \
     FLOW_WRAPPER="${WRAPPER% }" \
     "$REPO/flow/klt-flow.sh" ${ARGS[@]+"${ARGS[@]}"} || exit $?
done
