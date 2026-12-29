#!/usr/bin/env bash
# Synthesize / place-and-route / DRC / LVS / ERC / STA of the configuration
# loader cfg_loader (rtl/fabric-2x2/{logic4_cfg_regs,cfg_loader}.v) on IHP
# SG13G2 as one macro (issue #234). Runs the shared runner flow/klt-flow.sh
# with the tile flow's request form and power settings: the pin plan is
# layout/loader/pin-plan.py (the source of requests/place-and-route.json),
# the STA request is the tile's three claim corners at 20 ns over the routed
# DEF with extracted wires (layout/timing-period.md), the ERC spec is the
# tile's. Single local klt runs only.
#
# Usage: layout/loader/run.sh [--pdk-root DIR]
# Env: KLT=<klt command> (default klt), RECORD_ID=<id> to override,
# LOADER_ECO=0 for the seed-1 layout with no post-route ECO (default 1:
# seed 3 plus requests/eco.json).
# Records: layout/loader/records/<id>/ (see flow/klt-flow.sh): one envelope
# per step, the routed stream cfg_loader.gds, the as-built netlist
# cfg_loader.routed.v, the synthesized netlist, the extracted gate-level
# netlist, the STA scripts, sta-classes.json (the STA split by path class,
# layout/loader/sta-classes.py) and pnr-evidence/ (the timing-repair stages).
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
# One run per worktree: flow/build/loader/ is fixed, and a second run there
# while this one is in its STA steps takes the first run's DEF and SPEF away.
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"
scratch_lock flow/build/loader.lock || exit 1
python3 "$HERE/pin-plan.py" --check || exit 2
export RECORD_ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
[[ -e "$HERE/records/$RECORD_ID" ]] && { echo "record $HERE/records/$RECORD_ID exists; records are append-only" >&2; exit 2; }
# The post-route ECO (requests/eco.json: one buffer on each input net whose
# wire is over the antenna limit) is the default: without it `klt erc` reports
# antenna violations (issue #237). Its instance names belong to the seed-3
# layout, so it also selects that seed. LOADER_ECO=0 runs seed 1 with no ECO.
LOADER_ECO=${LOADER_ECO:-1}
ECO=
PNR_REQ=place-and-route.json
ENV_PREFIX=
case "$LOADER_ECO" in
0) ENV_PREFIX="LOADER_ECO=0 " ;;
1)
    ECO=eco.json
    # Beside flow/build/loader/, which the runner clears; under the same lock.
    jq '.seed=3' "$HERE/requests/place-and-route.json" >flow/build/loader.eco-pnr-seed3.json || exit 2
    PNR_REQ=../../../flow/build/loader.eco-pnr-seed3.json
    # `--eco` is newer than the klt release the other steps are recorded with,
    # so that one step has its own pinned command.
    export KLT_ECO="${KLT_ECO:-uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@a14b44f112950352b0c3ee8b27615917e21b952c --with klayout==0.30.12 klt}"
    # The ECO's incremental reroute may otherwise put a signal on TopMetal1,
    # which the ERC spec reads as supply-only: keep its signal routing at
    # Metal5 and below.
    export FLOW_ECO_JQ='.library.route_layers={"low":"Metal2","high":"Metal5"}'
    ;;
*) echo "LOADER_ECO must be 0 or 1, not '$LOADER_ECO'" >&2; exit 2 ;;
esac
printf -v WRAPPER '%q ' layout/loader/run.sh "$@"
FLOW_TOP=cfg_loader FLOW_BUILD=loader \
   FLOW_STA=1 FLOW_SPEF=1 FLOW_STA_REQS="sta" FLOW_ECO="$ECO" FLOW_PNR_REQ="$PNR_REQ" \
   FLOW_SOURCES="logic4_cfg_regs.v cfg_loader.v" \
   FLOW_REQ_DIR="$HERE/requests" FLOW_REC_DIR="$HERE" FLOW_SRC_DIR="$REPO/rtl/fabric-2x2" \
   FLOW_WRAPPER="$ENV_PREFIX${WRAPPER% }" \
   "$REPO/flow/klt-flow.sh" "$@"
RC=$?
# Keep the request beside its envelope (the envelope does not carry the
# utilization target). flow/build/loader/ is still ours under the lock.
REC="$HERE/records/$RECORD_ID"
if [[ -d "$REC" && -s flow/build/loader/place-and-route.json ]]; then
    cp flow/build/loader/place-and-route.json "$REC/place-and-route.request.json" || RC=1
fi
# What timing repair was given and did (issue #237): OpenROAD's own stage
# scripts (set_input_delay, repair_timing) and the place/cts/route-stage logs.
PNR=flow/build/loader/.klt/place-and-route
if [[ -d "$REC" && -s "$REC/place-and-route.json" ]]; then
    mkdir -p "$REC/pnr-evidence"
    cp "$PNR"/pnr_cfg_loader_{place,cts}.tcl "$REC/pnr-evidence/" || RC=1
    for stage in place cts; do
        log=$(jq -er --arg s "pnr_cfg_loader_$stage.tcl" \
              '.engine_logs[] | select(.script_name == $s) | .stdout_path.path' "$REC/place-and-route.json") &&
            cp "$log" "$REC/pnr-evidence/$stage.log" || RC=1
    done
fi
# Keep the producer files while we still own the fresh scratch tree. The route
# Tcl names the ODB it wrote. The ECO and stream-merge envelopes each record
# the SHA-256 of the file consumed by the next step.
if [[ -f "$REC/from-def.rc" && $(cat "$REC/from-def.rc") == 0 ]]; then
    evidence="$REC/pnr-evidence"
    cp "$PNR/pnr_cfg_loader_route.tcl" "$PNR/cfg_loader_route.odb" "$evidence/" &&
        eco_def=$(jq -er '.def_path' "$REC/eco.json") &&
        cp "$eco_def" "$evidence/cfg_loader_eco.def" &&
        odb_hash=$(jq -er '.eco.input.content_hash | sub("^sha256:"; "")' "$REC/eco.json") &&
        def_hash=$(jq -er '.from_def.def_content_hash | sub("^sha256:"; "")' "$REC/from-def.json") &&
        (cd "$evidence" && printf '%s  %s\n' "$odb_hash" cfg_loader_route.odb "$def_hash" cfg_loader_eco.def | sha256sum -c -) || RC=1
fi
# Register, data-input, reset and output paths separately (issue #237). Needs
# the DEF and SPEF still under flow/build/loader/, hence inside the lock.
if [[ -d "$REC" && -s "$REC/sta.json" && -d "$REC/sta.tcl" ]]; then
    python3 "$HERE/sta-classes.py" "$REC" || { src=$?; [[ $RC -ne 0 ]] || RC=$src; }
fi
exit "$RC"
