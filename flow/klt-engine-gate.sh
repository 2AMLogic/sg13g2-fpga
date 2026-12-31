# flow/klt-engine-gate.sh -- shared KLayout preflight for the flow and layout
# runners. Source it and call the gates for the engines the runner uses.
#
#   klt_engine_gate <wrapper invocation>
#                 probe the selected $KLT and exit 2 from the calling script,
#                 replaying the probe's stderr, unless its resolved engine is
#                 the .klayout.version pin in flow/toolchain.json. The
#                 mismatch diagnostic tells the user to rerun <wrapper
#                 invocation> with the pinned KLT; a runner that is exec'd by
#                 its wrappers cannot read it from $0.
#
#   klt_python_gate
#                 after klt_engine_gate succeeds, resolve KLT_PY (default
#                 uvx --from klayout==<pin> python) and check its binding
#                 against the same pin before using it for layout work.
#
# On success the caller keeps EXPECTED_KLAYOUT (the pin), KLT_STDERR (a
# scratch file, removed on exit) and replay_klt_stderr (print that file,
# indented, to stderr) for the commands it runs next, such as the fabric
# runner's Python-binding check and `klt pdk find`.
#
# Every command in the gate must exit 0 before the versions are compared: a
# probe that fails after printing the pinned version, a probe whose JSON is
# followed by unparsable text, or a corrupted pin file would otherwise pass
# the comparison on stale output (issue #130 review). Each command's stderr
# goes to the scratch file, kept separate from the stdout JSON the jq reads
# parse, and is replayed at every gate stop (issue #134): klt's own reason
# must reach the caller next to the runner's one-line diagnostic, not be
# swallowed by a redirect.

# shellcheck shell=bash

KLAYOUT_PIN_FILE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/toolchain.json"

replay_klt_stderr() { sed 's/^/  klt> /' "$KLT_STDERR" >&2; }

klt_engine_gate() { # <wrapper invocation> [KLT_ECO]
  local probe resolved rc read_rc release
  EXPECTED_KLAYOUT=$(jq -r '.klayout.version // empty' "$KLAYOUT_PIN_FILE" 2>/dev/null)
  local pin_rc=$?
  KLT_STDERR=$(mktemp)
  trap 'rm -f "$KLT_STDERR"' EXIT
  probe=$($KLT version --format json 2>"$KLT_STDERR")
  rc=$?
  resolved=$(jq -r '.klayout_version // empty' <<<"$probe" 2>/dev/null)
  read_rc=$?
  if [[ $pin_rc -ne 0 || -z "$EXPECTED_KLAYOUT" ]]; then
    replay_klt_stderr
    echo "cannot read .klayout.version from $KLAYOUT_PIN_FILE; klayout engine pin unknown" >&2
    exit 2
  elif [[ $rc -ne 0 ]]; then
    replay_klt_stderr
    echo "klayout engine probe failed: '$KLT version --format json' exited $rc (required: $EXPECTED_KLAYOUT per flow/toolchain.json)" >&2
    exit 2
  elif [[ $read_rc -ne 0 || -z "$resolved" ]]; then
    replay_klt_stderr
    echo "klayout engine probe failed: '$KLT version --format json' reported no .klayout_version (required: $EXPECTED_KLAYOUT per flow/toolchain.json)" >&2
    exit 2
  elif [[ "$resolved" != "$EXPECTED_KLAYOUT" ]]; then
    replay_klt_stderr
    if [[ ${2:-} == KLT_ECO ]]; then
      echo "klayout engine mismatch in KLT_ECO: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed $resolved. Select the pinned engine for the ECO command and rerun $1" >&2
      exit 2
    fi
    # Only the recovery hint needs the tag, so it is read here: an unreadable
    # tag leaves a placeholder and never changes the gate's verdict.
    release=$(jq -r '.["klayout-tools"].release // empty' "$KLAYOUT_PIN_FILE" 2>/dev/null) || release=
    echo "klayout engine mismatch: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed $resolved. Select the pinned engine in the environment and rerun your original wrapper with it, e.g.
  KLT=\"uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@${release:-<klayout-tools.release>} --with klayout==$EXPECTED_KLAYOUT klt\" $1 (flow/README.md)" >&2
    exit 2
  fi
}

klt_python_gate() {
  local resolved rc=0
  KLT_PY=${KLT_PY:-uvx --from klayout=="$EXPECTED_KLAYOUT" python}
  resolved=$($KLT_PY -c 'import klayout; print(klayout.__version__)' 2>"$KLT_STDERR") || rc=$?
  if (( rc != 0 )); then
    replay_klt_stderr
    echo "klayout engine probe failed in KLT_PY: '$KLT_PY' exited $rc (required: $EXPECTED_KLAYOUT per flow/toolchain.json)" >&2
    exit 2
  elif [[ "$resolved" != "$EXPECTED_KLAYOUT" ]]; then
    replay_klt_stderr
    echo "klayout engine mismatch in KLT_PY: required $EXPECTED_KLAYOUT (flow/toolchain.json), observed '${resolved:-none}'" >&2
    exit 2
  fi
}
