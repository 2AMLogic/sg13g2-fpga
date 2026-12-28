#!/usr/bin/env bash
# layout/loader/erc-control.sh -- the supply-check controls on a committed
# loader record (issue #234): `klt erc` with requests/erc-spec.json on three
# scratch copies of the record's stream (erc-negative-control.py): the line
# cut with the stream's own single label per supply, the same cut with each
# supply also labelled at its west end, and one missing strap the mesh hides.
# Writes <record>/control/: each erc's verdict, findings and per-net islands
# (<name>.summary.json) with its exit code, what each copy had removed or
# added and the sha256 of each copy. The copies and the full envelopes (the
# per-gate antenna tables) are scratch and are not committed.
#
# Usage: layout/loader/erc-control.sh <record dir> [--x X_UM]
#   --x X_UM   where to cut (default: the midpoint between the two middle
#              TopMetal1 straps, chosen by erc-negative-control.py)
# Env: KLT=<klt command>, KLT_PY=<python with the pinned KLayout engine>
#      (default uvx --from klayout==<pin> python), PDK_ROOT.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO"
KLT=${KLT:-klt}
KLT_PY=${KLT_PY:-uvx --from klayout==$(jq -r .klayout.version flow/toolchain.json) python}
REC=${1:?a record directory}; shift
[[ -s "$REC/cfg_loader.gds" ]] || { echo "no cfg_loader.gds in $REC" >&2; exit 2; }
X=""
[[ ${1:-} == --x ]] && X=$2
OUT="$REC/control"
[[ -e "$OUT" ]] && { echo "$OUT exists; records are append-only" >&2; exit 2; }
export PDK_ROOT="${PDK_ROOT:-$(jq -r .root <<<"$($KLT pdk find --pdk ihp-sg13g2 --format json)")}"
SCRATCH="$(mktemp -d flow/build/loader-control.XXXXXX)"
trap 'rm -rf "$SCRATCH"' EXIT

run() { # <name> <erc args...>: a failing erc is the point of the controls
    local name=$1 rc=0; shift
    # Only erc's own exit status is captured; errexit stays on for the rest.
    $KLT erc "$@" > "$SCRATCH/$name.json" 2> "$SCRATCH/$name.stderr" || rc=$?
    echo "$rc" > "$SCRATCH/$name.rc"
    # The full envelope is the per-gate antenna table (about 40 MB here, and
    # `--omit-antenna-tables` is refused on a graded run); the record keeps
    # its verdict, findings and per-net islands, not the table.
    jq '{status, erc_status, erc_finding_count, erc_findings, nets, gate_count,
         provenance: {klt_version: .provenance.klt_version, klayout_version: .provenance.klayout_version}}' \
        "$SCRATCH/$name.json" > "$SCRATCH/$name.summary.json"
    rm -f "$SCRATCH/$name.json"
    # A verdict, not a tool error: violations exit 3; a clean supply check
    # exits 0 (or 4 when antenna is not checked).
    jq -e --argjson rc "$rc" '(.erc_findings | type) == "array" and
         ((.erc_status == "clean" and ($rc == 0 or $rc == 4) and (.erc_findings | length) == 0) or
          (.erc_status == "violations" and $rc == 3 and (.erc_findings | length) > 0))' \
        "$SCRATCH/$name.summary.json" > /dev/null || {
        cat "$SCRATCH/$name.stderr" >&2
        echo "error: klt erc on the '$name' copy exited $rc without a valid report; no control written" >&2
        exit 1
    }
    printf '   %s: exit %s, erc_status %s\n' "$name" "$rc" "$(jq -r '.erc_status // "none"' "$SCRATCH/$name.summary.json")"
}
echo "== cutting every supply conductor crossing one line (--cut ${X:-auto}), the stream's own labels"
$KLT_PY "$HERE/erc-negative-control.py" "$REC/cfg_loader.gds" "$SCRATCH/cut.gds" --cut ${X:--1} \
    | sed 's/^/   /' | tee "$SCRATCH/cut.txt"
run cut "$SCRATCH/cut.gds" "$HERE/requests/erc-spec.json" --top cfg_loader --deck sg13g2 --pdk ihp-sg13g2 --format json
echo "== the same cut with each supply labelled at the west end as well (--label-west)"
$KLT_PY "$HERE/erc-negative-control.py" "$REC/cfg_loader.gds" "$SCRATCH/cutwl.gds" --cut ${X:--1} --label-west \
    | sed 's/^/   /' | tee "$SCRATCH/cutwl.txt"
run cutwl "$SCRATCH/cutwl.gds" "$HERE/requests/erc-spec.json" --top cfg_loader --deck sg13g2 --pdk ihp-sg13g2 --format json
jq -e '[.erc_findings[] | select(.rule == "erc.unconnected_net") | .net] | contains(["VDD", "VSS"])' \
    "$SCRATCH/cutwl.summary.json" > /dev/null || {
    echo "error: the labelled cut did not report erc.unconnected_net on VDD and VSS; no control written" >&2
    exit 1
}
echo "== removing one TopMetal1 VDD strap (--remove-strap VDD --index 1)"
$KLT_PY "$HERE/erc-negative-control.py" "$REC/cfg_loader.gds" "$SCRATCH/strap.gds" --remove-strap VDD --index 1 \
    | sed 's/^/   /' | tee "$SCRATCH/strap.txt"
run strap "$SCRATCH/strap.gds" "$HERE/requests/erc-spec.json" --top cfg_loader --deck sg13g2 --pdk ihp-sg13g2 --format json

STAGE="$(mktemp -d "$(dirname "$OUT")/.$(basename "$OUT").staging.XXXXXX")"
for n in cut cutwl strap; do
    cp "$SCRATCH/$n."{summary.json,rc,txt} "$STAGE/"
    [[ -s "$SCRATCH/$n.stderr" ]] && cp "$SCRATCH/$n.stderr" "$STAGE/" || true
done
sha256sum "$REC/cfg_loader.gds" "$SCRATCH/"{cut,cutwl,strap}.gds | sed "s#$SCRATCH/#scratch/#" > "$STAGE/streams.sha256"
jq -n --arg cut "$(cat "$SCRATCH/cut.txt")" --arg cutwl "$(cat "$SCRATCH/cutwl.txt")" --arg strap "$(cat "$SCRATCH/strap.txt")" \
    --arg cut_rc "$(cat "$SCRATCH/cut.rc")" --arg cutwl_rc "$(cat "$SCRATCH/cutwl.rc")" --arg strap_rc "$(cat "$SCRATCH/strap.rc")" \
    --arg cut_status "$(jq -r .erc_status "$SCRATCH/cut.summary.json")" --arg cutwl_status "$(jq -r .erc_status "$SCRATCH/cutwl.summary.json")" \
    --arg strap_status "$(jq -r .erc_status "$SCRATCH/strap.summary.json")" \
    --arg klt "$($KLT version --format json | jq -r .version)" \
    '{klt: $klt, cut: {erc_status: $cut_status, exit: ($cut_rc | tonumber), removed: $cut},
      cut_labelled_west: {erc_status: $cutwl_status, exit: ($cutwl_rc | tonumber), removed: $cutwl},
      remove_strap: {erc_status: $strap_status, exit: ($strap_rc | tonumber), removed: $strap}}' > "$STAGE/control.json"
mv -T "$STAGE" "$OUT"
echo "== control written to $OUT"
