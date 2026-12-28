#!/usr/bin/env bash
# layout/loader/sweep.sh -- place-and-route the configuration loader
# rtl/fabric-2x2/cfg_loader.v at each named utilization target, on the pinned
# klt, and keep one envelope per target (issue #234: "the smallest area that
# routed" names the utilizations tried and the outcome of each).
#
# One `klt synthesize` (the tile flow's request form and corner), then one
# `klt place-and-route` per target with the request layout/loader/pin-plan.py
# emits for it (same pin plan, same PDN, same seed; only the utilization and
# the pin ranges that follow from the die estimate change). Two targets run at
# a time; the envelope of each is kept whatever its outcome. No DRC, LVS, ERC
# or STA here: the chosen target goes through layout/loader/run.sh.
#
# Usage: layout/loader/sweep.sh --out DIR <utilization pct> [...]
#        layout/loader/sweep.sh --collect --out DIR <utilization pct> [...]
#   --out DIR   receives <DIR>/u<pct>/{place-and-route.json,envelope.json,rc},
#               the synthesized netlist's envelope and netlist, and sweep.json
#               (one line per target); must be empty or absent (append-only)
#   --collect   only summarize and publish what an earlier run left under
#               flow/build/loader-sweep/ for the named targets
# Env: KLT=<klt command> (default klt), JOBS=<1|2> parallel targets (default 2).
set -euo pipefail

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO"
KLT=${KLT:-klt}
JOBS=${JOBS:-2}
BUILD="flow/build/loader-sweep"
SYNTH="$BUILD/synth"
NET="$REPO/$SYNTH/cfg_loader_synth.v"
INPUTS=(rtl/fabric-2x2/logic4_cfg_regs.v rtl/fabric-2x2/cfg_loader.v "$HERE/requests/synthesize.json")
die() { echo "error: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$REPO/verification/record-guard.sh"

OUT=""
COLLECT=0
UTILS=()
while [[ $# -gt 0 ]]; do
    case "$1" in
        --out) OUT=${2:?--out needs a directory}; shift 2 ;;
        --jobs) JOBS=$2; shift 2 ;;
        --collect) COLLECT=1; shift ;;
        [0-9]*) UTILS+=("$1"); shift ;;
        *) echo "unknown argument: $1" >&2; exit 2 ;;
    esac
