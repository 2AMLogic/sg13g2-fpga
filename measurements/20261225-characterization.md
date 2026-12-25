# Tile characterization report on the 20261224 records (issue #218, T1 item 8)

Append-only. Corrections go in a new record, not an edit to this one. This
report supersedes [`characterization.md`](characterization.md) (issue #40,
record `20261027-5171c5d`), which is left as written.

One row per ratified row of `spec/target-spec.md` (ADR-0001): the three
architectural rows and parameter rows 1–6. Nothing was re-run to write it, and
nothing is inherited from sky130 or from FABulous placeholder timing.

## Records cited

| Short name | Path | What it holds |
|---|---|---|
| **T** | `layout/records/20261224-83b43eb/x1y1/` | The X1Y1 position-specific tile: synthesis, place-and-route, DRC, LVS, ERC, SPEF, STA, SDF re-runs |
| **F** | `layout/fabric-2x2/records/20261224-d445c14/` | The 2×2 fabric assembled from the four `20261224-83b43eb` tiles: assembly check, DRC, extraction, LVS |
| **V2** | `measurements/v2-stream-benches/` | Single-tile bench suite |
| **G1** | `measurements/g1-fabulous-generation/` | FABulous generation of the stamped description |
| **G3** | `measurements/g3-fabric-2x2-bitstream/` | Bitstream-level test of the 2×2 fabric on the generated RTL |
| **GL** | `measurements/20261225-fabric-2x2-gatelevel/` | Cross-tile configuration on the fabric's LVS-matched netlist |

File names in the tables below are relative to **T** unless a short name or a
directory precedes them.

## Basis and caveats

- **Tool / flow (T, F)**: klt `0.10.9` (`provenance.klt_git_commit`
  `af4268097d…`), KLayout `0.30.12`, PDK `ihp-sg13g2` `fetched:0.3.0`. **T**'s
  synthesis is Yosys `0.67+post`; its place-and-route and STA are OpenROAD
  `26Q3-1510-g6cb3f2b704`.
- **Clock period**: 20.0 ns (`sta.json` `clock_targets`). Spec row 5 ratifies
  no period, slack or Fmax figure; slack is reported *at* this period.
- **Parasitics**: SPEF-annotated, 365 of 365 nets at every corner (`sta.json`
  and `sta-info.json` `corners[].spef_annotation`).
- **Power is a default-activity estimate.** `corners[].power_basis` reads
  `activity_source: engine_default`, `activity: null`. These are **not workload
  power**.
- **Fmax is not claimed.** The STA envelopes carry an `fmax_mhz` field. It is
  unratified tool output (row 5 defers whether any Fmax is ratified), and this
  report does not quote or rest on it.
- **Vintage differs between records.** **T** and **F** are the physical records.
  The bench and bitstream records were run at other commits; see Disclosures.

## Architectural rows (inherited from `sky130-fpga`)

| Row | Result | Corner | Verdict | Record |
|---|---|---|---|---|
| Logic tile: 4× LUT4 + 1 FF per LUT, no carry | `tb_lut4_slice`, `tb_logic_tile`, `tb_logic_tile_routed` and the bitstream-level tests pass: `comb` (5409 checks, 26/26 perturbations detected) and `reg` (139651 checks, 27/27). Suite total 24 PASS, 0 FAIL, 0 NOT-RUN. The synthesized cell mix has 4× `sg13g2_dfrbpq_1`. | n/a (functional) | pass (single-tile harness) | **V2** `summary.txt`; `synthesize.json` `instance_counts_by_type` |
| Routing architecture: 4 tracks/edge, FABulous-style switch matrix | `tb_switch_matrix` (469 checks) and the FABulous equivalence bench (1343744 checks) pass. The matrix is the sibling's same-index stand-in, not a verified Wilton-class matrix. Inter-tile routing is exercised by one six-LUT design at 2×2 (row 4). | n/a | pass for the stated scope | **V2** `summary.txt`; **G3** `README.md`; `place-and-route.json` `pins[]` (193 entries) |
| Bitstream: open, documented, FABulous-generated | FABulous 2.2.0 generates the stamped description with exit 0; the vendored assembler's output is byte-identical to FABulous `bit_gen`; the loader rejects 11/11 malformed streams per fixture. | n/a | pass | **G1** `README.md`; **V2** `summary.txt` |

