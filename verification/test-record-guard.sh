#!/usr/bin/env bash
# verification/test-record-guard.sh -- committed regression test for
# verification/record-guard.sh and its use by the fabric and layout drivers:
# a run that finds the scratch lock held declines before touching scratch
# files, and of two runs publishing to one destination only one succeeds and
# its record stays intact.
#
# Needs bash, coreutils, flock and git: the drivers run in a temp tree
# and stop before any EDA tool, PDK or fixture is read.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
fail() { echo "test-record-guard: FAIL: $*" >&2; exit 1; }
# shellcheck source=verification/record-guard.sh
source "$SCRIPT_DIR/record-guard.sh"

mkdir -p "$T/verification" "$T/flow/build"
cp "$SCRIPT_DIR/record-guard.sh" "$T/verification/"
for name in gatelevel loader; do
    cp "$SCRIPT_DIR/fabric-2x2-$name.sh" "$T/verification/"
    mkdir -p "$T/flow/build/loader" "$T/flow/build/fabric-2x2-$name"
    echo active > "$T/flow/build/loader/active"
    echo active > "$T/flow/build/fabric-2x2-$name/active"
    (
        scratch_lock "$T/flow/build/fabric-2x2-$name.lock" || exit 1
        rc=0
        bash "$T/verification/fabric-2x2-$name.sh" --out "$T/record-$name" > "$T/$name.log" 2>&1 || rc=$?
        [[ $rc -eq 1 ]] && grep -q 'another run in this worktree holds' "$T/$name.log"
    ) || { cat "$T/$name.log" >&2; fail "$name did not decline while the lock was held"; }
    [[ -f "$T/flow/build/loader/active" && -f "$T/flow/build/fabric-2x2-$name/active" && ! -e "$T/record-$name" ]] \
        || fail "$name touched files while the lock was held"
done

# A layout launched from its own directory must contend with the bench for
# the worktree's lock, before it can clear the shared build.
git init -q "$T"
for name in loader fabric-2x2-cfgmem; do
    mkdir -p "$T/layout/$name" "$T/flow/build/$name"
    echo active > "$T/flow/build/$name/active"
    cp "$SCRIPT_DIR/../layout/$name/run.sh" "$T/layout/$name/"
    (
        scratch_lock "$T/flow/build/$name.lock" || exit 1
        cd "$T/layout/$name" || exit 1
        if RECORD_ID=contender bash run.sh > "$T/layout.log" 2>&1; then exit 1; fi
        grep -Fq "another run in this worktree holds flow/build/$name.lock" "$T/layout.log"
    ) || { cat "$T/layout.log" >&2; fail "$name layout did not take the worktree lock"; }
    [[ "$(cat "$T/flow/build/$name/active")" == active && ! -e "$T/layout/$name/records/contender" ]] \
        || fail "$name layout touched scratch or its record"
done

# Replay must reject an input that would be removed during cleanup, even
# when named through a symlink outside the run directory.
input="$T/flow/build/fabric-2x2-loader/from-route.v"
echo routed > "$input"
ln -s "$input" "$T/alias.v"
for netlist in "$input" "$T/alias.v"; do
    if bash "$T/verification/fabric-2x2-loader.sh" --netlist "$netlist" > "$T/replay.log" 2>&1; then
        fail "replay accepted an overlapping input"
    fi
    grep -q 'must be outside flow/build/fabric-2x2-loader' "$T/replay.log" || fail "replay refused for the wrong reason"
    [[ "$(cat "$input")" == routed ]] || fail "replay changed the input"
done

# Both stages exist before either publishes: the overlap the up-front
# emptiness check cannot see. Once for an absent destination, once for an
# empty one.
mkdir "$T/empty"
for out in "$T/absent/record" "$T/empty"; do
    a="$(record_stage "$out")"
    b="$(record_stage "$out/")"
    [[ "$a" != "$b" ]] || fail "two runs got one staging directory"
    mkdir "$a/logs" "$b/logs"
    echo first > "$a/env.txt"
    echo second > "$b/env.txt"
    record_publish "$a" "$out" || fail "the first publish to $out failed"
    if record_publish "$b" "$out/" 2> "$T/publish.log"; then fail "a second publish to $out succeeded"; fi
    grep -q 'append-only' "$T/publish.log" || fail "the refusal did not say why"
    [[ "$(cat "$out/env.txt")" == first && "$(ls -A "$out" | sort | tr '\n' ' ')" == "env.txt logs " && -z "$(ls -A "$out/logs")" ]] \
        || fail "the published record at $out was altered"
    [[ ! -e "$a" && ! -e "$b" ]] || fail "a staging directory was left behind"
done
echo "test-record-guard: PASS"
