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
# rtl/common/rtl/ and the experimental wrapper under rtl/experimental/ -- so
# flow/klt-flow.sh gets the repo root as its source directory and repo-relative
# paths as its sources; it copies each by basename beside the request, which
# lists the basenames. The record keeps sources.sha256 of the same paths and a
# copy of the request as run.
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
# One run per worktree: the scratch directories are fixed.
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"
scratch_lock flow/build/tile-cfgmem.lock || exit 1
python3 "$HERE/pin-plan.py" --check || exit 2
python3 "$HERE/sta-request.py" --check || exit 2
export RECORD_ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
[[ -e "$HERE/records/$RECORD_ID" ]] && { echo "record $HERE/records/$RECORD_ID exists; records are append-only" >&2; exit 2; }

# Repo-relative, in the order of requests/synthesize.json.
SOURCES=(
    rtl/common/rtl/lut4_slice.v
    rtl/common/rtl/logic_tile_switch_matrix.v
    rtl/common/rtl/logic_tile_routed.v
    rtl/experimental/logic_tile_cfg_latch.v
)
# Checked here because the runner creates the record before it copies them.
for s in "${SOURCES[@]}"; do
    [[ -f "$s" && -r "$s" ]] || { echo "RTL source $s is missing or unreadable" >&2; exit 2; }
done

printf -v WRAPPER '%q ' layout/tile-cfgmem/run.sh "$@"
FLOW_TOP=logic_tile_cfg_latch FLOW_BUILD=tile-cfgmem FLOW_STA=1 FLOW_SPEF=1 \
   FLOW_SRC_DIR="$REPO" FLOW_SOURCES="${SOURCES[*]}" \
   FLOW_REQ_DIR="$HERE/requests" FLOW_REC_DIR="$HERE" FLOW_WRAPPER="${WRAPPER% }" \
   "$REPO/flow/klt-flow.sh" "$@"
RC=$?

REC="$HERE/records/$RECORD_ID"
if [[ -d "$REC" ]]; then
    sha256sum "${SOURCES[@]}" > "$REC/sources.sha256" || RC=1
    cp "$HERE/requests/synthesize.json" "$REC/synthesize.request.json" || RC=1
    [[ -s flow/build/tile-cfgmem/place-and-route.json ]] && \
        cp flow/build/tile-cfgmem/place-and-route.json "$REC/place-and-route.request.json" || RC=1
    # shellcheck source=layout/tile-cfgmem/sta-extra.sh
    source "$HERE/sta-extra.sh"
    sta_extra "$@" || RC=1
fi
exit "$RC"
