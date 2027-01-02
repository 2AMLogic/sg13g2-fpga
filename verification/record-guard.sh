# verification/record-guard.sh -- shared guards for verification and layout
# drivers. Source this file to define the functions. Locking needs flock
# (util-linux) and publication needs GNU mv.

# check_fixtures <dir> <name>...: match each name in the second field of
# <dir>/PROVENANCE.txt. Keep all matches so even identical duplicate entries
# fail the comparison with a single digest.
check_fixtures() {
    local dir=$1 name want got
    shift
    for name in "$@"; do
        if ! want="$(awk -v n="$name" '$2 == n { print $1 }' "$dir/PROVENANCE.txt")" ||
            [[ -z "$want" ]] ||
            ! got="$(sha256sum -- "$dir/$name")" ||
            [[ "${got%% *}" != "$want" ]]; then
            echo "error: $dir/$name differs from its PROVENANCE.txt sha256" >&2
            return 1
        fi
    done
}

# scratch_lock <lockfile>: hold <lockfile> for the life of the calling shell,
# or fail at once if another run holds it. Call before touching the scratch
# directories it covers; the lock file must lie outside them.
scratch_lock() {
    mkdir -p "$(dirname "$1")"
    exec 9>>"$1"
    flock -n 9 || { echo "error: another run in this worktree holds $1; not touching its scratch files" >&2; return 1; }
}

# record_stage <out>: print a new, empty staging directory beside <out>, to be
# filled and then handed to record_publish.
record_stage() {
    local out=${1%/} stage
    mkdir -p "$(dirname "$out")"
    stage="$(mktemp -d "$(dirname "$out")/.$(basename "$out").staging.XXXXXX")" || return 1
    chmod 755 "$stage"
    printf '%s\n' "$stage"
}

# record_publish <stage> <out>: rename the complete record into place. The
# rename is atomic and replaces only an absent or empty <out>, so of two runs
# naming one destination exactly one publishes; the other fails, its staging
# directory removed, and the published files are untouched.
record_publish() {
    mv -T -- "$1" "${2%/}" 2>/dev/null && return 0
    rm -rf -- "$1"
    echo "error: cannot publish to $2 (it is no longer empty or absent); records are append-only" >&2
    return 1
}
