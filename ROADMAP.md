# Roadmap

`sg13g2-fpga` ports the `sky130-fpga` LUT4-class logic tile to IHP SG13G2 and
carries it up the README's maturity ladder, with every claim backed by a
committed record.

Status as of 2026-12-25, `main` @ `88d2c50`; Now/Blocked tracker links
synced 2026-12-07.
`WORK_PLAN.md` is the generated label-state view; this file says where the
work stands and what comes next.

## Where it stands

Ladder position (README): **tile layout DRC/LVS-clean and tile timing closed
at the claim corners; the 2×2 demonstration fabric is laid out, DRC-clean and
LVS-clean.**

| Ladder rung | State | Evidence |
|---|---|---|
| Framework and port plan | done | `spec/porting-plan.md`, `reuse.lock.json` |
| Tile spec ratified | done | `spec/target-spec.md`, ADR-0001 (#2) |
| Tile RTL and fabric description pass bitstream-level tests | done for the single-tile harness | `measurements/v2-stream-benches/summary.txt`: 24 PASS, 0 FAIL, 0 NOT-RUN (#11, #68, PR #71) |
| Tile layout DRC/LVS-clean | done | `layout/records/20261224-83b43eb/x1y1/` (`drc.json`, `lvs.json`, committed GDS), the X1Y1 position-specific tile, cited by the manifest (#215) with its ERC re-cited from `layout/records/20261228-488b258/x1y1/` on the same stream under the revised supply check (#238); all four position-specific tiles `layout/records/20261224-83b43eb/{x1y1,x2y1,x1y2,x2y2}/` are DRC `clean`, LVS `match` and ERC `clean`, their VDD and VSS straps reaching the die boundary (#190) |
| Tile timing characterized | done at a 20.0 ns period | `layout/records/20261224-83b43eb/x1y1/` `sta.json` (three claim corners), `sta-info.json`, SDF re-runs on its routed netlist (#10, #27, #215); every position of `20261224-83b43eb` and of `20261216-55d0c0d` closes at the same period |
| Demonstration fabric assembled and re-verified | **in progress** — the 2×2 `LOGIC4` description is generated, a cross-tile design places, routes and assembles a reference bitstream (#80), and the inter-tile bitstream-level *test* (#65) replays that design through the fabric's configuration port with its one-bit negative control detected, which is spec row 4's functional evidence at the 2×2 fallback size; the 2×2 *layout* is assembled from the position-specific tiles, DRC `clean` and LVS `match` — all 32 inter-tile links, no other join across a shared edge, and one net per supply made by the tiles' own straps meeting at the shared edges, with no stitch — which is spec row 6's fabric half (#189, #190); `klt erc` on the assembled fabric is `clean`, antenna `pass` on 2516/2516 gates with all 32 inter-tile links covered (#220). The cross-tile test's decoded configuration, driven onto the `cfg` buses of the fabric's LVS-matched netlist, passes 96 checks with harness loopbacks and forced LUT inputs supplied by the bench (#219; functional only, no timing), and the unmodified FABulous frame stream, loaded through `cfg_loader` — a loader outside the tiles, mapped onto `sg13g2_stdcell` and wired to that netlist — holds all 632 configuration bits and passes the same 96 checks, with two stream mutants loading and failing functionally; the loader maps to 60,802.5 µm², 4.27× the four tiles' cells (#229); laid out as one macro, it routes at an 85 % utilization target (a 75,878.2 µm² die, 96.17 % as built, 1.81× the fabric) with DRC `clean`, LVS `match`, ERC `clean`, setup met at 20 ns at the three claim corners on every path, hold failing on the input and reset paths at zero input delay, and its routed netlist loading the same stream (#234); joined to the fabric in one layout with all 632 `cfg` wires routed, DRC `clean`, LVS `match`, antenna clean only under a klt later than the pin (#250) | `measurements/g2-fabric-2x2-generation/`; `measurements/g3-fabric-2x2-bitstream/`; `measurements/20261215-fabric-2x2-layout.md`; `measurements/20261216-fabric-abutment.md`; `measurements/20261224-tile-supplies-to-die-edge.md`; `measurements/20261225-fabric-2x2-gatelevel/`; `measurements/20261225-fabric-2x2-erc.md`; `measurements/20261228-fabric-2x2-loader/`; `measurements/20261228-loader-layout.md`; `measurements/20261229-loader-fabric-join.md` |
| Shuttle seat, measured silicon | not started | none |

Evidence grade: `manifests/sg13g2-fpga.signoff.json` (klt v0.10.9 grader,
re-checked by CI) reads `tier: T1`: 10 of 11 items met, item 6 `not_applicable`.
The grade did not move when the manifest was re-cited on the position-specific
tile (#215); what moved is the drift disclosure: the DRC and ERC `deck_drift`
and the LVS `reference_drift` read `current` on the `v0.10.9` record now cited,
where the 0.8.1 record read `stale` / `unverifiable`. The LVS `deck_drift`
stays `unverifiable`: the LVS envelope records no deck hash to compare, and
the grader does not follow the layout netlist to the `extract` envelope that
records it (klayout-tools#11045).

Not covered by that grade, per the records:

- The switch matrix is the sibling's same-index stand-in, not a verified
  Wilton-class matrix; sibling gaps G5 and G6 are inherited open
  (`verification/README.md`).
- Inter-tile routing is simulated at the bitstream level only. G3
  (`measurements/g3-fabric-2x2-bitstream/`, #65) loads the assembled stream
  through the fabric's configuration port and passes 96 checks with 0 failures on
  the cross-tile design, and detects a one-bit perturbation of that stream (32
  failures out of 96). That is functional evidence for spec row 4 at the 2×2
  fallback size, not physical evidence, and it carries no timing (FABulous's
  placeholder BEL delay, no SG13G2 characterized number). The 2×2 layout
  (`measurements/20261216-fabric-abutment.md`, #190) has the wiring G3 verified
  — same-letter facing pairs, 32 of 32 links joined by the abutment. #219
  (`measurements/20261225-fabric-2x2-gatelevel/`) applies G3's decoded
  configuration to the netlist that LVS matched and passes the same 96 checks,
  with a one-bit perturbation (32 failures) and a cut inter-tile link detected.
  That run is functional only, with no timing. The bench supplies the three
  harness loopbacks and forces 19 LUT input pins, and drives the 632 `cfg` bits
  directly. #229 (`measurements/20261228-fabric-2x2-loader/`) loads the
  unmodified FABulous frame stream through `cfg_loader`, a loader outside the
  tiles mapped onto `sg13g2_stdcell` and wired to the same netlist: the 632
  held bits equal the assembler's decode and the same 96 checks pass, two
  stream mutants load and fail functionally, and the loader maps to 4.27× the
  four tiles' cell area. That loader is functional only and not laid out, and
  the fabric's own 632 configuration bits and 4 clocks still have no in-tile
  load path other than those ports. The earlier crossed assembly
  (`measurements/20261215-fabric-2x2-layout.md`) stays recorded as the
  mismatch that motivated the position-specific pin plan (ADR-0006).
- The supplies of the 2×2 fabric are one connected net each by abutment
  alone: on klt v0.10.9 each tile's TopMetal1 and TopMetal2 straps are drawn to
  its die bounds (`power.straps[].extend_to_boundary`, klayout-tools#9946), so
  facing straps meet across every shared edge and the fabric top carries no
  geometry (`measurements/20261224-tile-supplies-to-die-edge.md`). The earlier records `20261216-55d0c0d` joined them with
  stitches in the fabric assembly.
- Fabric descriptions on `main` are the 3×3 single-`LOGIC4` harness in
  `rtl/common/fabulous/fabric.csv` and the generated 2×2 `LOGIC4` fabric in
  `rtl/fabric-2x2/fabric.csv`.
- ERC antenna passes in the cited record (629/629 gates, worst ratio 69.48
  against the 200.0 limit) since the re-citation (#215). Fabric ERC and antenna
  have not been run (#220). Metal density is `unsupported`; power is a
  default-activity estimate; no Fmax is claimed
  (`measurements/20261225-characterization.md`, Disclosures).

Drift picked up below:

- klt pins in the records: `flow/toolchain.json` names the `v0.10.9` release
  tag CI grades with; the cited record `20261224-83b43eb/x1y1` (#190) was
  produced by `v0.10.9`, the same build, the position-specific tile records
  `20261216-55d0c0d` (#190, #193) by the then-pinned `v0.9.0` and the
  crossed-plan records `20261030-09fa1bd` by `0.8.1.dev849` — recorded
  provenance, not drift.
- Of the position-specific tiles only `x1y1` is cited; the other three
  positions of `20261224-83b43eb` are recorded and verified
  (`measurements/20261224-tile-supplies-to-die-edge.md`) but not cited, and
  the 2×2 fabric layouts are not attested.
- Every klayout-tools issue this repo cited as an open gap before #189 is now
  closed upstream (#3571, #3784, #3785, #3786, #3900, #4083, #4194, #4199), but
  the records and READMEs still describe several as open. #9935 (`klt lvs`
  `flatten_reference` flattens library-cell stubs), filed from #189, is open.
  #9946 (`klt place-and-route` could not extend the PDN to the die boundary),
  filed from #190, was closed by klayout-tools#9948 and is integrated at klt
  v0.10.9.

## Now

One pull request each. Items 1 to 4 are done (kept annotated, numbers stable
for the cross-references in Next).

1. **Re-run the tile flow on one released klt and record what the closed
   upstream gaps now give** (#79) — done: PR #205 re-recorded the `x1y1` tile
   on klt v0.10.0 (`layout/records/20261221-ae04d82/x1y1/`) with the ERC step
   given the PDK argument, and
   `measurements/20261221-tile-klt-0.10-rerun.md` states what each closed gap
   reports: antenna checked and passed, the other gaps closed, partly closed or
   still disclosed as that note says, quoting the envelope fields.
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

- **New characterization record and manifest re-citation** — done (#218):
  `measurements/20261225-characterization.md` cites the
  `20261224-83b43eb/x1y1` tile record, the `20261224-d445c14` fabric record and
  the V2 bench record, and the item-8 envelope and the item-1 and item-9
  inventories are re-cited on them.
- **2×2 fabric layout** — done (#190): the position-specific tiles
  (`layout/records/20261224-83b43eb/`) bring VDD and VSS to their shared
  die edges on klt v0.10.9 and assemble, with no stitch, into a fabric with
  DRC `clean` and LVS `match` (`layout/fabric-2x2/records/20261224-d445c14/`;
  `measurements/20261224-tile-supplies-to-die-edge.md`). ADR-0006 records the pin plan
  and the die-boundary straps.
- **Re-cite the manifest on the position-specific tile records** — done
  (#215): items 2–5, 7 and 11 cite `layout/records/20261224-83b43eb/x1y1/`
  instead of the crossed-plan `20261030-09fa1bd`, the SDF re-runs were made on
  that position's routed netlist under the pinned klt v0.10.9 (slow and fast
  pass, the negative control fails as intended), and the regenerated
  `manifests/sg13g2-fpga.signoff.json` still reads T1.
- **Drive the bitstream-level test at the physical fabric** (the seam between
  G3 and #190). Done (#219, #229): G3's cross-tile design passes on the
  fabric netlist with its decoded configuration driven directly onto the `cfg`
  buses (`measurements/20261225-fabric-2x2-gatelevel/`), and the FABulous
  frame stream itself, loaded by `cfg_loader` through those 632 `cfg` bits as
  they are, configures the same netlist to the same 96 checks with both
  negative controls failing functionally
  (`measurements/20261228-fabric-2x2-loader/`). The loader is laid out as
  one macro with the fabric's per-tile `cfg` pin shape
  (`layout/loader/`, #234): an 85 % utilization target routes (75,878.2 µm²,
  1.81× the fabric) with DRC `clean`, LVS `match`, ERC `clean`, setup met at
  20 ns at the three claim corners on every path, and hold failing on the
  input and reset paths at the tile's zero input delay by up to 0.334 ns —
  a stream-source or I/O-constraint question, recorded as measured
  (`measurements/20261228-loader-layout.md`). What that left open was
  joining the loader to the fabric (below, #250), the input hold under a stated I/O
  assumption, and the in-tile configuration memory with the FABulous
  `FrameData`/`FrameStrobe` chain that ADR-0006 deferred. Since #237 the
  input and reset hold close under a stated source model (inputs 0–10 ns
  after the clock edge, synchronous `rst_n` deassertion) on an 80,480 µm²
  die (`measurements/20261228-loader-timing.md`); that layout had three
  antenna violations in `klt erc`. A split-run experiment on the same die
  buffered eleven input nets and measured 0 of 10,817 gates over the limit,
  DRC `clean` and LVS `match` (`measurements/20261228-loader-antenna.md`).
  One uninterrupted loader run (record `20261229T113832Z-87231f0`) has since
  reproduced that stream byte for byte, with `klt erc` clean, zero timing
  violations in every path class at three corners, and the route database and
  repaired DEF retained and hash-bound to those checks
  (`measurements/20261229-loader-antenna-continuous.md`).
  Since #250 the loader and the fabric are one layout (`layout/top/`): 632 of
  632 `cfg` wires routed, DRC `clean`, LVS `match`, the frame stream test
  passing on the joined netlist and loader-to-fabric timing met at three
  corners; antenna is clean only under a klt later than the pin, and `word[]`
  ports sit on the loader's pads (`measurements/20261229-loader-fabric-join.md`).
- **Ratify a measured tile area** (spec row 3 Target; after Now 1). Done
  when: a decision record in `spec/decisions/` fixes the area and aspect
  figure from a named record.

## Later

- **Fabric above 2×2 (up to 4×4).** First: do the 2×2 assembler, bench and
  layout assembly scale without per-size hand work? ADR-0006's pin plan is
  written for the four corner positions; edge and interior positions need
  variants of their own (an interior tile has no exterior edge for `clk` and
  `cfg[*]`), which is an in-tile configuration memory's case.
- **Wilton-class switch matrix (G5/G6).** First: does the sibling close
  G5/G6, and is the result a re-stamp or a spec change here?
- **Workload power.** First estimate recorded (#262): the pinned `klt sta`
  (v0.10.9) takes per-instance-pin activity through
  `constraints.power_activity_pins`, not an activity file; the G3 cross-tile
  design on the 2×2 fabric is 0.0776 mW typical at one vector per 20 ns,
  without clock or glitch power
  (`measurements/20261231-fabric-2x2-power.md`). A newer klt documents
  `constraints.power_activity_file` (VCD/SAIF); this repo's pin predates it.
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
  against it (`measurements/20261225-characterization.md`).
- TopMetal1/TopMetal2 signal routing without a decision record (spec row 2).
