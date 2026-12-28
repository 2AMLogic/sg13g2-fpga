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
#   strap   one TopMetal1 VDD strap removed with its vias: the redundancy
#           case the mesh bridges. Must stay clean.
#
# Writes <out>/: erc.json (the uncut envelope), erc.rc, erc.check.{txt,rc}
# (the cheap `klt erc --check` re-hash pass), control/ (each copy's verdict,
# findings and per-net islands with its exit code and what was removed, and
# the sha256 of every stream) and supply-check.json, which binds them. The
# copies and the control envelopes (per-gate antenna tables) are scratch.
#
# Usage: layout/erc-control.sh <stream.gds> <top> <erc-spec.json> <out dir> [--x X_UM] [--strap-index K]
#   <stream.gds>, <erc-spec.json>   committed and repo-relative: the envelope
#                                   records them as given, and `--check`
#                                   re-hashes them in any checkout
#   --x X_UM         where to cut (default: the midpoint between the two
#                    middle TopMetal1 straps, chosen by erc-negative-control.py)
#   --strap-index K  which TopMetal1 VDD strap to remove, from the west
#                    (default 1; the tile has one VDD strap, so 0 there)
# Env: KLT=<klt command>, KLT_PY=<python with the pinned KLayout engine>
#      (default uvx --from klayout==<pin> python), PDK_ROOT.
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
CUT_X=""; STRAP_INDEX=1
while [[ $# -gt 0 ]]; do
  case "$1" in
    --x) CUT_X=$2; shift 2 ;;
    --strap-index) STRAP_INDEX=$2; shift 2 ;;
    *) echo "unknown argument '$1'" >&2; exit 2 ;;
  esac
done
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
PDK_FIND=$($KLT pdk find --pdk ihp-sg13g2 --format json 2>"$KLT_STDERR") || { replay_klt_stderr; exit 2; }
PDK_ROOT=${PDK_ROOT:-$(jq -r '.root // empty' <<<"$PDK_FIND")}
[[ -n "$PDK_ROOT" ]] || { echo "'$KLT pdk find' reported no readable .root" >&2; exit 2; }
export PDK_ROOT

SCRATCH=$(mktemp -d flow/build/supply-check.XXXXXX) || exit 2
trap 'rm -rf "$SCRATCH"; rm -f "$KLT_STDERR"' EXIT
mkdir -p "$OUT/control" || exit 2
ERC_ARGS=(--top "$TOP" --deck sg13g2 --pdk ihp-sg13g2 --format json)
RC=0
fail() { RC=1; echo "error: $*" >&2; }

run_erc() { # <name> <gds> <rc out> <json out>: one klt erc on the pinned spec
  local name=$1 gds=$2 rcf=$3 json=$4 rc=0
  $KLT erc "$gds" "$SPEC" "${ERC_ARGS[@]}" > "$json" 2> "$SCRATCH/$name.stderr" || rc=$?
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
  $KLT_PY "$NEG" "$STREAM" "$SCRATCH/$name.gds" "$@" | sed 's/^/   /' | tee "$OUT/control/$name.txt" || {
    set +o pipefail; echo "error: erc-negative-control.py failed on the '$name' copy" >&2; exit 1; }
  set +o pipefail
}
# verdict_of <summary> <rc file>: the per-control record
verdict_of() {
  jq --arg rc "$(cat "$2")" '{exit: ($rc | tonumber), erc_status, erc_finding_count, findings: .erc_findings, nets}' "$1"
}

echo "== erc: the stream, uncut ($STREAM, $SPEC)"
run_erc erc "$STREAM" "$OUT/erc.rc" "$OUT/erc.json"
$KLT erc --check "$OUT/erc.json" > "$OUT/erc.check.txt" 2>&1; echo $? > "$OUT/erc.check.rc"
echo "   --check: exit $(cat "$OUT/erc.check.rc")"
summarize "$OUT/erc.json" > "$SCRATCH/erc.summary.json"
clean "$SCRATCH/erc.summary.json" || fail "the uncut stream is not clean under $SPEC: $(jq -c '{rules: [.erc_findings[].rule], unlabelled: [.nets[] | select((.unlabelled_islands // 0) != 0) | {name, unlabelled_islands}]}' "$SCRATCH/erc.summary.json")"
[[ $(cat "$OUT/erc.check.rc") -eq 0 ]] || fail "klt erc --check did not reproduce $OUT/erc.json"

echo "== cut: every supply conductor crossing one line (--cut ${CUT_X:-auto}), the stream's own labels"
generate cut --cut "${CUT_X:--1}"
run_erc cut "$SCRATCH/cut.gds" "$OUT/control/cut.rc" "$SCRATCH/cut.json"
summarize "$SCRATCH/cut.json" > "$OUT/control/cut.summary.json"; rm -f "$SCRATCH/cut.json"
split "$OUT/control/cut.summary.json" '["erc.unlabelled_conductor", "erc.unconnected_net"]' ||
  fail "the cut did not report erc.unlabelled_conductor or erc.unconnected_net on every supply"

