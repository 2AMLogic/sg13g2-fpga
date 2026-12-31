#!/usr/bin/env bash
# Exercise the loader's input snapshots in a temporary checkout. The stub
# changes the live inputs only after the drivers have staged them.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/../.."
tree="$(mktemp -d)"
trap 'rm -rf "$tree"' EXIT
git init -q "$tree"
cp --parents flow/{klt-engine-gate.sh,toolchain.json} verification/record-guard.sh \
    layout/pin-plan.py layout/loader/{sweep.sh,pin-plan.py,requests/synthesize.json} \
    measurements/20261228-fabric-2x2-loader/synthesize.json \
    rtl/fabric-2x2/{logic4_cfg_regs,cfg_loader}.v "$tree"
cd "$tree"
export KLT="bash $tree/stub-klt"
cat > stub-klt <<'EOF'
set -eu
case "$1" in
    version) echo '{"version":"stub","git_commit":"stub","klayout_version":"0.30.12"}' ;;
    pdk) echo '{"root":"."}' ;;
    synthesize)
        netlist="$(dirname "$2")/cfg_loader_synth.v"
        cp "$(dirname "$2")/cfg_loader.v" "$netlist"
        if [[ ${CHANGE_SOURCE:-} ]]; then
            echo '// edited during synthesis' >> rtl/fabric-2x2/cfg_loader.v
        fi
        jq -n --arg path "$netlist" '{status:"ok", netlist_path:$path}'
        ;;
    place-and-route) echo '{"status":"ok"}' ;;
    *) exit 1 ;;
esac
EOF

sweep=layout/loader/sweep.sh
build=flow/build/loader-sweep
CHANGE_SOURCE=1 "$sweep" --out stale 85.5 > log 2>&1 && exit 1
grep -q 'synthesis inputs changed' log
[[ ! -e stale ]]
cmp "$build/synth/cfg_loader.v" "$build/synth/cfg_loader_synth.v"
if "$sweep" --collect --out stale 85.5; then exit 1; fi
[[ ! -e stale ]]

# A new sweep must resynthesize, then a second target can reuse that result.
"$sweep" 85.5
cmp rtl/fabric-2x2/cfg_loader.v "$build/synth/cfg_loader_synth.v"
"$sweep" 84 > log
if grep -q 'synthesizing' log; then exit 1; fi
"$sweep" --collect --out current 85.5 84
jq -e 'map(.utilization_pct) == [85.5, 84]' current/sweep.json > /dev/null

# A request that points elsewhere must not be attributed to the saved netlist.
sed -i 's|cfg_loader_synth.v|other.v|' "$build/u84/place-and-route.json"
if "$sweep" --collect --out stale 84; then exit 1; fi
[[ ! -e stale ]]
echo 'test-sweep: PASS'