done
[[ ${#UTILS[@]} -gt 0 ]] || die "name at least one utilization target"
[[ "$JOBS" == 1 || "$JOBS" == 2 ]] || die "JOBS is 1 or 2 on this shared host"
if [[ -n "$OUT" && -e "$OUT" && -n "$(ls -A "$OUT")" ]]; then
    die "$OUT is not empty; records are append-only"
fi

# publish: sweep.json from the envelopes under $BUILD, then a copy to $OUT.
STAGE_DIR=""
clean_stage() { [[ -z "$STAGE_DIR" ]] || rm -rf "$STAGE_DIR"; }
publish() {
    local u
    python3 - "$BUILD" "${UTILS[@]}" <<'PY' > "$BUILD/sweep.json"
import json, sys
from pathlib import Path
build, *utils = sys.argv[1:]
rows = []
for u in utils:
    d = Path(build) / f"u{u}"
    rc = (d / "rc").read_text().split()[0] if (d / "rc").exists() else None
    try:
        env = json.loads((d / "envelope.json").read_text())
    except ValueError:
        env = {}
    rows.append({
        "utilization_pct": int(float(u)) if float(u).is_integer() else float(u),
        "exit_code": int(rc) if rc is not None else None,
        "envelope": f"u{u}/envelope.json",
        "request": f"u{u}/place-and-route.json",
        "status": env.get("status"),
        "stage_reached": env.get("stage_reached"),
        "die_area_um2": env.get("die_area_um2"),
        "core_area_um2": env.get("core_area_um2"),
        "utilization_pct_as_built": env.get("utilization_pct"),
        "wirelength_um": env.get("wirelength_um"),
        "route_drc_violation_count": env.get("route_drc_violation_count"),
        "antenna_violation_count": env.get("antenna_violation_count"),
        "global_route_overflow": (env.get("congestion") or {}).get("global_route", {}).get("total_overflow"),
        "error": env.get("error"),
    })
print(json.dumps(rows, indent=2))
PY
    [[ -n "$OUT" ]] || return 0
    STAGE_DIR="$(record_stage "$OUT")"
    trap clean_stage EXIT
    for u in "${UTILS[@]}"; do
        mkdir -p "$STAGE_DIR/u$u"
        cp "$BUILD/u$u/"{envelope.json,place-and-route.json,rc} "$STAGE_DIR/u$u/"
        if [[ -s "$BUILD/u$u/stderr.log" ]]; then cp "$BUILD/u$u/stderr.log" "$STAGE_DIR/u$u/"; fi
        # OpenROAD's own per-stage metrics (a few KB each): the utilization
        # before legalization, which is where the failing targets stop.
        if compgen -G "$BUILD/u$u/.klt/place-and-route/*_metrics.json" > /dev/null; then
            mkdir -p "$STAGE_DIR/u$u/openroad-metrics"
            cp "$BUILD/u$u/.klt/place-and-route/"*_metrics.json "$STAGE_DIR/u$u/openroad-metrics/"
        fi
    done
    cp "$BUILD/sweep.json" "$STAGE_DIR/"
    mkdir -p "$STAGE_DIR/synth"
    cp "$BUILD/synth/"{envelope.json,cfg_loader_synth.v} "$STAGE_DIR/synth/"
    record_publish "$STAGE_DIR" "$OUT"
    STAGE_DIR=""
    echo "== envelopes written to $OUT"
}

# Compare the live inputs with the hashes taken from the staged files before
# synthesis. Use basenames so the two directories give comparable identities.
hash_files() {
    sha256sum "$@" | sed 's|  .*/|  |'
}
synth_is_current() {
    [[ -s "$SYNTH/envelope.json" && -s "$NET" && -s "$SYNTH/identity" ]] &&
        { echo "$KLT_BUILD"; hash_files "${INPUTS[@]}" "$NET"; } | cmp -s - "$SYNTH/identity"
}
# Use the same resolved request for dispatch and validation, including the
# absolute netlist path since klt resolves relative paths from the request.
target_request() {
    python3 "$HERE/pin-plan.py" --print "$1" | jq --arg n "$NET" '.netlist=$n'
}
target_is_current() { # <utilization>
    local dir="$BUILD/u$1"
    [[ -s "$dir/rc" && -s "$dir/envelope.json" && -s "$dir/place-and-route.json" ]] &&
        sha256sum < "$NET" | cmp -s - "$dir/netlist.sha256" &&
        target_request "$1" | cmp -s - "$dir/place-and-route.json"
}

# Collecting reads the same scratch a sweep writes, so it takes the same lock.
scratch_lock flow/build/loader-sweep.lock || exit 1
KLT_BUILD="$($KLT version --format json | jq -er '"klt \(.version) \(.git_commit)"')"
collect() {
    synth_is_current || die "nothing to collect under $BUILD made from the current sources, request and klt"
    for u in "${UTILS[@]}"; do
        target_is_current "$u" || die "u$u is absent or was run on another netlist or request; sweep it again"
    done
    publish
}
if [[ $COLLECT -eq 1 ]]; then
    collect
    exit 0
fi
for u in "${UTILS[@]}"; do
    python3 "$HERE/pin-plan.py" --print "$u" > /dev/null || die "pin-plan.py --print $u failed"
done

# The engine gate of flow/klt-flow.sh (the pinned KLayout), before any run.
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
klt_engine_gate layout/loader/sweep.sh
PDK_FIND=$($KLT pdk find --pdk ihp-sg13g2 --format json 2>"$KLT_STDERR") \
    || { replay_klt_stderr; die "'$KLT pdk find' failed"; }
PDK_ROOT="$(jq -er '.root' <<<"$PDK_FIND")"
export PDK_ROOT

# An earlier sweep's targets stay under $BUILD for a later --collect; only
# the targets of this run start from nothing.
for u in "${UTILS[@]}"; do rm -rf "$BUILD/u$u"; done
if ! synth_is_current; then
    rm -rf "$SYNTH"
    mkdir -p "$SYNTH"
    cp "${INPUTS[@]}" "$SYNTH/"
    echo "$KLT_BUILD" > "$SYNTH/identity"
    (cd "$SYNTH" && sha256sum "${INPUTS[@]##*/}") >> "$SYNTH/identity"
    echo "== synthesizing cfg_loader (typ 1.20 V, 25 C, 20 ns)"
    $KLT synthesize "$SYNTH/synthesize.json" --pdk ihp-sg13g2 --format json \
        > "$SYNTH/envelope.json" 2> "$SYNTH/stderr.log" \
        || { cat "$SYNTH/stderr.log" >&2; die "klt synthesize failed"; }
    [[ "$(jq -r .status "$SYNTH/envelope.json")" == ok ]] || die "klt synthesize did not report ok"
    mapped="$(jq -er '.netlist_path | if type == "object" then .path else . end' "$SYNTH/envelope.json")"
    [[ "$mapped" == /* ]] || mapped="$REPO/$mapped"
    [[ -s "$mapped" ]] || die "klt synthesize named no netlist"
    [[ "$mapped" -ef "$NET" ]] || cp "$mapped" "$NET"
    hash_files "$NET" >> "$SYNTH/identity"
    synth_is_current || die "synthesis inputs changed during the run; sweep again"
fi

one() { # <utilization>: one place-and-route; its envelope and exit code are kept
    local u=$1 dir="$BUILD/u$1" rc=0
    mkdir -p "$dir"
    sha256sum < "$NET" > "$dir/netlist.sha256"
    target_request "$u" > "$dir/place-and-route.json"
    $KLT place-and-route "$dir/place-and-route.json" --pdk ihp-sg13g2 --format json \
        > "$dir/envelope.json" 2> "$dir/stderr.log" || rc=$?
    echo "$rc" > "$dir/rc"
    if [[ ! -s "$dir/envelope.json" ]]; then cp "$dir/stderr.log" "$dir/envelope.json"; fi
    printf '   u%s: exit %s, status %s, stage %s, die %s um^2, route DRC %s, antenna %s\n' "$u" "$rc" \
        "$(jq -r '.status // "none"' "$dir/envelope.json" 2>/dev/null)" \
        "$(jq -r '.stage_reached // "-"' "$dir/envelope.json" 2>/dev/null)" \
        "$(jq -r '.die_area_um2 // "-"' "$dir/envelope.json" 2>/dev/null)" \
        "$(jq -r '.route_drc_violation_count // "-"' "$dir/envelope.json" 2>/dev/null)" \
        "$(jq -r '.antenna_violation_count // "-"' "$dir/envelope.json" 2>/dev/null)"
}
echo "== place-and-route at ${UTILS[*]} % ($JOBS at a time)"
pids=()
for u in "${UTILS[@]}"; do
    one "$u" &
    pids+=($!)
    if [[ ${#pids[@]} -ge $JOBS ]]; then wait "${pids[0]}" || true; pids=("${pids[@]:1}"); fi
done
wait

collect
echo "== sweep: $(jq -r '[.[] | "u\(.utilization_pct) \(.status)/\(.stage_reached)/\(.die_area_um2)/DRC \(.route_drc_violation_count)"] | join(", ")' "$BUILD/sweep.json")"
