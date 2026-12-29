#!/usr/bin/env bash
# The timing runs beyond the flow's own STA step (issue #249), sourced by
# run.sh after the trial's flow: the latch tile's probe runs (negative control
# and limit probes) on the routed DEF and SPEF the flow just wrote, the present
# tile (position x1y1) under the same clk constraints, and the report over them.
# The present tile is rebuilt into scratch, because its records keep no DEF,
# and is refused unless the rebuilt stream is the recorded one.
BASE_REC=layout/records/20261224-83b43eb/x1y1
BASE_B="$REPO/flow/build/tile-cfgmem-baseline"
LATCH_B="$REPO/flow/build/tile-cfgmem"
KLT=${KLT:-klt}

sta_run() { # sta_run <name> <request> <def> <spef>
  local d="$REPO/flow/build/tile-cfgmem-sta/$1" rc
  mkdir -p "$d" && jq --arg d "$3" --arg s "$4" '.def=$d | .spef=$s' "$2" >"$d/sta-$1.json" || return 1
  echo "== sta-$1"
  $KLT sta "$d/sta-$1.json" --pdk ihp-sg13g2 --format json >"$REC/sta-$1.json" 2>"$REC/sta-$1.stderr"
  rc=$?
  echo "$rc" >"$REC/sta-$1.rc"
  [[ -s "$REC/sta-$1.stderr" ]] || rm -f "$REC/sta-$1.stderr"
  cp "$2" "$REC/sta-$1.request.json"
  mkdir -p "$REC/sta-$1.tcl" && cp "$d"/.klt/sta/*.tcl "$REC/sta-$1.tcl/" || return 1
  echo "   exit $rc"
  return "$rc"
}

sta_extra() {
  local def="$LATCH_B/.klt/place-and-route/logic_tile_cfg_latch.def" name rc=0
  rm -rf "$REPO/flow/build/tile-cfgmem-sta" "$BASE_B-rec"
  mkdir -p "$REPO/flow/build/tile-cfgmem-sta"
  [[ -s "$def" && -s "$LATCH_B/logic_tile_cfg_latch.spef" ]] || { echo "no routed DEF/SPEF" >&2; return 1; }
  PDK_ROOT="$($KLT pdk find --pdk ihp-sg13g2 --format json | jq -r .root)" || return 1
  export PDK_ROOT PDK=ihp-sg13g2
  for name in control width setup minimum; do
    python3 "$HERE/sta-request.py" --probe "$name" >"$REPO/flow/build/tile-cfgmem-sta/$name.json" &&
      sta_run "$name" "$REPO/flow/build/tile-cfgmem-sta/$name.json" "$def" "$LATCH_B/logic_tile_cfg_latch.spef" || rc=1
  done
  # Its own --check steps name scratch paths, so the runner's status is not
  # the test here: the stream comparison below is.
  FLOW_TOP=logic_tile_routed FLOW_BUILD=tile-cfgmem-baseline FLOW_SPEF=1 FLOW_STA=1 \
    FLOW_SOURCES="lut4_slice.v logic_tile_switch_matrix.v logic_tile_routed.v" \
    FLOW_REQ_DIR="$REPO/layout/requests" FLOW_REC_DIR="$BASE_B-rec" FLOW_SRC_DIR="$REPO/rtl/common/rtl" \
    FLOW_PNR_REQ=positions/x1y1/place-and-route.json FLOW_WRAPPER=layout/tile-cfgmem/run.sh \
    "$REPO/flow/klt-flow.sh" "$@" >"$REPO/flow/build/tile-cfgmem-sta/baseline-flow.log" 2>&1
  if cmp -s "$BASE_B-rec/records/$RECORD_ID/logic_tile_routed.gds" "$REPO/$BASE_REC/logic_tile_routed.gds"; then
    sha256sum "$BASE_REC/logic_tile_routed.gds" >"$REC/baseline.sha256"
    sta_run baseline "$HERE/requests/sta-baseline.json" \
      "$BASE_B/.klt/place-and-route/logic_tile_routed.def" "$BASE_B/logic_tile_routed.spef" || rc=1
  else
    echo "rebuilt present tile differs from $BASE_REC (see flow/build/tile-cfgmem-sta/baseline-flow.log)" >&2
    return 1
  fi
  python3 "$HERE/sta-request.py" --report "$REC" >"$REC/timing.txt" || rc=1
  return "$rc"
}
