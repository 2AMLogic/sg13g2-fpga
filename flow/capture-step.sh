# flow/capture-step.sh -- shared record capture for the flow and layout
# runners (issue #265). Source it and call capture_step from the runner's own
# step function, which keeps its logging and failure policy.
#
#   capture_step <name> <command...>
#                 run the command (a program or a shell function) with stdout
#                 in $REC/<name>.json and stderr in $REC/<name>.stderr, write
#                 its exit code to $REC/<name>.rc, drop an empty .stderr, and
#                 return the command's exit code unchanged. REC is the
#                 caller's record directory. <name> may hold a subdirectory
#                 that already exists there (control/cut-erc).

# shellcheck shell=bash

capture_step() {
  local name=$1 rc; shift
  "$@" >"$REC/$name.json" 2>"$REC/$name.stderr"; rc=$?
  echo "$rc" >"$REC/$name.rc"
  [[ -s "$REC/$name.stderr" ]] || rm -f "${REC:?}/${name:?}.stderr"
  return "$rc"
}
