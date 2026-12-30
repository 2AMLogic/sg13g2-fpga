#!/usr/bin/env bash
# Replay the record checks without a PDK or simulator.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAYOUT="$HERE/../layout/fabric-2x2-cfgmem"
REC="$LAYOUT/records/20261230-586e220"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fail() { echo "FAIL: $*" >&2; exit 1; }

mkdir -p "$T/verification" "$T/record"
cp "$HERE"/{fabric-2x2-cfgmem.sh,record-guard.sh} "$T/verification/"
for f in fabric_2x2.{gds,gate.spice,lvs.v} {extract,lvs}.json; do
    ln -s "$REC/$f" "$T/record/$f"
done

expect_digest_failure() {
    if "$T/verification/fabric-2x2-cfgmem.sh" --record "$T/record" --out "$T/out" > "$T/log" 2>&1; then
        fail "simulation accepted a stale $1"
    fi
    grep -Fq "differs from $1" "$T/log" || { cat "$T/log" >&2; fail "expected rejection at $1"; }
    [[ ! -e "$T/out" ]] || fail "simulation published a record"
}
# A different, valid stream or SPICE netlist in a copy of the clean record.
TILE="$LAYOUT/../tile-cfgmem/records/20261228-303a5aa/logic_tile_cfg_latch"
ln -sfn "$TILE.gds" "$T/record/fabric_2x2.gds"
expect_digest_failure .provenance.input.content_hash
ln -sfn "$REC/fabric_2x2.gds" "$T/record/fabric_2x2.gds"
ln -sfn "$TILE.gate.spice" "$T/record/fabric_2x2.gate.spice"
expect_digest_failure .netlist_sha256
ln -sfn "$REC/fabric_2x2.gate.spice" "$T/record/fabric_2x2.gate.spice"
# Extraction now agrees with the bytes on disk, but LVS read another layout.
jq '.environment.layout_sha256 = .environment.reference_sha256' "$REC/lvs.json" > "$T/other-lvs.json"
ln -sfn "$T/other-lvs.json" "$T/record/lvs.json"
expect_digest_failure .environment.layout_sha256

# Move just one physical latch enable to the other column, preserving data and Q.
sed '/^X[^ ]* [^ ]* [^ ]* x1y1_cfg\[0\] /s/x1y2_FrameStrobe/x2y2_FrameStrobe/' \
    "$REC/fabric_2x2.gate.spice" > "$T/gate.spice"
rc=0
python3 "$LAYOUT/check-latches.py" "$T/gate.spice" "$REC/fabric_2x2.lvs.v" > "$T/pins.json" || rc=$?
[[ $rc == 3 ]] || fail "expected a latch mismatch, got exit $rc"
jq -e '.latches == 632 and .mismatches == [{
    q: "x1y1_cfg[0]", pin: "GATE", layout: "x2y2_FrameStrobe[4]", reference: "x1y2_FrameStrobe[4]"
}]' "$T/pins.json" >/dev/null || fail "wrong-column gate was not identified by Q"

check_control() {
    jq -es --arg control "$1" -f "$LAYOUT/check-control.jq" "$2" >/dev/null
}
for control in drc lvs supply lanes; do
    envelope="$REC/control-$control.json"
    check_control "$control" "$envelope" || fail "$control rejected its recorded diagnostic"
    if check_control "$control" /dev/null; then fail "$control accepted empty output"; fi
    case "$control" in
        drc) edit='.violations[0].rule = "other"' ;;
        lvs) edit='(.mismatches[] | select(.category == "topology") | .category) = "other"' ;;
        supply) edit='.erc_findings[1].other_net = .erc_findings[0].other_net' ;;
        lanes) edit='.mismatches[0].pin = "GATE"' ;;
    esac
    jq "$edit" "$envelope" > "$T/wrong.json"
    if check_control "$control" "$T/wrong.json"; then fail "$control accepted the wrong finding"; fi
done
echo "fabric-2x2-cfgmem: record and control checks passed"
