#!/usr/bin/env bash
# Shared klt digital-flow runner for IHP SG13G2: synthesize -> place-and-route
# -> DRC -> extract/LVS -> ERC [-> STA], plus the `--check` pass. Not run
# directly; the per-design wrappers (flow/smoke/run.sh, layout/run.sh) set the
# variables below and exec this script with their own arguments.
#
# Required env (set by the wrapper):
#   FLOW_TOP      top module name
#   FLOW_BUILD    build dir name under flow/build/
#   FLOW_REQ_DIR  directory holding synthesize/place-and-route/lvs/erc-spec[/sta].json
#   FLOW_REC_DIR  directory whose records/<id>/ receives the envelopes
#   FLOW_SRC_DIR  directory holding the HDL sources
#   FLOW_SOURCES  space-separated source file names (as listed in synthesize.json)
# Optional env: FLOW_STA=1 to run the STA step (default: off),
#   FLOW_SPEF=1 to extract a parasitics SPEF from the routed GDS first (needs
#   the DEF) and pass it to every STA request as .spef (default: off),
#   FLOW_STA_REQS="sta sta-info" the STA request names under FLOW_REQ_DIR to run
#   (default: sta),
#   FLOW_PNR_REQ=<file> the place-and-route request under FLOW_REQ_DIR
#   (default: place-and-route.json; a design laid out once per abutment
#   position, as layout/run.sh does since issue #190, points this at that
#   position's pin plan),
#   FLOW_RECORD_SUBDIR=<dir> a subdirectory of the record the envelopes go to
#   (default: none; lets one record id hold several such layouts),
#   FLOW_WRAPPER=<how the calling wrapper was invoked>, repo-relative, which
#   the engine-gate mismatch diagnostic names as the command to rerun
#   (default: flow/smoke/run.sh),
#   FLOW_ECO=<file> a `klt place-and-route --eco` document under FLOW_REQ_DIR,
#   applied to the routed database after place-and-route (default: none). The
#   repaired DEF is merged with `--from-def`, and every later step reads the
#   repaired stream, DEF and netlist. KLT_ECO=<klt command> runs the ECO step
#   only (default: $KLT), for a pinned klt that predates `--eco`.
#   FLOW_ECO_JQ=<jq filter> edits the request the ECO step reads (default: .),
#   KLT=<klt command> (default: klt), RECORD_ID=<id> to override the record id.
#
# Before anything runs, flow/klt-engine-gate.sh checks the selected KLT's
# resolved KLayout engine against the .klayout.version pin in
# flow/toolchain.json (issue #130); a mismatch or an unreadable probe exits
# nonzero before any record/build write.
#
# Usage (via a wrapper): <wrapper> [--pdk-root DIR]
#   --pdk-root  IHP-Open-PDK install root (default: klt's own resolution).
#
# Writes one envelope per step to <FLOW_REC_DIR>/records/<id>/<step>.json plus
# <step>.rc (the exit code), and the routed stream as <top>.gds. A step that cannot run is recorded as
# <step>.not-run with the reason; nothing is omitted. Returns the first failed
# step or check's code after saving diagnostics (a skipped step counts as 1).
# Never overwrites an
# existing record directory (records are append-only). Single local klt runs
# only; no corner/MC grids.
set -u

: "${FLOW_TOP:?}" "${FLOW_BUILD:?}" "${FLOW_REQ_DIR:?}" "${FLOW_REC_DIR:?}" "${FLOW_SRC_DIR:?}" "${FLOW_SOURCES:?}"
FLOW_STA=${FLOW_STA:-0}
FLOW_SPEF=${FLOW_SPEF:-0}
FLOW_STA_REQS=${FLOW_STA_REQS:-sta}
FLOW_PNR_REQ=${FLOW_PNR_REQ:-place-and-route.json}
FLOW_RECORD_SUBDIR=${FLOW_RECORD_SUBDIR:-}
FLOW_ECO=${FLOW_ECO:-}
FLOW_ECO_JQ=${FLOW_ECO_JQ:-.}
TOP=$FLOW_TOP
REQ="$FLOW_REQ_DIR"
REPO="$(git -C "$(dirname "${BASH_SOURCE[0]}")" rev-parse --show-toplevel)"
KLT=${KLT:-klt}
KLT_ECO=${KLT_ECO:-$KLT}
PDK=ihp-sg13g2
PDK_ARGS=(--pdk "$PDK")
if [[ "${1:-}" == "--pdk-root" ]]; then PDK_ARGS+=(--pdk-root "$2"); fi

