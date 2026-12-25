#!/usr/bin/env bash
# Regression for layout/fabric-2x2/run.sh's caller-visible status (PR #193
# review): (1) the README invocation, a repo-relative --tile-record, must give
# every per-tile LVS control a resolvable reference and exit 0; (2) one failed
# per-tile LVS must make the run exit non-zero, keep a parseable summary.json
# that records the failure and the skipped checks explicitly; (3) a nonzero
# fabric `klt erc`, and (4) a failed `klt erc --check`, must each make the run
# exit non-zero (issue #220).
# Usage: KLT="<pinned klt command>" layout/fabric-2x2/check-run-status.sh
# Runs the real flow four times (about a minute each); writes records
# layout/fabric-2x2/records/check-status-{ok,fail,erc,erc-check} and removes them.
set -u
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO="$(git -C "$HERE" rev-parse --show-toplevel)"
cd "$REPO" || exit 2
: "${KLT:?set KLT to the pinned klt command (see layout/fabric-2x2/README.md)}"
TILES=layout/records/20261224-83b43eb
TMP=$(mktemp -d); REC="$HERE/records"
trap 'rm -rf "$TMP" "$REC"/check-status-{ok,fail,erc,erc-check}' EXIT
FAIL=0
ok() { if "${@:2}"; then echo "ok   $1"; else echo "FAIL $1"; FAIL=1; fi; }

# a klt that fails the X1Y1 per-tile LVS with no envelope, everything else real
cat >"$TMP/klt" <<WRAP
#!/usr/bin/env bash
if [[ "\${1:-}" == lvs && "\${2:-}" == *tile-x1y1.lvs.json ]]; then echo "injected failure" >&2; exit 1; fi
exec $KLT "\$@"
WRAP
chmod +x "$TMP/klt"

RECORD_ID=check-status-ok layout/fabric-2x2/run.sh --tile-record "$TILES" >"$TMP/ok.out" 2>&1; rc_ok=$?
ok "repo-relative --tile-record exits 0" test "$rc_ok" -eq 0
ok "all four tile controls match" test "$(jq -r '[.tile_control[].lvs.status] | all(. == "match")' "$REC/check-status-ok/summary.json" 2>/dev/null)" = true

KLT="$TMP/klt" RECORD_ID=check-status-fail layout/fabric-2x2/run.sh --tile-record "$TILES" >"$TMP/fail.out" 2>&1; rc_fail=$?
S="$REC/check-status-fail/summary.json"
ok "one failed tile LVS exits non-zero" test "$rc_fail" -ne 0
ok "summary.json is non-empty and parses" jq -e . "$S" >/dev/null
ok "failed step rc recorded" test "$(jq -r '.exit_codes["tile-x1y1-lvs"]' "$S" 2>/dev/null)" = 1
ok "skipped check recorded explicitly" test "$(jq -r '.check_exit_codes["tile-x1y1-lvs"]' "$S" 2>/dev/null)" = skipped
ok "other tile controls still match" test "$(jq -r '[.tile_control[] | select(.tile != "X1Y1") | .lvs.status] | all(. == "match")' "$S" 2>/dev/null)" = true

# fail only the fabric ERC run (exit 3, a finding), or only its --check
for mode in erc erc-check; do
  cond='"${1:-}" == erc && "${2:-}" != --check'
  [[ $mode == erc-check ]] && cond='"${1:-}" == erc && "${2:-}" == --check'
  cat >"$TMP/klt-$mode" <<WRAP
#!/usr/bin/env bash
if [[ $cond ]]; then echo "injected failure" >&2; exit 3; fi
exec $KLT "\$@"
WRAP
  chmod +x "$TMP/klt-$mode"
  KLT="$TMP/klt-$mode" RECORD_ID="check-status-$mode" layout/fabric-2x2/run.sh --tile-record "$TILES" >"$TMP/$mode.out" 2>&1
  ok "injected $mode failure exits non-zero" test "$?" -ne 0
done
ok "failed ERC rc recorded" test "$(jq -r '.exit_codes.erc' "$REC/check-status-erc/summary.json" 2>/dev/null)" = 3
ok "ERC check skipped explicitly" test "$(jq -r '.check_exit_codes.erc' "$REC/check-status-erc/summary.json" 2>/dev/null)" = skipped
ok "failed ERC --check recorded" test "$(jq -r '.check_exit_codes.erc' "$REC/check-status-erc-check/summary.json" 2>/dev/null)" = 3
exit $FAIL
