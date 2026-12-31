#!/usr/bin/env bash
# Negative checks for check-x1y1-route.sh: a supplied empty DEF or GDS path must
# not fall back to the committed file and pass.
set -euo pipefail
layout=$(cd "$(dirname "$0")" && pwd)
check="$layout/check-x1y1-route.sh"
def="$layout/records/20261231-b5bccb6/x1y1/logic_tile_routed.def"
gds="$layout/records/20261224-83b43eb/x1y1/logic_tile_routed.gds"

expect() {
  local want=$1 rc=0
  shift
  "$check" "$@" >/dev/null 2>&1 || rc=$?
  if (( rc != want )); then
    echo "check-x1y1-route.sh $(printf '%q ' "$@"): exit $rc, expected $want" >&2
    exit 1
  fi
}

# The omitted-argument forms still resolve to the committed files.
expect 0
expect 0 "$def"
expect 0 "$def" "$gds"
# Each position, and both, supplied but empty.
expect 2 ""
expect 2 "" "$gds"
expect 2 "$def" ""
expect 2 "" ""
echo "check-x1y1-route self-test: ok"
