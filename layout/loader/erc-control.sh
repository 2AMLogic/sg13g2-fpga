#!/usr/bin/env bash
# layout/loader/erc-control.sh -- the supply-check controls on a committed
# loader record (issue #234): `klt erc` with requests/erc-spec.json on two
# scratch copies of the record's stream (erc-negative-control.py), one whose
# supplies must be reported split and one whose missing strap the mesh hides.
# Writes <record>/control/: the two envelopes with their exit codes, what each
# copy had removed and the sha256 of each copy. The copies themselves are
# scratch and are not committed.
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

run() { # <name> <erc args...>
    local name=$1 rc; shift
    $KLT erc "$@" > "$SCRATCH/$name.json" 2> "$SCRATCH/$name.stderr"; rc=$?
    echo "$rc" > "$SCRATCH/$name.rc"
    printf '   %s: exit %s, erc_status %s\n' "$name" "$rc" "$(jq -r '.erc_status // "none"' "$SCRATCH/$name.json")"
}
echo "== cutting every supply conductor crossing one line (--cut ${X:-auto})"
$KLT_PY "$HERE/erc-negative-control.py" "$REC/cfg_loader.gds" "$SCRATCH/cut.gds" --cut ${X:--1} \
    | sed 's/^/   /' | tee "$SCRATCH/cut.txt"
run cut "$SCRATCH/cut.gds" "$HERE/requests/erc-spec.json" --top cfg_loader --deck sg13g2 --pdk ihp-sg13g2 --format json
echo "== removing one TopMetal1 VDD strap (--remove-strap VDD --index 1)"
$KLT_PY "$HERE/erc-negative-control.py" "$REC/cfg_loader.gds" "$SCRATCH/strap.gds" --remove-strap VDD --index 1 \
    | sed 's/^/   /' | tee "$SCRATCH/strap.txt"
run strap "$SCRATCH/strap.gds" "$HERE/requests/erc-spec.json" --top cfg_loader --deck sg13g2 --pdk ihp-sg13g2 --format json

STAGE="$(mktemp -d "$(dirname "$OUT")/.$(basename "$OUT").staging.XXXXXX")"
mkdir "$STAGE"
for n in cut strap; do
    cp "$SCRATCH/$n."{json,rc,txt} "$STAGE/"
    [[ -s "$SCRATCH/$n.stderr" ]] && cp "$SCRATCH/$n.stderr" "$STAGE/" || true
done
sha256sum "$REC/cfg_loader.gds" "$SCRATCH/cut.gds" "$SCRATCH/strap.gds" | sed "s#$SCRATCH/#scratch/#" > "$STAGE/streams.sha256"
jq -n --arg cut "$(cat "$SCRATCH/cut.txt")" --arg strap "$(cat "$SCRATCH/strap.txt")" \
    --arg cut_rc "$(cat "$SCRATCH/cut.rc")" --arg strap_rc "$(cat "$SCRATCH/strap.rc")" \
    --arg cut_status "$(jq -r .erc_status "$SCRATCH/cut.json")" --arg strap_status "$(jq -r .erc_status "$SCRATCH/strap.json")" \
    --arg klt "$($KLT version --format json | jq -r .version)" \
    '{klt: $klt, cut: {erc_status: $cut_status, exit: ($cut_rc | tonumber), removed: $cut},
      remove_strap: {erc_status: $strap_status, exit: ($strap_rc | tonumber), removed: $strap}}' > "$STAGE/control.json"
mv -T "$STAGE" "$OUT"
echo "== control written to $OUT"