## Parameter rows

| # | Parameter | Result | Corner | Verdict | Record |
|---|---|---|---|---|---|
| 1 | Cell library, supply, corners | `sg13g2_stdcell`, 1.2 V core. Claim corners analysed: `slow_1p08V_125C`, `typ_1p20V_25C`, `fast_1p32V_m40C`. Information-only 1.5 V-class corners (outside the claim): `slow_1p35V_125C`, `typ_1p50V_25C`, `fast_1p65V_m40C`. All six ran. | all six | pass (claim corners) | `sta.json`, `sta-info.json` |
| 2 | Routing layers for the switch matrix | 359 signal nets, 0 unrouted, 0 partially routed, 0 route DRC violations, global-route overflow 0. Global-route layer usage: Metal2 35.75 %, Metal3 28.9 %, Metal4 0.96 %, Metal5 0.19 %, Metal1 / TopMetal1 / TopMetal2 0 %. Power straps are on Metal1, TopMetal1 and TopMetal2. | `interconnect_corner: nom` | pass (routes at the tile's own 4-track topology) | `place-and-route.json` `congestion`, `route_drc_violation_count`, `power.straps` |
| 3 | Tile area budget and aspect ratio | Die 10468.4 µm², core 8491.39 µm², utilization 43.8462 %, wirelength 14118 µm. Synthesized cell area 3557.4336 µm² (181 instances; sequential 195.9552 µm²). No area figure is ratified. | n/a | measured, not a pass/fail | `place-and-route.json` `die_area_um2`, `core_area_um2`, `utilization_pct`, `wirelength_um`; `synthesize.json` `area_um2`, `sequential_area_um2`, `instance_count` |
| 4 | Demonstration fabric size (2×2 to 4×4) | **2×2 only.** *Physical:* the four position-specific tiles abut into a 204.63 × 204.63 µm fabric on a 102.315 µm pitch; 32 of 32 inter-tile links joined; DRC `clean`, LVS `match`. *Functional, separate evidence:* on the generated RTL fabric a loaded bitstream passes 96 checks with 0 failures and a one-bit perturbation is detected (32 failures); on the netlist **F**'s LVS matched, the decoded configuration driven directly onto the `cfg` buses passes 96 checks, with a one-bit perturbation (32 failures) and a cut inter-tile link (48 failures) detected. Sizes above 2×2: no evidence. | n/a (no timing) | pass at 2×2 within the limits under Disclosures | **F** `summary.json`, `assemble.json` `check`, `drc.json`, `lvs.json`; **G3** `README.md`; **GL** `README.md` |
| 5 | Timing | Setup/hold-clean at 20.0 ns at every claim corner, 0 violations; table below. SDF-annotated gate-level re-runs (slow and fast) pass with partial annotation. No Fmax claimed. | three claim corners | pass | `sta.json`; `functional-verification-sdf-slow.json`, `functional-verification-sdf-fast.json`, `functional-verification-sdf-negative.json` |
| 6 | Signoff: DRC and LVS | **Tile:** DRC `clean`, 0 violations; LVS `match`, `error_count: 0`; ERC `clean`, 0 findings; antenna `pass` on 629 of 629 gates, worst ratio 69.48 against 200.0. **Fabric:** DRC `clean`, 0 violations; LVS `match`, `error_count: 0`, 1422 layout nets, 1420 reference nets, 1487 matched; power connectivity `match` over 6176 instances. Fabric ERC and antenna: **no evidence** (#220). | n/a | pass for DRC and LVS on tile and fabric | `drc.json`, `lvs.json`, `erc.json`; **F** `drc.json`, `lvs.json` |

### Row 5: setup and hold at 20.0 ns (claim corners)

| Corner | Worst setup slack (ns) | Worst hold slack (ns) | Setup / hold violations | Estimated power (mW, default activity) |
|---|---|---|---|---|
| `slow_1p08V_125C` | 17.6333 | 0.05228 | 0 / 0 | 0.0642 |
| `typ_1p20V_25C` | 18.5151 | 0.03317 | 0 / 0 | 0.082 |
| `fast_1p32V_m40C` | 19.0307 | 0.02489 | 0 / 0 | 0.1006 |

Source fields: `sta.json` `corners[].worst_slack_ns`, `worst_hold_slack_ns`,
`setup_violation_count`, `hold_violation_count`, `estimated_power_mw`. Total
negative slack is 0 and `timing_status` is `constrained` at every corner.

### Row 1 information-only corners (outside the claim)

| Corner | Worst setup slack (ns) | Worst hold slack (ns) | Estimated power (mW, default activity) |
|---|---|---|---|
| `slow_1p35V_125C` | 18.4985 | 0.03488 | 0.1024 |
| `typ_1p50V_25C` | 19.0176 | 0.02423 | 0.1302 |
| `fast_1p65V_m40C` | 19.324 | 0.01903 | 0.1638 |

Source: `sta-info.json` `corners[]`, same fields.

## Disclosures

### Timing

- **SDF partial annotation (row 5)**: `environment.sdf.partial: true` in the
  slow, fast and negative runs. `environment.sdf.dropped` lists, in each: 4
  `TIMINGCHECK` sections; 640 `COND` IOPATH entries whose condition is an
  operator expression Icarus rejects (their state-dependent delay detail is not
  simulated); 370 zero-delay INTERCONNECT entries from bit-selected top-level
  input ports; and 72 zero-delay INTERCONNECT entries across a bit-select of an
  internal wire. Setup and hold are covered by the STA rows, not by these runs.
  The negative control (every IOPATH delay corrupted to 50 ns) fails as intended
  (`status: fail`, both tests; exit 3).
- **Hold margin is small** (0.02489 ns at the fast claim corner); it is positive,
  with 0 violations, at the stated period.
- **One tile position.** The STA figures above are X1Y1's. The fabric's
  inter-tile paths were not timed, and there is no fabric timing, area budget or
  power claim.

### Physical

- **DRC `clean` is the curated deck's scope only.** `drc.json` (tile and fabric)
  lists 7 `unchecked_rules`; the tile's are `Cnt.g1`, `Cnt.g2`, `NW.b1`,
  `pSD.c`, `pSD.c1`, `pSD.d`, `pSD.d1`.
- **LVS is gate-level with standard cells abstracted.** The tile's `warnings`
  list is empty and `error_count` is 0; `mismatches` holds 2 entries of severity
  `warning` (`topology.power_only_pruned`, `topology.top_level_pins_anchored`),
  and the fabric's holds the same 2 categories. `body_verification` is
  `unchecked` in both.
- **n-well tie**: `erc.json` `ties_disclosure` records the SG13G2 n-well tap as
  not expressible, so it is not declared or checked.
- **Metal density**: `place-and-route.json` `coverage` records density fill and
  density compliance as `unsupported`.
- **Tapcells/endcaps**: none (`power.placed.tapcells: 0`, `endcaps: 0`).
- **Supply straps**: **F** establishes connectivity and geometry only; IR drop
  and electromigration were not analysed.

### Functional

- **V2 vintage**: run on 2026-11-10 at `48fb53c` (**V2** `env.txt`), not at
  **T**'s revision. Files under `verification/` have changed since, including a
  re-stamp of vendored benches and the assembler. **G3** `README.md` records
  that the suite still reported 24 PASS, 0 FAIL, 0 NOT-RUN after that re-stamp.
  Nothing under `rtl/common/` differs from `48fb53c` at the time of writing.
- **G3 ran on RTL, not on the physical fabric.** It loads a frame stream through
  the configuration port of the generated RTL fabric. It carries no timing.
- **GL is not a bitstream load.** The physical fabric has no in-tile
  configuration memory (ADR-0006), so the bench drives the 632 `cfg` bits
  directly, supplies three harness loopbacks and forces 19 LUT input pins
  (**GL** `README.md`). No FABulous frame stream has been loaded on the physical
  fabric. It is functional only: no SDF or SPEF, no flip-flop path.
- **No benchmarking against sky130** is made or implied.