# Engine-version gate (issue #130), shared with layout/fabric-2x2/run.sh
# (flow/klt-engine-gate.sh): each DRC/LVS/ERC envelope records the KLayout
# engine it actually ran under (provenance.klayout_version), and the pin in
# flow/toolchain.json is what keeps those records comparable, so the check
# runs before PDK discovery or any record/build write and a drifted host
# cannot mint a klayout_version_mismatch record.
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
klt_engine_gate "${FLOW_WRAPPER:-flow/smoke/run.sh}"
if [[ -n "$FLOW_ECO" && "$KLT_ECO" != "$KLT" ]]; then
  # The subshell owns the second probe's temporary file and EXIT trap.
  (KLT=$KLT_ECO klt_engine_gate "${FLOW_WRAPPER:-flow/smoke/run.sh}" KLT_ECO) || exit $?
fi

# Resolve the SG13G2 root explicitly and export it: a bare `klt pdk find` (what
# the docker openroad wrapper falls back to) can pick another variant, and the
# container then cannot see the Liberty/LEF files. The command and the jq read
# must both succeed and .root must be nonempty; otherwise no record is started.
PDK_FIND=$($KLT pdk find "${PDK_ARGS[@]}" --format json 2>"$KLT_STDERR")
PDK_RC=$?
PDK_ROOT=$(jq -r '.root // empty' <<<"$PDK_FIND" 2>/dev/null)
PDK_JQ_RC=$?
if [[ $PDK_RC -ne 0 ]]; then
  replay_klt_stderr
  echo "'$KLT pdk find' exited $PDK_RC; cannot resolve the SG13G2 PDK root" >&2
  exit 2
elif [[ $PDK_JQ_RC -ne 0 || -z "$PDK_ROOT" ]]; then
  replay_klt_stderr
  echo "'$KLT pdk find' reported no readable .root; cannot resolve the SG13G2 PDK root" >&2
  exit 2
fi
export PDK_ROOT PDK

ID="${RECORD_ID:-$(date -u +%Y%m%d)-$(git -C "$REPO" rev-parse --short HEAD)}"
REC="$FLOW_REC_DIR/records/$ID${FLOW_RECORD_SUBDIR:+/$FLOW_RECORD_SUBDIR}"
B="$REPO/flow/build/$FLOW_BUILD"
[[ -e "$REC" ]] && { echo "record $REC exists; records are append-only" >&2; exit 2; }
mkdir -p "$REC" || exit 2
rm -rf "$B" && mkdir -p "$B" || exit 2
for s in $FLOW_SOURCES; do cp "$FLOW_SRC_DIR/$s" "$B"/ || exit 2; done
cp "$REQ"/synthesize.json "$REQ"/erc-spec.json "$B"/ || exit 2

# openroad here is a docker wrapper that mounts only $PWD (and the PDK root),
# so run every klt step from the repo root, which contains flow/build/.
cd "$REPO" || exit 2

