# layout

Place-and-route of the stamped tile `logic_tile_routed` (issue #9), laid out
once per abutment position of the 2×2 fabric (issue #190, ADR-0006).

| Path | What |
|---|---|
| `requests/` | `klt` request documents: `synthesize`, `lvs`, `erc-spec`, `sta*` (`__PLACEHOLDERS__` are filled in by the runner), and `positions/<pos>/place-and-route.json`, the four pin plans `pin-plan.py` emits |
| `pin-plan.py` | the tile's pin plan for abutment, in one place: same-letter facing track pairs, `clk` and `cfg[*]` only on a corner's two exterior edges. `--emit` writes the four requests, `--check` exits 3 when they drift from the plan |
| `run.sh` | wrapper over the shared `flow/klt-flow.sh`: synthesize → place-and-route → DRC → extract/LVS → ERC → SPEF → STA for the tile of one position (`--position x1y1\|x1y2\|x2y1\|x2y2`; `--all` runs the four under one record id); single local flow |
| `check-synth-fresh.sh` | cheap freshness check (no Yosys): re-hashes `rtl/common/rtl/*` and the record's committed `logic_tile_routed_synth.v` against its `synthesize.json` (T1 item 1; exit 3 = RTL edited without re-synthesis). `run.sh` copies the netlist into each record and runs the same check |
| `check-pin-abutment.py` | checks a `place-and-route.json` `pins[]` against the same-letter facing pairs and, with `--position`, against `pin-plan.py` (`--self-test` for the negative cases); see `measurements/20261216-fabric-abutment.md` |
| `records/<UTC date>-<short HEAD>/<pos>/` | one envelope per step plus `<step>.rc`, the routed stream and the netlists for that position's tile; append-only, never overwritten |
| `fabric-2x2/` | The 2×2 `LOGIC4` fabric layout: `assemble.py` places the four position-specific tiles on the tile pitch, each bringing its supplies to its shared die edges, and derives the LVS reference, `run.sh` adds `klt drc` / `lvs` and a per-copy control (issues #189, #190); see [`fabric-2x2/README.md`](fabric-2x2/README.md) |
| `loader/` | The configuration loader `cfg_loader` laid out as one macro (issue #234): its own pin plan (`loader/pin-plan.py`, the fabric's per-tile `cfg` shape seen from beside the fabric), `run.sh` the same flow as the tile's through STA at the three claim corners, `sweep.sh` the utilization sweep, and the supply-check controls; see [`loader/README.md`](loader/README.md) |

Re-run against the pinned `klt` and the pinned KLayout engine
(`flow/toolchain.json`) without touching the host install:

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" layout/run.sh --all
```

The tile is position-specific (ADR-0006): each of the four corner positions of
the 2×2 grid has its own routed layout, identical in die, core and slot grid,
differing in where `clk` and `cfg[*]` sit. One record id holds the four
(`records/20261224-83b43eb/{x1y1,x2y1,x1y2,x2y2}/`, whose PDN reaches the die
boundary; `records/20261216-55d0c0d/` before it), each a complete tile
record. The pin plan the four requests come from is `pin-plan.py`; the crossed
plan of #14 (`measurements/20261024-tile-pin-placement.md`) is retired, and
`check-pin-abutment.py` rejects its records. `layout/sdf-verify.sh <id>/<pos>`
takes a position's subdirectory as its record.

The shared engine gate `flow/klt-engine-gate.sh` (sourced by
`flow/klt-flow.sh`) checks the selected `KLT`'s resolved KLayout engine against
that pin before PDK discovery or any record/build write and exits nonzero on a
mismatch (details in [`flow/README.md`](../flow/README.md)). Each historical
envelope names the engine it actually ran under
(`provenance.klayout_version`): `20261030-09fa1bd` is 0.30.12,
`20261118-c1e517b` is 0.30.13 (`klayout_version_mismatch: true`). The November
DRC/LVS verdicts stand; comparisons of detailed report counts (deck hash,
`rules_skipped`, `category_counts`) must account for the engine change
([`measurements/20261118-tile-period-rerun.md`](../measurements/20261118-tile-period-rerun.md)).

SDF reports (`functional-verification-sdf-*.json`) committed in the records
above predate the `v0.9.0` bump (issue #99): the former `bf24d463` pin could
not annotate this netlist at all — its `functional-verification` rejected the
escaped-divider INTERCONNECT entries, narrowed upstream in klayout-tools#2897 —
so those runs used the host `klt`, not the declared pin, and the results stay
attributed to the klt that produced them (per-record attribution below; no
committed report is rewritten). `layout/sdf-verify.sh` runs cleanly under the
`v0.9.0` pin on a scratch copy of a record (with the
`klayout-tools[functional-verification]` extra, which the cocotb bench needs —
`uvx --from klayout-tools@git+…@v0.9.0` without the extra is enough for
`run.sh`/`smoke` verbs); the pin bump does not retroactively re-pin any
recorded result. Record `20261221-ae04d82/x1y1` is the first whose SDF reports
were made under klt v0.10.0 (the pin until issue #190;
[`measurements/20261221-tile-klt-0.10-rerun.md`](../measurements/20261221-tile-klt-0.10-rerun.md)).
Record `20261224-83b43eb/x1y1` carries its own SDF reports, made under the
pinned klt v0.10.9 on that position's routed netlist (issue #215), and is the
record the signoff manifest cites for items 2–5, 7 and 11
([`manifests/README.md`](../manifests/README.md)).

Requirements and traps are those of [`flow/README.md`](../flow/README.md) (docker `openroad`
wrapper mounts only `$PWD`; run from the repo, `PDK_ROOT` is exported by the script). Scratch
output goes to `flow/build/tile/`. The routed stream is also copied into each
record as `logic_tile_routed.gds` (about 0.5 MB), committed so T1 item 2 can attest it
(`manifests/item-2.attestation.json`); the P&R flow is byte-deterministic (a re-run of
`20261030-09fa1bd` reproduced the `20261027-5171c5d` stream hash). Since klt
v0.10.9 the record also keeps the as-built netlists (`logic_tile_routed.routed.v`,
`logic_tile_routed.gate.spice`), and DRC, LVS, ERC and the parasitic extraction read the
record's copies of them and of the stream, not `flow/build/`: klt names no path for an
input under a directory git excludes, which left the envelopes' `--check` passes nothing to
re-hash. For the same reason the per-design directories under `flow/build/` are not
excluded by `.gitignore` — they anchor the requests, and a request under an excluded
directory gets no output paths — while everything in them stays ignored. The LVS envelope's
`environment.layout_sha256` is the hash of the extracted gate-level netlist, not of the GDS. Interpretation of each record lives in
[`measurements/`](../measurements/); envelopes embed absolute worktree paths and `--check` only
passes in the tree that produced them.

## Power delivery (T1 item 11)

`requests/erc-spec.json` declares `VDD` and `VSS` as `kind: supply` nets (labels are on
TopMetal2 `134/25`, set as that layer's `label_layer`) and one substrate tie (`psub`: Activ ∩ pSD
outside NWell, to Metal1, net `VSS`). The record the manifest cites, `20261224-83b43eb/x1y1`
(klt v0.10.9, the pin; issue #215), reads `erc_status: clean`, `VDD` and `VSS` one island each, no
`erc.unconnected_net`, `erc.supply_short` or `erc.missing_tie`, and antenna `pass` on 629/629
gates. Its envelopes name repo-relative inputs only, so their `--check` passes in any checkout;
the crossed-plan `20261030-09fa1bd` (host `klt 0.8.1.dev849`, not the then-pinned `bf24d463`,
which the `v0.9.0` bump has since superseded), cited before #215, read the same on
connectivity.

The `erc` envelope records its spec path verbatim, and `klt signoff` re-reads that spec to grade
item 11, so `flow/klt-flow.sh` passes the committed `layout/requests/erc-spec.json` by
repo-relative path; an absolute `flow/build/` path (untracked) grades `supply_spec_incomplete`
in a clean checkout.

- **n-well tap is disclosed, not declared.** SG13G2 draws no nSD (`7/0`) shape; the n-well tap is
  Activ inside NWell with no pSD over it, which `ties[].tap_requires` (intersect only) cannot
  express. It is listed in `ties_disclosure.undeclared_classes` (`ties_disclosed_unexpressible`).
  Filed as `2AMLogic/klayout-tools#4194` (closed upstream); the disclosure stays regardless — it
  is in the committed record and still surfaces in the item-11 citation as
  `disclosed_undeclared_tie_classes`.
- **`tapcell_master: null` is by klt's own design, and item 11 grades `met` on it.** klt documents
  `sg13g2_stdcell` as tapless and rejects a `power.tapcell` override
  (`docs/cli/place-and-route.md`, "Power delivery"), so the request cannot name one. The grader
  changed, not the layout: the `klt` pinned in `.github/workflows/signoff.yml` (klt v0.10.9; that
  workflow is the pin's only home, per `manifests/README.md` § "Rules") reads `power.tapless` —
  `true` here — instead of grading a built PDN on a tapless library as a missing grid
  (klayout-tools#4250, closing #4199). The committed grade
  (`manifests/sg13g2-fpga.signoff.json`) is `met` on the cited record (`pdn: true`, `tapless: true`,
  `power_connectivity_status: "match"`), as it was on the crossed-plan record before #215.
- **The PDN reaches the die boundary; the fabric adds nothing.** The tile request
  writes the documented `sg13g2` recipe as explicit straps with `extend_to_boundary` on
  the TopMetal1 and TopMetal2 straps (`layout/pin-plan.py`), which klt v0.10.9 carries for
  klayout-tools#9946. On the 102.315 µm die the TopMetal2 straps of VDD and VSS span
  x = 0 … 102.315 µm and the TopMetal1 straps y = 0 … 102.315 µm
  ([`measurements/20261224-tile-supplies-to-die-edge.md`](../measurements/20261224-tile-supplies-to-die-edge.md)),
  so two abutting tiles meet strap to strap across a shared edge and each supply is one
  connected net over the 2×2 fabric by the abutment alone
  ([`fabric-2x2/README.md`](fabric-2x2/README.md), ADR-0006). Before that pin the straps
  stopped at the core edge (`records/20261216-55d0c0d/`) and the fabric assembly stitched
  them.
