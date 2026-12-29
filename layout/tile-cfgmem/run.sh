#!/usr/bin/env bash
# Physical trial of the experimental tile with in-tile configuration storage
# (issue #239): synthesize / place-and-route / DRC / LVS / ERC of
# rtl/experimental/logic_tile_cfg_latch.v on IHP SG13G2 through the shared
# runner flow/klt-flow.sh, with the tile flow's request forms, and since issue
# #249 SPEF extraction and STA at the three claim corners with the frame
# strobes declared as clocks (timing.md, sta-request.py), followed by the runs
# of sta-extra.sh. Single local klt runs only.
#
# The sources come from two directories -- the stamped tile RTL under
# rtl/common/rtl/ and the experimental wrapper under rtl/experimental/ -- and
# flow/klt-flow.sh copies its sources from one, so they are staged first into
# flow/build/tile-cfgmem-src/ (scratch) and the runner reads them from there.
# The record keeps sources.sha256 of the staged copies, which are the
# committed files' hashes, and a copy of the request as run.
#
# Usage: layout/tile-cfgmem/run.sh [--pdk-root DIR]
# Env: KLT=<klt command> (default klt), RECORD_ID=<id> to override.
# Records: layout/tile-cfgmem/records/<id>/ (see flow/klt-flow.sh): one
# envelope per step, the routed stream logic_tile_cfg_latch.gds, the as-built
# and synthesized netlists, the extracted gate-level netlist, the sta*.json
# envelopes with their scripts and timing.txt; append-only.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
# One run per worktree: the staging and scratch directories are fixed.
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"
scratch_lock flow/build/tile-cfgmem.lock || exit 1
python3 "$HERE/pin-plan.py" --check || exit 2
python3 "$HERE/sta-request.py" --check || exit 2
export RECORD_ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
[[ -e "$HERE/records/$RECORD_ID" ]] && { echo "record $HERE/records/$RECORD_ID exists; records are append-only" >&2; exit 2; }

STAMPED="lut4_slice.v logic_tile_switch_matrix.v logic_tile_routed.v"
SOURCES="$STAMPED logic_tile_cfg_latch.v"
STAGE="flow/build/tile-cfgmem-src"
rm -rf "$STAGE" && mkdir -p "$STAGE" || exit 2
for s in $STAMPED; do cp "$REPO/rtl/common/rtl/$s" "$STAGE/" || exit 2; done
cp "$REPO/rtl/experimental/logic_tile_cfg_latch.v" "$STAGE/" || exit 2

printf -v WRAPPER '%q ' layout/tile-cfgmem/run.sh "$@"
FLOW_TOP=logic_tile_cfg_latch FLOW_BUILD=tile-cfgmem FLOW_STA=1 FLOW_SPEF=1 \
   FLOW_SRC_DIR="$REPO/$STAGE" FLOW_SOURCES="$SOURCES" \
   FLOW_REQ_DIR="$HERE/requests" FLOW_REC_DIR="$HERE" FLOW_WRAPPER="${WRAPPER% }" \
   "$REPO/flow/klt-flow.sh" "$@"
RC=$?

REC="$HERE/records/$RECORD_ID"
if [[ -d "$REC" ]]; then
    (cd "$REPO" && sha256sum rtl/common/rtl/lut4_slice.v rtl/common/rtl/logic_tile_switch_matrix.v \
        rtl/common/rtl/logic_tile_routed.v rtl/experimental/logic_tile_cfg_latch.v) \
        > "$REC/sources.sha256" || RC=1
    cp "$HERE/requests/synthesize.json" "$REC/synthesize.request.json" || RC=1
    [[ -s flow/build/tile-cfgmem/place-and-route.json ]] && \
        cp flow/build/tile-cfgmem/place-and-route.json "$REC/place-and-route.request.json" || RC=1
    # shellcheck source=layout/tile-cfgmem/sta-extra.sh
    source "$HERE/sta-extra.sh"
    sta_extra "$@" || RC=1
fi
exit "$RC"
