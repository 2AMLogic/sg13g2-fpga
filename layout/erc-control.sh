#!/usr/bin/env bash
# layout/erc-control.sh -- the supply check on one committed routed stream
# and its controls (issues #234, #238). Each design's flow checks its own
# stream with its own spec (flow/klt-flow.sh); this runs that same spec on
# that same stream, then asks the stream's negative controls
# (layout/loader/erc-negative-control.py writes every copy):
#
#   erc     the stream, uncut. Must be clean: no finding, and every supply
#           that owns stackup roles free of unlabelled conductor on them.
#   cut     every supply conductor crossing one line removed -- the Metal1
#           rails and the TopMetal2 straps, between two intact TopMetal1
#           straps -- with the stream's own labels: no label added. Must
#           report a supply-connectivity finding on every declared supply
#           (erc.unlabelled_conductor where the spec declares roles).
#   cutwl   the same cut with each supply also labelled at its west end.
#           Must report erc.unconnected_net on every declared supply.
#   strap   one TopMetal1 VDD strap removed with its vias. The spec must
#           stay clean on it -- which on its own proves nothing about the
#           rails, since the spec owns only the two top metals. So the uncut
#           stream and this copy are both re-run under a scratch spec that
#           also names Metal1 conductor from the cells' own supply pin labels
#           (8/25). The uncut stream must be clean under it; the strap copy
#           must read as --strap-expect declares:
#             bridged      clean: the mesh still joins every labelled rail
#                          to the pin (a redundant strap)
#             disconnects  erc.unconnected_net on VDD: rails are cut off and
#                          the spec does not see it (a connectivity blind
#                          spot, not redundancy)
#           "bridged" also needs the probe to see the rails: every followpin
#           rail named by one supply's 8/25 label, VDD among them (counted in
#           control/strap.txt). Without that a clean probe is "inconclusive"
#           and the run fails.
#
# Writes <out>/: erc.json (the uncut envelope), erc.rc, erc.check.{txt,rc}
# (the cheap `klt erc --check` re-hash pass), control/ (each copy's verdict,
# findings and per-net islands with its exit code and what was removed, and
# the sha256 of every stream) and supply-check.json, which binds them. The
# copies and the control envelopes (per-gate antenna tables) are scratch.
# <out>/ is assembled in a private sibling directory and renamed into place
# when the run completes (pass or fail): a run that stops on a tool error
# leaves no <out>/ (so does one whose stream or spec changes while it runs:
# the controls read one snapshot of each), and of two runs given one <out>/ only one publishes.
#
# Usage: layout/erc-control.sh <stream.gds> <top> <erc-spec.json> <out dir> [--x X_UM] [--strap-index K] [--strap-expect bridged|disconnects]
#   <stream.gds>, <erc-spec.json>   committed and repo-relative: the envelope
#                                   records them as given, and `--check`
#                                   re-hashes them in any checkout
#   --x X_UM         where to cut (default: the midpoint between the two
#                    middle TopMetal1 straps, chosen by erc-negative-control.py)
#   --strap-index K  which TopMetal1 VDD strap to remove, from the west
#                    (default 1; the tile has one VDD strap, so 0 there)
#   --strap-expect   what removing it does to the rails (default bridged; the
#                    tile's only VDD strap: disconnects)
# Env: KLT=<klt command>, KLT_PY=<python with the pinned KLayout engine>
#      (default uvx --from klayout==<pin> python; refused off the pin),
#      PDK_ROOT.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
if [[ $# -lt 4 ]]; then
  sed -n '/^# Usage:/,/^#      (default/p' "$0" | sed 's/^# \{0,1\}//' >&2
  exit 2
fi
INV="$*"
# Envelope paths are a repo-relative string or an absolute string (klt-flow.sh).
rel() { case "$1" in "$REPO"/*) echo "${1#"$REPO"/}";; *) echo "$1";; esac; }
STREAM=$(rel "$1"); TOP=$2; SPEC=$(rel "$3"); OUT=$(rel "$4"); shift 4
CUT_X=""; STRAP_INDEX=1; STRAP_EXPECT=bridged
while [[ $# -gt 0 ]]; do
  case "$1" in
    --x) CUT_X=$2; shift 2 ;;
    --strap-index) STRAP_INDEX=$2; shift 2 ;;
    --strap-expect) STRAP_EXPECT=$2; shift 2 ;;
    *) echo "unknown argument '$1'" >&2; exit 2 ;;
  esac
done
[[ "$STRAP_EXPECT" == bridged || "$STRAP_EXPECT" == disconnects ]] ||
  { echo "--strap-expect is bridged or disconnects, not '$STRAP_EXPECT'" >&2; exit 2; }
[[ -s "$STREAM" ]] || { echo "no stream at $STREAM" >&2; exit 2; }
[[ -s "$SPEC" ]] || { echo "no ERC spec at $SPEC" >&2; exit 2; }
[[ -e "$OUT" ]] && { echo "$OUT exists; records are append-only" >&2; exit 2; }
SUPPLY_JSON=$(jq -c '[.nets[] | select(.kind == "supply") | .name]' "$SPEC") || exit 2
SUPPLIES=$(jq -r '.[]' <<<"$SUPPLY_JSON")
[[ -n "$SUPPLIES" ]] || { echo "$SPEC declares no supply net" >&2; exit 2; }
KLT=${KLT:-klt}
KLT_PY=${KLT_PY:-uvx --from klayout==$(jq -r .klayout.version flow/toolchain.json) python}
NEG="$REPO/layout/loader/erc-negative-control.py"
[[ -s "$NEG" ]] || { echo "missing $NEG" >&2; exit 2; }

# The record names the engine in every envelope, so the gate (issue #130)
# runs before PDK discovery or any record write.
# shellcheck source=flow/klt-engine-gate.sh
source "$REPO/flow/klt-engine-gate.sh"
klt_engine_gate "layout/erc-control.sh $INV"
# The controls are written by KLT_PY, not by klt: hold it to the same pin.
PY_KLAYOUT=$($KLT_PY -c 'import klayout; print(klayout.__version__)' 2>"$KLT_STDERR") &&
  [[ "$PY_KLAYOUT" == "$EXPECTED_KLAYOUT" ]] || {
  replay_klt_stderr
  echo "klayout engine mismatch in KLT_PY: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed '${PY_KLAYOUT:-none}'" >&2
  exit 2
}
PDK_FIND=$($KLT pdk find --pdk ihp-sg13g2 --format json 2>"$KLT_STDERR") || { replay_klt_stderr; exit 2; }
PDK_ROOT=${PDK_ROOT:-$(jq -r '.root // empty' <<<"$PDK_FIND")}
[[ -n "$PDK_ROOT" ]] || { echo "'$KLT pdk find' reported no readable .root" >&2; exit 2; }
export PDK_ROOT

mkdir -p flow/build "$(dirname "$OUT")" || exit 2
SCRATCH=""; STAGE=""
trap 'rm -rf "$SCRATCH" "$STAGE"; rm -f "$KLT_STDERR"' EXIT
SCRATCH=$(mktemp -d flow/build/supply-check.XXXXXX) || exit 2
# The record is written here and renamed to $OUT at the end; a sibling, so
# the rename stays on one filesystem.
STAGE=$(mktemp -d "$(dirname "$OUT")/.$(basename "$OUT").staging.XXXXXX") || exit 2
REC="$STAGE/record"
mkdir -p "$REC/control" || exit 2
# One snapshot of each input. The controls read the snapshots and the record
# keeps their hashes; the uncut ERC, which names the committed paths, must have
# measured the same bytes before anything is published.
STREAM_COPY="$SCRATCH/input.gds"; SPEC_COPY="$SCRATCH/input-spec.json"
cp "$STREAM" "$STREAM_COPY" && cp "$SPEC" "$SPEC_COPY" || exit 2
sha() { sha256sum "$1" | cut -d' ' -f1; }
STREAM_SHA=$(sha "$STREAM_COPY"); SPEC_SHA=$(sha "$SPEC_COPY")
RAIL_FILTER='(.stackup[] | select(.name == "Metal1")).label_layer = "8/25"'
RAIL_SPEC="$SCRATCH/rail-labelled-spec.json"
jq "$RAIL_FILTER" "$SPEC_COPY" > "$RAIL_SPEC" || exit 2
ERC_ARGS=(--top "$TOP" --deck sg13g2 --pdk ihp-sg13g2 --format json)
RC=0
fail() { RC=1; echo "error: $*" >&2; }

run_erc() { # <name> <gds> <rc out> <json out> [spec]: one klt erc
  local name=$1 gds=$2 rcf=$3 json=$4 spec=${5:-$SPEC_COPY} rc=0
  $KLT erc "$gds" "$spec" "${ERC_ARGS[@]}" > "$json" 2> "$SCRATCH/$name.stderr" || rc=$?
  echo "$rc" > "$rcf"
  [[ -s "$SCRATCH/$name.stderr" ]] || rm -f "$SCRATCH/$name.stderr"
  echo "   $name: exit $rc, $(jq -r '.erc_status // "no report"' "$json" 2>/dev/null)"
  # A verdict, not a tool error: violations exit 3; a clean supply check
  # exits 0 (or 4 when antenna is not checked).
  jq -e --argjson rc "$rc" '(.erc_findings | type) == "array" and
       ((.erc_status == "clean" and ($rc == 0 or $rc == 4) and (.erc_findings | length) == 0) or
        (.erc_status == "violations" and $rc == 3 and (.erc_findings | length) > 0))' \
       "$json" > /dev/null || {
    cat "$SCRATCH/$name.stderr" >&2
    echo "error: klt erc on the '$name' copy exited $rc without a valid report" >&2
    exit 1
  }
}
# summarize <envelope>: the verdict, findings and per-net islands of a
# control (its envelope, the per-gate antenna table, is scratch).
summarize() {
  jq '{status, erc_status, erc_finding_count, erc_findings, nets, gate_count,
       provenance: {klt_version: .provenance.klt_version, klayout_version: .provenance.klayout_version,
                    input: .provenance.input.content_hash, spec: .provenance.spec.content_hash}}' "$1"
}
# clean <summary>: no finding and no unlabelled conductor on any owned role
clean() {
  jq -e '(.erc_status == "clean") and (.erc_findings | length == 0) and
          all(.nets[]; (.roles | length) == 0 or .unlabelled_islands == 0)' "$1" > /dev/null
}
# split <summary> <rules json>: a finding of one of <rules> on every supply
split() {
  jq -e --argjson nets "$SUPPLY_JSON" --argjson rules "$2" \
       '. as $s | (.erc_status == "violations") and
        all($nets[]; . as $n | any($s.erc_findings[]; (.rule | IN($rules[])) and .net == $n))' \
       "$1" > /dev/null
}
# generate <name> <negative-control args...>: one scratch copy and its report
generate() {
  local name=$1; shift
  set -o pipefail
  $KLT_PY "$NEG" "$STREAM_COPY" "$SCRATCH/$name.gds" "$@" | sed 's/^/   /' | tee "$REC/control/$name.txt" || {
    set +o pipefail; echo "error: erc-negative-control.py failed on the '$name' copy" >&2; exit 1; }
  set +o pipefail
}
# verdict_of <summary> <rc file>: the per-control record
verdict_of() {
  jq --arg rc "$(cat "$2")" '{exit: ($rc | tonumber), erc_status, erc_finding_count, findings: .erc_findings, nets}' "$1"
}

echo "== erc: the stream, uncut ($STREAM, $SPEC)"
run_erc erc "$STREAM" "$REC/erc.rc" "$REC/erc.json" "$SPEC"
$KLT erc --check "$REC/erc.json" > "$REC/erc.check.txt" 2>&1; echo $? > "$REC/erc.check.rc"
echo "   --check: exit $(cat "$REC/erc.check.rc")"
summarize "$REC/erc.json" > "$SCRATCH/erc.summary.json"
clean "$SCRATCH/erc.summary.json" || fail "the uncut stream is not clean under $SPEC: $(jq -c '{rules: [.erc_findings[].rule], unlabelled: [.nets[] | select((.unlabelled_islands // 0) != 0) | {name, unlabelled_islands}]}' "$SCRATCH/erc.summary.json")"
[[ $(cat "$REC/erc.check.rc") -eq 0 ]] || fail "klt erc --check did not reproduce $OUT/erc.json"

echo "== cut: every supply conductor crossing one line (--cut ${CUT_X:-auto}), the stream's own labels"
generate cut --cut "${CUT_X:--1}"
run_erc cut "$SCRATCH/cut.gds" "$REC/control/cut.rc" "$SCRATCH/cut.json"
summarize "$SCRATCH/cut.json" > "$REC/control/cut.summary.json"; rm -f "$SCRATCH/cut.json"
split "$REC/control/cut.summary.json" '["erc.unlabelled_conductor", "erc.unconnected_net"]' ||
  fail "the cut did not report erc.unlabelled_conductor or erc.unconnected_net on every supply"

echo "== the same cut with each supply labelled at the west end as well (--label-west)"
generate cutwl --cut "${CUT_X:--1}" --label-west
run_erc cutwl "$SCRATCH/cutwl.gds" "$REC/control/cutwl.rc" "$SCRATCH/cutwl.json"
summarize "$SCRATCH/cutwl.json" > "$REC/control/cutwl.summary.json"; rm -f "$SCRATCH/cutwl.json"
split "$REC/control/cutwl.summary.json" '["erc.unconnected_net"]' ||
  fail "the west-labelled cut did not report erc.unconnected_net on every supply"

echo "== removing one TopMetal1 VDD strap (--remove-strap VDD --index $STRAP_INDEX)"
generate strap --remove-strap VDD --index "$STRAP_INDEX"
run_erc strap "$SCRATCH/strap.gds" "$REC/control/strap.rc" "$SCRATCH/strap.json"
summarize "$SCRATCH/strap.json" > "$REC/control/strap.summary.json"; rm -f "$SCRATCH/strap.json"
clean "$REC/control/strap.summary.json" || fail "the spec is not clean with one strap removed: $(jq -c '[.erc_findings[].rule]' "$REC/control/strap.summary.json")"

echo "== the uncut stream and that copy with Metal1 named by the cells' supply pin labels (8/25)"
for n in rails_intact rails_strap; do
  gds=$STREAM_COPY; [[ $n == rails_strap ]] && gds="$SCRATCH/strap.gds"
  run_erc "$n" "$gds" "$REC/control/$n.rc" "$SCRATCH/$n.json" "$RAIL_SPEC"
  summarize "$SCRATCH/$n.json" > "$REC/control/$n.summary.json"; rm -f "$SCRATCH/$n.json"
done
clean "$REC/control/rails_intact.summary.json" ||
  fail "the uncut stream is not clean with its Metal1 supply pins labelled, so the strap probe means nothing"
# A clean probe means "bridged" only if it can see the rails: every followpin
# rail named by one supply's pin label, and VDD among them. Otherwise a cut-off
# VDD rail is just unlabelled Metal1, and the probe stays clean.
rails_count() { sed -n "s/^ *metal1_rails_$1: //p" "$REC/control/strap.txt"; }
RAILS_VDD=$(rails_count labelled_vdd); RAILS_VSS=$(rails_count labelled_vss); RAILS_UNNAMED=$(rails_count unnamed)
[[ -n "$RAILS_VDD" && -n "$RAILS_VSS" && -n "$RAILS_UNNAMED" ]] ||
  { echo "error: erc-negative-control.py reported no rail label coverage" >&2; exit 1; }
if clean "$REC/control/rails_strap.summary.json"; then
  if [[ $RAILS_VDD -gt 0 && $RAILS_UNNAMED -eq 0 ]]; then
    STRAP_READING=bridged
  else
    STRAP_READING=inconclusive
  fi
elif jq -e 'any(.erc_findings[]; .rule == "erc.unconnected_net" and .net == "VDD")' \
       "$REC/control/rails_strap.summary.json" > /dev/null; then
  STRAP_READING=disconnects
else
  STRAP_READING=unreadable
fi
echo "   removed strap: $STRAP_READING (expected $STRAP_EXPECT)"
[[ $STRAP_READING == "$STRAP_EXPECT" ]] ||
  fail "removing the strap reads '$STRAP_READING' on the labelled rails, expected '$STRAP_EXPECT'"

for n in cut cutwl strap rails_intact rails_strap; do
  if [[ -s "$SCRATCH/$n.stderr" ]]; then cp "$SCRATCH/$n.stderr" "$REC/control/"; fi
done
{ echo "$STREAM_SHA  $STREAM"
  sha256sum "$SCRATCH/"{cut,cutwl,strap}.gds | sed "s#$SCRATCH/#scratch/#"
} > "$REC/control/streams.sha256"

KLT_INFO=$($KLT version --format json) || exit 2
jq -n \
  --arg top "$TOP" --arg stream "$STREAM" --arg spec "$SPEC" \
  --arg stream_sha256 "sha256:$STREAM_SHA" \
  --arg spec_sha256 "sha256:$SPEC_SHA" \
  --arg klt "$(jq -r .version <<<"$KLT_INFO")" --arg klt_commit "$(jq -r .git_commit <<<"$KLT_INFO")" \
  --arg klayout "$EXPECTED_KLAYOUT" \
  --argjson supplies "$SUPPLY_JSON" \
  --argjson erc "$(verdict_of "$SCRATCH/erc.summary.json" "$REC/erc.rc")" \
  --argjson check_rc "$(cat "$REC/erc.check.rc")" \
  --argjson cut "$(verdict_of "$REC/control/cut.summary.json" "$REC/control/cut.rc")" \
  --argjson cutwl "$(verdict_of "$REC/control/cutwl.summary.json" "$REC/control/cutwl.rc")" \
  --argjson strap "$(verdict_of "$REC/control/strap.summary.json" "$REC/control/strap.rc")" \
  --argjson rails_intact "$(verdict_of "$REC/control/rails_intact.summary.json" "$REC/control/rails_intact.rc")" \
  --argjson rails_strap "$(verdict_of "$REC/control/rails_strap.summary.json" "$REC/control/rails_strap.rc")" \
  --arg rail_filter "$RAIL_FILTER" --arg reading "$STRAP_READING" --arg expect "$STRAP_EXPECT" \
  --arg cut_x "$(sed -n 's/^ *x_um: //p' "$REC/control/cut.txt")" \
  --arg strap_x "$(sed -n 's/^ *x_um: //p' "$REC/control/strap.txt")" \
  --arg cut_removed "$(sed 's/^   //' "$REC/control/cut.txt")" --arg cutwl_removed "$(sed 's/^   //' "$REC/control/cutwl.txt")" \
  --arg strap_removed "$(sed 's/^   //' "$REC/control/strap.txt")" --argjson rc "$RC" \
  --argjson rails_vdd "$RAILS_VDD" --argjson rails_vss "$RAILS_VSS" --argjson rails_unnamed "$RAILS_UNNAMED" \
  '{top: $top, stream: $stream, stream_sha256: $stream_sha256, spec: $spec, spec_sha256: $spec_sha256,
    klt_version: $klt, klt_git_commit: $klt_commit,
    klayout_version: $klayout, pdk: "ihp-sg13g2", deck: "sg13g2", supplies: $supplies,
    erc: ($erc + {check_exit: $check_rc, deck_content_hash: $deck}),
    cut: ($cut + {x_um: ($cut_x | tonumber), removed: $cut_removed}),
    cut_labelled_west: ($cutwl + {x_um: ($cut_x | tonumber), removed: $cutwl_removed}),
    remove_strap: ($strap + {net: "VDD", x_um: ($strap_x | tonumber), removed: $strap_removed,
      expected: $expect, reading: $reading,
      rail_labels: {vdd: $rails_vdd, vss: $rails_vss, unnamed: $rails_unnamed},
      rails_labelled: {spec_jq_filter: $rail_filter, uncut: $rails_intact, strap_removed: $rails_strap}}),
    verdict: (if $rc == 0 then "pass" else "fail" end)}' \
    --arg deck "$(jq -r '.provenance.deck.content_hash' "$REC/erc.json")" > "$REC/supply-check.json" || exit 2
# The envelope, the snapshots and the committed files must still be one input.
[[ $(jq -r .provenance.input.content_hash "$REC/erc.json") == "sha256:$STREAM_SHA" &&
   $(jq -r .provenance.spec.content_hash "$REC/erc.json") == "sha256:$SPEC_SHA" &&
   $(sha "$STREAM") == "$STREAM_SHA" && $(sha "$SPEC") == "$SPEC_SHA" ]] ||
  { echo "error: $STREAM or $SPEC changed during the run; nothing published" >&2; exit 1; }
# `--check` names the envelope it read: give it the published path.
sed -i "s#$REC/#$OUT/#g" "$REC/erc.check.txt" || exit 2
# -T: rename onto $OUT itself, never into it; rename(2) refuses a non-empty
# directory, so a record another run published meanwhile is not replaced.
mv -T "$REC" "$OUT" 2>/dev/null ||
  { echo "$OUT was written by another run; records are append-only, this run is discarded" >&2; exit 2; }
echo "== supply check written to $OUT: $(jq -r .verdict "$OUT/supply-check.json")"
exit "$RC"
