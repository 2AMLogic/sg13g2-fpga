# Roadmap

`sg13g2-fpga` ports the `sky130-fpga` LUT4-class logic tile to IHP SG13G2 and
carries it up the README's maturity ladder, with every claim backed by a
committed record.

Status as of 2026-12-15, `main` @ `0ef7e56`; Now/Blocked tracker links
synced 2026-12-07.
`WORK_PLAN.md` is the generated label-state view; this file says where the
work stands and what comes next.

## Where it stands

Ladder position (README): **tile layout DRC/LVS-clean and tile timing closed
at the claim corners; the 2×2 demonstration fabric is laid out and DRC-clean,
its LVS open on the tile's abutment interface.**

| Ladder rung | State | Evidence |
|---|---|---|
| Framework and port plan | done | `spec/porting-plan.md`, `reuse.lock.json` |
| Tile spec ratified | done | `spec/target-spec.md`, ADR-0001 (#2) |
| Tile RTL and fabric description pass bitstream-level tests | done for the single-tile harness | `measurements/v2-stream-benches/summary.txt`: 24 PASS, 0 FAIL, 0 NOT-RUN (#11, #68, PR #71) |
| Tile layout DRC/LVS-clean | done | `layout/records/20261030-09fa1bd/` (`drc.json`, `lvs.json`, committed GDS) |
| Tile timing characterized | done at a 20.0 ns period | same record, `sta.json` (three claim corners), `sta-info.json`, SDF re-runs (#10, #27) |
| Demonstration fabric assembled and re-verified | **in progress** — the 2×2 `LOGIC4` description is generated, a cross-tile design places, routes and assembles a reference bitstream (#80), and the inter-tile bitstream-level *test* (#65) replays that design through the fabric's configuration port with its one-bit negative control detected, which is spec row 4's functional evidence at the 2×2 fallback size; the 2×2 *layout* is assembled (#189) and DRC-clean, but its `klt lvs` does not match: the tile's abutment interface crosses the tracks, shorts configuration and clock ports across every shared edge, and leaves each copy a power island, so the fabric half of row 6 stays without a clean verdict | `measurements/g2-fabric-2x2-generation/`; `measurements/g3-fabric-2x2-bitstream/`; `measurements/20261215-fabric-2x2-layout.md` |
| Shuttle seat, measured silicon | not started | none |

Evidence grade: `manifests/sg13g2-fpga.signoff.json` (klt v0.9.0 grader,
re-checked by CI) reads `tier: T1`: 10 of 11 items met, item 6 `not_applicable`.

Not covered by that grade, per the records:

- The switch matrix is the sibling's same-index stand-in, not a verified
  Wilton-class matrix; sibling gaps G5 and G6 are inherited open
  (`verification/README.md`).
- Inter-tile routing is simulated at the bitstream level only, and the 2×2 fabric
  layout (#189) is DRC-clean but not LVS-clean. G3
  (`measurements/g3-fabric-2x2-bitstream/`, #65) loads the assembled stream
  through the fabric's configuration port and passes 96 checks with 0 failures on
  the cross-tile design, and detects a one-bit perturbation of that stream (32
  failures out of 96). That is functional evidence for spec row 4 at the 2×2
  fallback size, not physical evidence, and it carries no timing (FABulous's
  placeholder BEL delay, no SG13G2 characterized number). The physical abutment
  of the routed tile (`measurements/20261215-fabric-2x2-layout.md`) does not
  implement the wiring G3 verified: the tile's pin plan (#14) faces `n_out` with
  `s_in` where the fabric description connects `N1BEG` to `N1END`, so 0 of the
  fabric's 32 inter-tile links are made and 32 others are; the copies' `cfg` and
  `clk` ports meet their neighbours' on every shared edge (106 shorts) and each
  copy is its own power island. Each copy on its own still matches the tile
  netlist, so the gap is the abutment interface, not the copies.
- Fabric descriptions on `main` are the 3×3 single-`LOGIC4` harness in
  `rtl/common/fabulous/fabric.csv` and the generated 2×2 `LOGIC4` fabric in
  `rtl/fabric-2x2/fabric.csv`.
- ERC antenna is `unchecked` in the cited record; metal density is
  `unsupported`; power is a default-activity estimate; no Fmax is claimed
  (`measurements/characterization.md`, Disclosures).

Drift picked up below:

- `measurements/characterization.md` (T1 item 8) and the item-1, item-9 and
  item-10 inventories still cite record `20261027-5171c5d`; the report also
  cites the V1 bench record (5 NOT-RUN). The rest of the manifest cites
  `20261030-09fa1bd`, and V2 has no NOT-RUN row.
- Two klt pins are in use: `flow/toolchain.json` names the `v0.9.0` release
  CI grades with (#99), and the cited record was produced by
  `0.8.1.dev849` — recorded provenance, not drift.
- Every klayout-tools issue this repo cited as an open gap before #189 is now
  closed upstream (#3571, #3784, #3785, #3786, #3900, #4083, #4194, #4199), but
  the records and READMEs still describe several as open. #9935 (`klt lvs`
  `flatten_reference` flattens library-cell stubs), filed from #189, is open.

## Now

One pull request each. None startable today — item 1 is parked with its
block named below, and items 2, 3 and 4 are done (kept annotated, numbers
stable for the cross-references in Next).

1. **Re-run the tile flow on one released klt and record what the closed
   upstream gaps now give** (#79). The pin half is already on `main` — #99
   moved `flow/toolchain.json` to the v0.9.0 release tag CI grades with and
   named it in the `flow/README.md` / `layout/README.md` reproduce commands;
   what remains is the `flow/klt-flow.sh` erc-args fix, `layout/run.sh` and
   the STA/SDF steps, and a new `layout/records/<id>/`.
   **Parked — not startable today.** klt's `DEFAULT_YOSYS_TIMEOUT_S = 300.0` in
   `synthesize.py` has no CLI/request/env override, and the `layout/run.sh`
   synthesize step does not fit it on a co-tenanted worker (measured: ABC on
   `logic_tile_switch_matrix` >25 min; the identical script fit 300 s on
   2026-10-30) — it needs an off-peak window or a drained worker. Resume state:
   the pin bump is on `main` (#99); the `flow/klt-flow.sh` erc-args fix is
   still only on `feature/issue-79` @ `369906e`; the flow record is not yet
   made.
   Done when: the record's envelopes pass `--check` and a new `measurements/`
   note states, for antenna (klayout-tools#3784), n-well tie (#4194), SPEF
   annotation (#3900) and NWell rules (#3571), whether the gap is closed,
   quoting the envelope field.
2. **Generate a 2×2 `LOGIC4` fabric and map a cross-tile design** (#80; the
   part of #65 that does not need the single-tile assembler or bench) —
   done: PR #87 committed the 2×2 `rtl/fabric-2x2/fabric.csv`, the
   `cross_tile.v` design and the `measurements/g2-fabric-2x2-generation/`
   record with generated-file hashes; nextpnr placed the six-BEL chain across
   two `LOGIC4` tiles and routed all 5 arcs, and FABulous `bit_gen` assembled
   a 984-byte reference bitstream.
   Done when: `rtl/fabric-2x2/fabric.csv` and a
   `measurements/g2-fabric-2x2-generation/` record are committed with
   generated-file hashes, a design with a net between two `LOGIC4` tiles
   reaches FASM through nextpnr, and FABulous `bit_gen` emits a reference
   bitstream whose hash is recorded.
3. **Run the bench suite in CI** (#81) — done: PR #85 added
   `.github/workflows/verification.yml`, which re-runs
   `verification/cold-start.sh` on pushes and pull requests that touch
   `rtl/`, `verification/` or `flow/toolchain.json` and fails on any FAIL or
   NOT-RUN row; T1 item 10 is re-attested with the new workflow listed.
4. **Correct stale documentation** (#82) — done: the four passages now match
   the tree; the item-10 attestation was regenerated for the new `README.md`
   hash and all five `signoff` workflow steps pass against the pinned `klt`.

## Next

- **New characterization record and manifest re-citation** (after Now 1).
  Done when: a new append-only characterization report cites the new layout
  record and the V2 bench record, `manifests/characterization.json`, the
  item-1, item-9 and item-10 inventories cite one record, and the regenerated
  `manifests/sg13g2-fpga.signoff.json` still reads T1.
- **2×2 fabric layout** — done, with the verdict open (#189): four abutted copies
  of the routed tile have committed `drc.json` and `lvs.json` envelopes
  (`layout/fabric-2x2/records/20261215-0ef7e56/`). DRC is clean; LVS does not
  match, and the cause is the tile, not klt. This is the Target of spec row 6.
- **Re-place the tile so its abutment implements the fabric** (#190, the blocker
  #189 names for row 6's fabric half). Done when: the routed tile has `n_in`, `e_in`,
  `s_in` and `w_in` on the edge facing the tile that drives them (`N1END` meets
  `N1BEG`, as the fabric description wires them), `clk` and `cfg[*]` ports that no
  neighbour's port can touch, and a PDN that reaches the tile boundary;
  `layout/run.sh` re-records it and `layout/fabric-2x2/run.sh` on the new record
  reads DRC `clean` and LVS `match`. Whether configuration stays 158 edge pins or
  becomes an in-tile config memory with the FABulous frame chain is a `spec/`
  decision record.
- **Ratify a measured tile area** (spec row 3 Target; after Now 1). Done
  when: a decision record in `spec/decisions/` fixes the area and aspect
  figure from a named record.

## Later

- **Fabric above 2×2 (up to 4×4).** First: do the 2×2 assembler, bench and
  layout assembly scale without per-size hand work?
- **Wilton-class switch matrix (G5/G6).** First: does the sibling close
  G5/G6, and is the result a re-stamp or a spec change here?
- **Workload power.** First: can `klt sta` take a simulation activity file?
- **Fmax figure.** First: spec row 5 defers whether any Fmax is ratified; is
  one worth ratifying given a 0.027 ns fast-corner hold margin at 20.0 ns?
- **Shuttle seat and measured silicon.** First: an assembled, re-verified
  fabric and a pad-level top, neither of which exists.

## Blocked and waiting

- **Sibling ADR-0004/0005/0006** are inherited as *Proposed*
  (`spec/porting-plan.md`); the `CAP_*` reading follows whatever the sibling
  ratifies.

## Not planned

- New tile types, wider routing, or a fabric above 4×4 (spec scope).
- Any timing, area or pitch figure inherited from sky130, or benchmarking
  against it (`measurements/characterization.md`).
- TopMetal1/TopMetal2 signal routing without a decision record (spec row 2).