# Envelope paths are a repo-relative string/object or an absolute string.
rel() { case "$1" in /*) echo "$1";; *) echo "$REPO/$1";; esac; }
# Keep the first failure while the remaining steps record their diagnostics.
FLOW_RC=0
remember_failure() {
  if [[ $FLOW_RC -eq 0 && $1 -ne 0 ]]; then FLOW_RC=$1; fi
}
step() {
  local name=$1 rc; shift
  echo "== $name"
  "$@" >"$REC/$name.json" 2>"$REC/$name.stderr"; rc=$?
  echo "$rc" >"$REC/$name.rc"
  [[ -s "$REC/$name.stderr" ]] || rm -f "$REC/$name.stderr"
  echo "   exit $rc"
  # A clean connectivity ERC with antenna not checked is expected on SG13G2.
  if [[ $name == erc && $rc -eq 4 ]] &&
     jq -e '.erc_status == "clean" and .status == "not_checked"' "$REC/erc.json" >/dev/null; then
    return 0
  fi
  remember_failure "$rc"
}
notrun() {
  echo "$2" >"$REC/$1.not-run"
  echo "== $1: NOT RUN ($2)"
  remember_failure 1
}
field() { jq -r "$2 | if type==\"object\" then .path else . end // empty" "$REC/$1.json" 2>/dev/null; }

# 1. synthesize
step synthesize $KLT synthesize "$B/synthesize.json" "${PDK_ARGS[@]}" --format json
NETLIST=$(field synthesize '.netlist_path')
# Keep the synthesized (pre-P&R) netlist next to its envelope: flow/build/ is
# untracked, and `klt synthesize --check --netlist` re-hashes this copy against
# the envelope's netlist_sha256 (T1 item 1, layout/check-synth-fresh.sh).
if [[ -n "$NETLIST" && -f "$(rel "$NETLIST")" ]]; then cp "$(rel "$NETLIST")" "$REC/${TOP}_synth.v"; fi

# 2. place-and-route (with a power grid)
if [[ -n "$NETLIST" ]]; then
  jq --arg n "$(rel "$NETLIST")" '.netlist=$n' "$REQ/$FLOW_PNR_REQ" >"$B/place-and-route.json"
  step place-and-route $KLT place-and-route "$B/place-and-route.json" "${PDK_ARGS[@]}" --format json
else notrun place-and-route "synthesize produced no netlist_path"; fi
GDS=$(field place-and-route '.gds_path'); DEF=$(field place-and-route '.def_path')
VLOG=$(field place-and-route '.verilog_path')

# 2b. post-route ECO (FLOW_ECO only). A failed ECO or merge leaves no layout
#     for the later steps: they must not grade the unrepaired one.
if [[ -n "$FLOW_ECO" ]]; then
  ECO_DEF= ECO_VLOG=
  if [[ -n "$DEF" ]] && cp "$REQ/$FLOW_ECO" "$B/eco.json" &&
     jq "$FLOW_ECO_JQ" "$B/place-and-route.json" >"$B/eco-pnr.json"; then
    step eco $KLT_ECO place-and-route "$B/eco-pnr.json" --eco "$B/eco.json" "${PDK_ARGS[@]}" --format json
    if [[ $(cat "$REC/eco.rc") == 0 ]]; then
      ECO_DEF=$(field eco '.def_path'); ECO_VLOG=$(field eco '.verilog_path')
      cp "$B/eco.json" "$REC/eco.request.json" && cp "$B/eco-pnr.json" "$REC/eco.pnr-request.json" || remember_failure 1
    fi
  else notrun eco "place-and-route produced no def_path, or $FLOW_ECO is missing"; fi
  GDS= DEF=$ECO_DEF VLOG=$ECO_VLOG
  if [[ -n "$ECO_DEF" ]]; then
    step from-def $KLT place-and-route "$B/place-and-route.json" --from-def "$(rel "$ECO_DEF")" "${PDK_ARGS[@]}" --format json
    if [[ $(cat "$REC/from-def.rc") == 0 ]]; then GDS=$(field from-def '.gds_path'); fi
  else notrun from-def "eco produced no def_path"; fi
fi
# Keep the routed stream and the as-built netlists in the record: the DRC, LVS
# and ERC envelopes pin them by content hash and their `--check` re-hashes
# them, and T1 item 2 needs the stream committed (flow/build/ is untracked).
# Those steps read the record's copies, not flow/build/: klt names no path for
# an input the repository excludes, so an input under flow/build/ leaves
# `--check` nothing to re-hash.
REC_GDS="$REC/$TOP.gds"
if [[ -n "$GDS" && -f "$(rel "$GDS")" ]]; then cp "$(rel "$GDS")" "$REC_GDS"; fi
if [[ -n "$VLOG" && -f "$(rel "$VLOG")" ]]; then cp "$(rel "$VLOG")" "$REC/$TOP.routed.v"; fi

# 3. DRC
if [[ -n "$GDS" && -f "$REC_GDS" ]]; then
  step drc $KLT drc "$REC_GDS" --deck sg13g2 --top "$TOP" "${PDK_ARGS[@]}" --format json
else notrun drc "place-and-route produced no gds_path"; fi

# 4. LVS: extract the layout with every std cell abstracted, then compare it
#    against the as-built (post-CTS) gate-level netlist from place-and-route.
if [[ -n "$GDS" && -f "$REC_GDS" && -n "$VLOG" ]]; then
  step extract $KLT extract "$REC_GDS" --deck sg13g2 --top "$TOP" \
      --abstract-cells 'sg13g2_*' --def-net-names -o "$REC/$TOP.gate.spice" --format json
  jq --arg l "$REC/$TOP.gate.spice" --arg v "$REC/$TOP.routed.v" \
     '.layout.netlist=$l | .reference.netlist=$v' "$REQ/lvs.json" >"$B/lvs.json"
  step lvs $KLT lvs "$B/lvs.json" --format json
else notrun lvs "place-and-route produced no gds_path/verilog_path"; fi

# 5. ERC
if [[ -n "$GDS" && -f "$REC_GDS" ]]; then
  # The envelope records the spec path as given; flow/build/ is untracked, so pass
  # the committed spec (byte-identical to the build copy) by repo-relative path
  # for `klt signoff` to re-read it from a clean checkout (item 11).
  ERC_SPEC="$B/erc-spec.json"
  case "$REQ" in "$REPO"/*) ERC_SPEC="${REQ#"$REPO"/}/erc-spec.json";; esac
  # ERC uses the PDK's built-in antenna table and accepts only the selector.
  step erc $KLT erc "$REC_GDS" "$ERC_SPEC" --top "$TOP" --deck sg13g2 --pdk "$PDK" --format json
else notrun erc "place-and-route produced no gds_path"; fi

# 6. parasitics (FLOW_SPEF=1 only): SPEF from the routed GDS, net names and pins
#    from the routed DEF so that OpenSTA can correlate the *D_NET blocks with
#    the linked design.
if [[ "$FLOW_SPEF" == 1 ]]; then
  if [[ -n "$GDS" && -f "$REC_GDS" && -n "$DEF" ]]; then
    step extract-parasitics $KLT extract "$REC_GDS" --deck sg13g2 --top "$TOP" \
         --abstract-cells 'sg13g2_*' --def-net-names --parasitics --spef "$B/$TOP.spef" \
         --def-net-connections "$(rel "$DEF")" --def-pins "$(rel "$DEF")" \
         --no-netlist --format json
  else notrun extract-parasitics "place-and-route produced no gds_path/def_path"; fi
fi

# 7. STA (FLOW_STA=1 only): one request per name in FLOW_STA_REQS, each over the
#    routed DEF (and the SPEF when FLOW_SPEF=1). The envelope names the corner
#    deck, not the Liberty path (klayout-tools#3785), so keep the generated
#    script(s), whose read_liberty lines name the file: <req>.tcl/ (all scripts)
#    when FLOW_SPEF=1, else <req>.tcl (the single typical-corner script, which
#    klt names after the input DEF, not the top: an ECO DEF is <top>_eco.def).
#    A run whose script cannot be kept fails.
if [[ "$FLOW_STA" == 1 ]]; then
  for req in $FLOW_STA_REQS; do
    if [[ -z "$DEF" ]]; then notrun "$req" "place-and-route produced no def_path"; continue; fi
    if [[ "$FLOW_SPEF" == 1 && ! -s "$B/$TOP.spef" ]]; then
      notrun "$req" "no SPEF from extract-parasitics"; continue
    fi
    jq --arg d "$(rel "$DEF")" --arg s "$B/$TOP.spef" --arg on "$FLOW_SPEF" \
       '.def=$d | if $on=="1" then .spef=$s else . end' \
       "$REQ/$req.json" >"$B/$req.json"
    step "$req" $KLT sta "$B/$req.json" "${PDK_ARGS[@]}" --format json
    if [[ "$FLOW_SPEF" == 1 ]]; then
      mkdir -p "$REC/$req.tcl" && cp "$B"/.klt/sta/*.tcl "$REC/$req.tcl/"
    else
      cp "$B/.klt/sta/sta_$(basename "$DEF" .def).tcl" "$REC/$req.tcl"
    fi || { echo "$req: STA script not retained in the record" >&2; remember_failure 1; }
    # Post-route SDF (request .sdf=true): keep one per corner in the record, so
    # a gate-level klt functional-verification run can point options.sdf at it.
    if compgen -G "$B/.klt/sta/*.sdf" >/dev/null; then
      mkdir -p "$REC/$req.sdf"; cp "$B"/.klt/sta/*.sdf "$REC/$req.sdf/"
    fi
    rm -rf "$B/.klt/sta"
  done
fi

# Consistency checks on the envelopes just written (cheap mode: re-hash inputs).
check_step() {
  local name=$1 rc; shift
  "$@" >"$REC/$name.check.txt" 2>&1; rc=$?
  echo "$rc" >"$REC/$name.check.rc"
  echo "== $name --check: exit $rc"
  remember_failure "$rc"
}
if [[ -s "$REC/synthesize.json" && -s "$REC/${TOP}_synth.v" ]]; then
  check_step synthesize $KLT synthesize "$B/synthesize.json" "${PDK_ARGS[@]}" \
      --check "$REC/synthesize.json" --netlist "$REC/${TOP}_synth.v"
fi
for c in drc lvs erc; do
  [[ -s "$REC/$c.json" ]] || continue
  check_step "$c" $KLT "$c" --check "$REC/$c.json"
done

echo "records: $REC"
exit "$FLOW_RC"