echo "== the same cut with each supply labelled at the west end as well (--label-west)"
generate cutwl --cut "${CUT_X:--1}" --label-west
run_erc cutwl "$SCRATCH/cutwl.gds" "$OUT/control/cutwl.rc" "$SCRATCH/cutwl.json"
summarize "$SCRATCH/cutwl.json" > "$OUT/control/cutwl.summary.json"; rm -f "$SCRATCH/cutwl.json"
split "$OUT/control/cutwl.summary.json" '["erc.unconnected_net"]' ||
  fail "the west-labelled cut did not report erc.unconnected_net on every supply"

echo "== removing one TopMetal1 VDD strap (--remove-strap VDD --index $STRAP_INDEX)"
generate strap --remove-strap VDD --index "$STRAP_INDEX"
run_erc strap "$SCRATCH/strap.gds" "$OUT/control/strap.rc" "$SCRATCH/strap.json"
summarize "$SCRATCH/strap.json" > "$OUT/control/strap.summary.json"; rm -f "$SCRATCH/strap.json"
clean "$OUT/control/strap.summary.json" || fail "one removed strap is not bridged by the mesh: $(jq -c '[.erc_findings[].rule]' "$OUT/control/strap.summary.json")"

for n in cut cutwl strap; do
  [[ -s "$SCRATCH/$n.stderr" ]] && cp "$SCRATCH/$n.stderr" "$OUT/control/" || true
done
sha256sum "$STREAM" "$SCRATCH/"{cut,cutwl,strap}.gds | sed "s#$SCRATCH/#scratch/#" > "$OUT/control/streams.sha256"

KLT_INFO=$($KLT version --format json) || exit 2
jq -n \
  --arg top "$TOP" --arg stream "$STREAM" --arg spec "$SPEC" \
  --arg stream_sha256 "sha256:$(sha256sum "$STREAM" | cut -d' ' -f1)" \
  --arg spec_sha256 "sha256:$(sha256sum "$SPEC" | cut -d' ' -f1)" \
  --arg klt "$(jq -r .version <<<"$KLT_INFO")" --arg klt_commit "$(jq -r .git_commit <<<"$KLT_INFO")" \
  --arg klayout "$EXPECTED_KLAYOUT" \
  --argjson supplies "$SUPPLY_JSON" \
  --argjson erc "$(verdict_of "$SCRATCH/erc.summary.json" "$OUT/erc.rc")" \
  --argjson check_rc "$(cat "$OUT/erc.check.rc")" \
  --argjson cut "$(verdict_of "$OUT/control/cut.summary.json" "$OUT/control/cut.rc")" \
  --argjson cutwl "$(verdict_of "$OUT/control/cutwl.summary.json" "$OUT/control/cutwl.rc")" \
  --argjson strap "$(verdict_of "$OUT/control/strap.summary.json" "$OUT/control/strap.rc")" \
  --arg cut_x "$(sed -n 's/^ *x_um: //p' "$OUT/control/cut.txt")" \
  --arg strap_x "$(sed -n 's/^ *x_um: //p' "$OUT/control/strap.txt")" \
  --arg cut_removed "$(sed 's/^   //' "$OUT/control/cut.txt")" --arg cutwl_removed "$(sed 's/^   //' "$OUT/control/cutwl.txt")" \
  --arg strap_removed "$(sed 's/^   //' "$OUT/control/strap.txt")" --argjson rc "$RC" \
  '{top: $top, stream: $stream, stream_sha256: $stream_sha256, spec: $spec, spec_sha256: $spec_sha256,
    klt_version: $klt, klt_git_commit: $klt_commit,
    klayout_version: $klayout, pdk: "ihp-sg13g2", deck: "sg13g2", supplies: $supplies,
    erc: ($erc + {check_exit: $check_rc, deck_content_hash: $deck}),
    cut: ($cut + {x_um: ($cut_x | tonumber), removed: $cut_removed}),
    cut_labelled_west: ($cutwl + {x_um: ($cut_x | tonumber), removed: $cutwl_removed}),
    remove_strap: ($strap + {net: "VDD", x_um: ($strap_x | tonumber), removed: $strap_removed}),
    verdict: (if $rc == 0 then "pass" else "fail" end)}' \
    --arg deck "$(jq -r '.provenance.deck.content_hash' "$OUT/erc.json")" > "$OUT/supply-check.json" || exit 2
echo "== supply check written to $OUT: $(jq -r .verdict "$OUT/supply-check.json")"
exit "$RC"
