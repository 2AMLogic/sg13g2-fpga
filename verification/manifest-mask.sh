#!/usr/bin/env bash
# verification/manifest-mask.sh -- the shared checkout-path mask rule,
# duplicate-name guard and generator-log normalizer for the generation drivers
# (issues #122, #183).
#
# Both drivers (verification/fabric-2x2.sh, verification/fabulous-generation.sh)
# carried byte-identical copies of the mask declaration, and the #107 drift
# class -- the same rule spelled twice, one copy edited and one missed -- is
# exactly what untyped duplication invites. This helper is the single
# declaration. It deliberately shares only the provably identical pieces:
#
# - the mask rule (HOSTPATHS, PATHMASK, mask_paths): rewrite every
#   checkout/host-absolute path prefix to a placeholder, most specific first;
# - the duplicate-name guard (assert_no_duplicate_names): a generated-file
#   manifest must never list one file twice -- once path-dependent raw, once
#   masked -- because the drivers' sort is deliberately not `sort -u`
#   (issue #107);
# - the generator-log normalizer (normalize_generator_log): ANSI stripped,
#   path mask applied, the tile-name list on each `Generating tile` line
#   sorted, then sorted unique. The two copies of this pipeline were
#   byte-identical as well (issue #183). What differs between the records is
#   the evidence policy, and that stays with each driver: G1 passes its three
#   documented line deletions as arguments, G2 passes none and keeps the
#   tool-probe lines as tool-resolution evidence.
#
# Each driver keeps its own masked-set declaration and its own find/hash loop:
# G2 hashes two directories ($GENDIR and $PNRDIR) and prefixes its derived
# names, G1 hashes one and its names are its paths. One emit_manifest signature
# over both would carry a parameter only one caller uses (issue #122).
#
# Usage, from a driver that has already computed its paths:
#   source "$REPO/verification/manifest-mask.sh"
#   manifest_mask_init "$REPO" "$OSS" "$VENV" "$GENDIR"
#   normalize_generator_log [-e <sed expr>]... < raw.log > normalized.log
# The init is explicit -- taking the repo/suite/venv/project paths as
# arguments -- because the implicit-global form is the shape that let the two
# copies drift in the first place. $HOME is read from the environment, as in
# the drivers this replaces. Sourcing is safe under `set -euo pipefail`: the
# file only defines functions and constants.
#
# Not under verification/common/: that directory is the vendored mirror of the
# master's test tree, pinned by reuse.lock.json. This is a repo-local helper.

# Set the mask rule for one checkout. <repo> is the checkout root, <oss> the
# pinned OSS CAD Suite tree, <venv> the pinned FABulous venv and <gendir> the
# driver's generated project tree -- <gendir> is masked first (most specific:
# it lives under <repo>), then <oss>/<venv>/<repo>, then $HOME when set.
# After init, HOSTPATHS and PATHMASK are exported to the caller's scope (the
# log normalizers spread them into their own sed invocations) and mask_paths
# applies the full rule.
manifest_mask_init() {
    local repo="$1" oss="$2" venv="$3" gendir="$4"
    HOSTPATHS=(-e "s#$oss#<oss-cad-suite>#g" -e "s#$venv#<fab-venv>#g" -e "s#$repo#<repo>#g")
    if [[ -n "${HOME:-}" ]]; then
        HOSTPATHS+=(-e "s#$HOME#<home>#g")
    fi
    PATHMASK=(-e "s#$gendir#<project>#g" "${HOSTPATHS[@]}")
    return 0
}

# The path rewrites proper, shared by the log normalizers and by the masked
# hashing. Content rewrites only; never applied to a binary -- the hashed
# masked set is the explicit allowlist at each driver's hashing site.
mask_paths() { sed "${PATHMASK[@]}"; }

# Normalize a FABulous generator log as both records document it: ANSI
# escapes stripped, the path mask applied, the tile-name list on every
# `INFO | Generating tile <names>` line sorted (FABulous 2.2.0 emits the
# names in hash order, so without this the log is not reproducible run to
# run), then the whole log sorted unique. Reads stdin, writes stdout; needs
# manifest_mask_init first. The arguments are passed to the sed stage verbatim,
# after the path mask: complete `-e <expr>` pairs, the shape the drivers
# already spell their sed arrays in, so a driver can drop the lines its own
# record documents away. One pipeline for both drivers: a change to the
# tile-line grammar or the ordering is made here once, and cannot make the
# two records disagree (issue #183).
normalize_generator_log() {
    sed -e 's/\x1b\[[0-9;]*m//g' "${PATHMASK[@]}" "$@" \
    | awk '
        /^INFO \| Generating tile / {
            n = split($0, f, " ")
            # fields 1..4 are "INFO | Generating tile"; 5..n are tile names
            if (n > 5) {
                for (i = 5; i <= n; i++) t[i - 4] = f[i]
                m = n - 4
                for (i = 1; i < m; i++) for (j = i + 1; j <= m; j++)
                    if (t[i] > t[j]) { s = t[i]; t[i] = t[j]; t[j] = s }
                line = "INFO | Generating tile"
                for (i = 1; i <= m; i++) line = line " " t[i]
                print line; next
            }
        }
        { print }
    ' \
    | LC_ALL=C sort -u
}

# Assert one written generated-file manifest lists no filename twice (a raw
# list and the masked declaration both covering a file). Names are parsed
# against sha256sum's two-space separator, so a space inside a filename does
# not misalign the extracted field.
assert_no_duplicate_names() {
    local manifest="$1" dup
    dup="$(awk -F'  ' '{print $2}' "$manifest" | LC_ALL=C sort | uniq -d)"
    if [[ -n "$dup" ]]; then
        echo "error: generated-files manifest lists a file more than once:" >&2
        while IFS= read -r line; do echo "       duplicated: $line" >&2; done <<< "$dup"
        echo "       a raw list and the masked declaration both cover it; the masked" >&2
        echo "       hash would sit beside a path-dependent raw hash (issue #107)" >&2
        return 1
    fi
    return 0
}
