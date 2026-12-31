#!/usr/bin/env bash
# Verify the two outputs of the X1Y1 P&R replay against the signed record.
# Optional DEF and GDS arguments let the same check verify a fresh replay.
set -euo pipefail
if (( $# > 2 )); then
  echo "Usage: $0 [DEF [GDS]]" >&2
  exit 2
fi
# An empty argument is a failed replay output, not a request for the default.
for arg in "$@"; do
  if [[ -z "$arg" ]]; then
    echo "$0: empty DEF or GDS path" >&2
    exit 2
  fi
done

layout=$(cd "$(dirname "$0")" && pwd)
signed="$layout/records/20261224-83b43eb/x1y1"
def=${1-"$layout/records/20261231-b5bccb6/x1y1/logic_tile_routed.def"}
gds=${2-"$signed/logic_tile_routed.gds"}

check_input() {
  local file=$1 envelope=$2 expected actual
  expected=$(jq -er '.provenance.input.content_hash' "$envelope")
  actual=$(sha256sum < "$file")
  actual="sha256:${actual%% *}"
  if [[ "$actual" != "$expected" ]]; then
    echo "$file: $actual (expected $expected from $envelope)" >&2
    return 1
  fi
  echo "$(basename "$envelope"): $(basename "$file") $actual"
}

check_input "$def" "$signed/sta.json"
check_input "$def" "$signed/sta-info.json"
check_input "$gds" "$layout/../manifests/item-2.attestation.json"
check_input "$gds" "$signed/extract-parasitics.json"
