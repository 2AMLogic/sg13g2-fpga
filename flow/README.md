# flow/ — digital toolchain bring-up

Pins and a smoke run of the `klt` digital flow on IHP SG13G2 / `sg13g2_stdcell`,
made before any tile work (issue #5). The smoke design (`smoke/counter.v`, an
8-bit counter with a synchronous reset) is a throwaway fixture. It is not the
tile, does not use FABulous, and decides nothing about routing layers, the
corner set or the clock (those are #2). **Nothing from this run may be cited
in a block manifest or the spec.**

| File | Pins |
|---|---|
| `pdk.json` | IHP-Open-PDK `v0.3.0`, full commit `5cccb161…bdca9e`, `sg13g2_stdcell` |
| `toolchain.json` | klayout-tools `v0.10.9` (the `signoff.yml` pin), Yosys, OpenROAD, KLayout, Icarus |

**How the pins were established.** `klt pdk find` reports only a stamp
(`fetched:0.3.0`), not a commit, and the local bundle has no git metadata, so
the PDK commit is the one the upstream tag `v0.3.0` points at
(`git ls-remote`). The local bundle's sha256 is recorded beside it, but the
bundle cannot be proven to equal that commit (klayout-tools#3786). The klt
pin was first taken from the host install's `uv-receipt.toml`, then bumped
for issue #14 to the commit containing klayout-tools#3887
(`io.pin_constraints`), then the `v0.9.0` (issue #99) and `v0.10.0` (issue
#79) release tags, and is now the `v0.10.9` release tag, which carries
`power.straps[].extend_to_boundary` (klayout-tools#9946) — the same
commit as the `.github/workflows/signoff.yml` pin, which is the only place
the full SHA lives (`manifests/README.md`, Rules).

## Cold start

From a clean clone, with the SG13G2 PDK installed (`klt pdk find --pdk
ihp-sg13g2` resolves it) and `yosys`, `openroad`, `jq` on `PATH`:

```bash
flow/smoke/run.sh [--pdk-root <dir containing ihp-sg13g2/>]
# or, against the pinned klt without touching the host install:
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" flow/smoke/run.sh
```

The `--with klayout==0.30.12` constraint selects the pinned KLayout engine in
the same disposable environment as the tool; `flow/klt-engine-gate.sh`
enforces it for every runner (`flow/klt-flow.sh` and
`layout/fabric-2x2/run.sh` both source it): before PDK discovery or any
record/build write it probes the selected `KLT` (`klt version --format json`)
and compares the **resolved** `.klayout_version` against `toolchain.json`'s
`.klayout.version` pin. A mismatch or an unreadable probe exits nonzero,
naming the required and observed versions (or saying the probe failed), and
no record directory or `flow/build/` output is touched. Every command in the
gate must exit 0 before the versions are compared: a probe that fails *after*
printing the pinned version, or one whose JSON is followed by unparsable
text, is rejected like an unreadable probe, and so is a `toolchain.json` that
`jq` cannot fully parse.
`flow/check-engine-gate.sh` runs these cases (plus the mismatch and a
valid-probe control) against the smoke, tile and fabric wrappers with a stub
`KLT` — no PDK or tools needed — asserting each rejection exits 2 before PDK
discovery, with no record directory created and `flow/build/` untouched; for
the fabric wrapper it also asserts that a failed `KLT` probe stops the run
before its Python-binding check (`KLT_PY`) runs, and covers that check's own
mismatch and failure. On a mismatch the message names the `KLT=` assignment
to set and says to rerun the wrapper that was invoked (`FLOW_WRAPPER`, which
`layout/run.sh` sets); do not run `flow/klt-flow.sh` directly (it is not
runnable without the wrapper's variables).

**Record attribution across the engine change.** Each envelope's
`provenance.klayout_version` (with `klayout_version_mismatch: true` where it
disagreed with the pin) identifies the engine that actually produced it.
Record `20261118-c1e517b` ran on 0.30.13 against the 0.30.12 pin; its DRC
(`clean`, 0 violations) and LVS (`match`) verdicts stand, but detailed report
counts (deck content hash, `rules_skipped`, `category_counts`) are only
comparable within one engine — account for the 0.30.12 → 0.30.13 change when
comparing against the 0.30.12 records. See
[`measurements/20261118-tile-period-rerun.md`](../measurements/20261118-tile-period-rerun.md).

The script writes a new `flow/smoke/records/<UTC date>-<short HEAD>/` (it
refuses to overwrite one; records are append-only evidence) containing one
envelope per step, `<step>.rc` with its exit code, and `<step>.not-run` with a
reason for any step that could not run. Scratch output goes to `flow/build/`
(see below). The runner saves the record before returning the first failed
step or consistency check's exit code. A clean connectivity ERC with antenna
`not_checked` keeps its raw exit code 4 in the record and allows the flow to
succeed. Single local `klt` runs only; no corner or Monte Carlo grids.

Both `flow/smoke/run.sh` and `layout/run.sh` are thin wrappers that set the per-design
variables (top, sources, request/record dirs, STA on/off) and run the shared runner
`flow/klt-flow.sh`; since issue #190 `layout/run.sh` takes the abutment position it
lays the tile out for and passes that position's place-and-route request and record
subdirectory along (`FLOW_PNR_REQ`, `FLOW_RECORD_SUBDIR`, both optional and empty by
default).

Two environment traps found while bringing this up, both handled in `flow/klt-flow.sh`:

- `~/.local/bin/openroad` is a docker wrapper that mounts only `$PWD` and the
  PDK root. Run from the repo root, and export `PDK_ROOT` explicitly: with it
  unset the wrapper calls a bare `klt pdk find`, which resolved `gf180mcuA`
  on this host, so the container could not read the SG13G2 Liberty files.
- Envelope paths are absolute strings for `place-and-route` and repo-relative
  objects for `synthesize`/`sta`; `run.sh` accepts both. Records therefore
  embed the absolute path of the worktree they were produced in.

## What each step proves

| Step | Request / command | What it proves | Result in `records/20261017-813553e/` |
|---|---|---|---|
| `synthesize` | `synthesize.json` | Yosys + ABC map RTL onto `sg13g2_stdcell` at the typ 1.20 V 25 °C Liberty | ok, 36 cells, 642.3 µm² |
| `place-and-route` | `place-and-route.json` | OpenROAD floorplan → place → CTS → route with a PDN (`power.preset: "sg13g2"`) reaches `route`, and the DEF is merged to GDS | ok, `stage_reached: route`, route DRC 0, antenna 0, 2411.8 µm² die |
| `drc` | `klt drc --deck sg13g2` | The routed GDS passes the curated SG13G2 deck (deck coverage below) | clean, 0 violations |
| `extract` + `lvs` | `lvs.json` | Layout (std cells abstracted as black boxes, `--def-net-names`) matches the as-built gate-level netlist | `status: match`, `power_connectivity.status: match` |
| `erc` | `erc-spec.json` | Connectivity ERC on the routed GDS | `erc_status: clean`; antenna `status: not_checked`, exit 4 (below) |
| `sta` | `sta.json` | OpenSTA times the routed DEF, ideal clock, at one typical corner | ok, WNS +9.115 ns, hold +0.266 ns at a placeholder 10 ns clock |

Notes per step:

- **LVS reference.** The reference is `place-and-route`'s `verilog_path` (the
  as-built netlist, CTS buffers and antenna diodes included), not the
  pre-CTS `synthesize` netlist, because the layout contains the CTS buffer.
  `mismatch_count: 2` is two `severity: warning` disclosures (power-only
  fill cells pruned; 10 top-level pins anchored by name), not mismatches.
- **DRC coverage block** (verbatim from `drc.json`; the other 43 rules are in
  `rules_checked`):

  ```json
  "layers_in_stream_without_rules": ["8/2","8/25","10/2","10/25","14/0","31/0","134/2","134/25","189/4"],
  "rules_skipped": ["metal5.enclosing.mim.1","mim.enclosing.topvia1.1"],
  "deck_scope": ["Act","Cnt","Gat","M1","M2","M3","M4","M5","MIM","TM1","TM2","TV1","TV2","V1","V2","V3","V4"]
  ```

  The `x/2`, `x/25` and `189/4` entries are pin/label/boundary layers.
  `31/0` (NWell) is tracked as klayout-tools#3571 and `14/0` (pSD) is
  filed as #3787, which also asks the envelope to say why a rule was
  skipped (the two MIM rules are presumably skipped because the layout has
  no MIM). A clean DRC here is not a claim about NWell or pSD.
- **ERC.** `klt erc --pdk` has no SG13G2 antenna table, so antenna is
  `not_checked` and the exit code is 4 (klayout-tools#3784). The OpenROAD
  `antenna_violation_count: 0` in the `place-and-route` envelope is the only
  antenna evidence in this run.
- **STA.** `klt sta` ran to completion on the routed DEF (`geometry_source:
  routed`, `clock_mode: ideal`, no SPEF) and used
  `<PDK_ROOT>/ihp-sg13g2/libs.ref/sg13g2_stdcell/lib/sg13g2_stdcell_typ_1p20V_25C.lib`.
  The envelope names only the deck (`sg13g2_stdcell__typ_1p20V_25C`), not the
  file (klayout-tools#3785), so `run.sh` keeps the generated script as
  `sta.tcl`, whose `read_liberty` line is the evidence. The 8 `q[*]` outputs
  are unconstrained (no output delay) and `constraint_completeness` is
  `incomplete`. Which corners `klt sta` should run is #2's question.
- **`--check`.** `drc.check.rc`, `lvs.check.rc` and `erc.check.rc` are cheap-mode
  `klt <cmd> --check` runs on the envelopes just written (all 0). They re-hash
  the layout under `flow/build/`, so they only pass in the tree that produced
  the record. (Records since `layout/records/20261224-83b43eb` read the
  record's own copies, so their checks pass in any checkout.)
- **Where klt reads its inputs (klt v0.10.9).** klt names no path for an input
  under a directory git excludes, and it gives a request under one no output
  paths either, which left the runner unable to find its synthesized netlist
  and its `--check` passes with nothing to re-hash. The per-design directories
  under `flow/build/` are therefore not excluded by `.gitignore` — they anchor
  the requests — while everything in them stays ignored; and the runner keeps
  the routed stream and the as-built netlists in the record and runs DRC, LVS,
  ERC and the parasitic extraction on the record's copies, so every envelope
  names a path a clean checkout has.

## Friction filed at 2AMLogic/klayout-tools

- #3784 `klt erc` has no SG13G2 antenna table (exit 4).
- #3785 `klt sta` envelope does not name the Liberty file.
- #3786 a fetched PDK bundle records no upstream commit.
- #3787 pSD has no DRC rules; `rules_skipped` gives no reason.
