# Tile abutment interface and the 2×2 fabric: position-specific tiles, supplies stitched at the fabric level, `klt drc` `clean` and `klt lvs` `match` (issue #190)

Append-only. Corrections go in a new record, not an edit to this one. Spec row
6's Target is "DRC and LVS clean on the tile and on the assembled fabric"; this
is the first fabric record that reaches it. The interface is
[ADR-0006](../spec/decisions/0006-position-specific-pin-plan.md); the plan is
[`layout/pin-plan.py`](../layout/pin-plan.py). Compares against
`measurements/20261024-tile-pin-placement.md` (the pin plan this replaces),
`measurements/20261215-fabric-2x2-layout.md` (the mismatched assembly) and
`measurements/20261118-tile-period-rerun.md` (the tile record the manifest
cites).

## Result

**Tile DRC `clean`, LVS `match`, for each of the four positions; fabric DRC
`clean`, LVS `match`.**

| Verdict | Tile, each of X1Y1, X2Y1, X1Y2, X2Y2 | Fabric 2×2 |
|---|---|---|
| `klt drc` (deck `sg13g2`, curated) | `clean`, 0 violations, 54 rules | `clean`, 0 violations, 54 rules |
| `klt lvs` | `match` (0 errors; 2 disclosures: power-only pruned, top-level pins anchored), power connectivity `match` | `match` (0 errors; the same 2 disclosures), power connectivity `match` |
| `klt erc` | `erc_status: clean`; antenna `not_checked` (exit 4, below) | not run |
| `klt sta` at 20.0 ns, SPEF from the routed tile, propagated clock | setup and hold clean at the three claim corners, every position | not run |
| Assembly check (copies, pitch, fabric links, no other join, supplies) | — | `ok`, 0 findings |
| Inter-tile links | — | 32 of 32 joined by the abutment, square to it; 0 track joins the description does not ask for; 0 configuration or clock port meeting a neighbour |
| Supplies | — | `VDD` and `VSS` each one connected net over the four tiles, across all 4 shared edges; 0 shorts |
| Per-copy control: each copy alone vs its own committed netlist | — | `match` × 4 (365 nets each), power `match` × 4 |
| `klt {drc,extract,lvs} --check` | all exit 0 | all exit 0 |

The assembled 2×2 fabric meets the DRC and LVS target in spec row 6.
Issue #190 remains open for the standalone tile boundary PDN.

## Inputs

| Item | Value |
|---|---|
| Tile records | `layout/records/20261216-55d0c0d/{x1y1,x2y1,x1y2,x2y2}/`, written by `layout/run.sh --all`: one position per subdirectory, each a complete `layout/run.sh` record (synthesize, place-and-route, DRC, LVS, ERC, SPEF, STA) |
| Fabric record | `layout/fabric-2x2/records/20261216-55d0c0d/`, written by `layout/fabric-2x2/run.sh`; `summary.json` carries the commands, input hashes and every verdict |
| Plan | `layout/pin-plan.py` → `layout/requests/positions/<pos>/place-and-route.json`; `python3 layout/pin-plan.py --check` exits 0 on the committed requests |
| Fabric description | `rtl/fabric-2x2/fabric.csv` (`LOGIC4` at X1Y1, X2Y1, X1Y2, X2Y2), `rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv` (span-1 wires `N/E/S/W`, 4 each) |
| Tools | klt `0.9.0` (`5dbbad05ff42…`, the `signoff.yml` pin) for every step; KLayout `0.30.12` for every step; OpenROAD `26Q3-1510-g6cb3f2b704`; the assembler on the pip `klayout` `0.30.12` (Python 3.13.18) — `flow/toolchain.json` pins, enforced by both runners before any record write |
| Stamped RTL | unchanged (`rtl/common/rtl/`, `reuse.lock.json`); the synthesized netlist of every position is the same 181-cell netlist |
| Live verification | klayout-tools#9946 was filed from this work and is open at 2026-12-16 (below); klayout-tools#9935 (flat reference) is still open and worked around as in #189; neither affected a verdict |

This is also the first tile record made with the pinned klt `0.9.0` rather than
the host `0.8.1.dev849` the manifest cites (`20261030-09fa1bd`). DRC, LVS and
ERC report the same scope and gaps as that record; the NWell and antenna notes
under DRC and ERC below are unchanged by the pin.

## The pin plan

Every tile carries, on every edge, one `_out` group of that edge's letter and
one `_in` group of the opposite letter, at the same slots in all four
positions, so two abutting tiles meet `n_out[t]` with `n_in[t]`,
`s_out[t]` with `s_in[t]`, `e_out[t]` with `e_in[t]` and `w_out[t]` with
`w_in[t]`:

| Edge | `_out` group (slots) | `_in` group (slots) |
|---|---|---|
| north | `n_out[0..3]` at x = 2.4, 3.36, 4.32, 5.28 µm | `s_in[0..3]` at x = 6.24, 7.2, 8.16, 9.12 µm |
| south | `s_out[0..3]` at x = 6.24 … 9.12 µm | `n_in[0..3]` at x = 2.4 … 5.28 µm |
| east | `e_out[0..3]` at y = 2.1, 2.94, 3.78, 4.62 µm | `w_in[0..3]` at y = 5.46, 6.3, 7.14, 7.98 µm |
| west | `w_out[0..3]` at y = 5.46 … 7.98 µm | `e_in[0..3]` at y = 2.1 … 4.62 µm |

`clk` and `cfg[157:0]` go only on the two edges that face out of the fabric
from the tile's corner — 80 configuration bits on the horizontal exterior edge
(slots 10.08–99.36 µm, 94 for 80) and 78 bits and `clk` on the vertical one
(slots 8.82–100.38 µm, 109 for 79) — so no configuration or clock port is on a
shared edge:

| Position | Exterior edges | Pins per edge (north / east / south / west) |
|---|---|---|
| X1Y1 | north, west | 89 / 8 / 9 / 87 |
| X2Y1 | north, east | 89 / 87 / 9 / 8 |
| X1Y2 | south, west | 9 / 8 / 89 / 87 |
| X2Y2 | south, east | 9 / 87 / 89 / 8 |

The 9 on a north edge are 8 track pins and `VSS`, the 9 on a south edge 8 track
pins and `VDD` (pdngen's supply pins); the 8 on an east or west edge are the 8
track pins. Capacity was the open question the Champion
posed: the exterior edge has 102 slots (Metal2, every other track, 0.96 µm
apart) or 118 (Metal3, 0.84 µm apart) after corner avoidance, against 88 or 87
pins. All four positions route with 0 route DRC violations, 0 antenna
violations and global-route overflow 0:

| Quantity | `20261030-09fa1bd` (crossed plan) | X1Y1 | X2Y1 | X1Y2 | X2Y2 |
|---|---|---|---|---|---|
| Die / core area | 10468.4 / 8491.39 µm² | same | same | same | same |
| Utilization | 43.85 % | same | same | same | same |
| Wirelength | 14 023 µm | 14 118 | 15 249 | 14 906 | 15 981 |
| Global-route usage, total / worst layer | 15.0 % / 35.3 % | 15.5 % / 35.8 % | 16.4 % / 35.8 % | 16.3 % / 38.1 % | 17.2 % / 40.1 % |
| Route DRC / antenna | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 | 0 / 0 |

The tile was not shrunk and the matrix was not narrowed: floorplan, seed and
utilization are those of every record since #9, and the die is the same
102.315 × 102.315 µm. Concentrating 159 configuration and clock ports on two
edges instead of three costs 0.7–14 % wirelength. This is one placement seed
per position; it is not a statement about sensitivity to the seed.

`layout/check-pin-abutment.py --position <pos>` on each `pins[]`: **abutment
satisfied** × 4. The checker now enforces the same-letter pairs and the plan
per position; on the crossed-plan record `20261027-5171c5d` it reports
**not satisfied** (32 findings: 16 facing coordinates, 16 edges), as it should.
`--self-test --position x1y1` passes: the real envelope, and the rejections of
an all-east envelope (207 findings), a shifted `n_out[2]`, a `cfg[0]` moved onto
a shared edge and `n_in` back on its own-letter edge.

## Tile: DRC, LVS, ERC, STA

- **DRC** `clean`, 0 violations, 54 rules, the same deck scope (19 scopes) and
  the same gaps as `20261030-09fa1bd`: `rules_skipped` are the 8 MIM/n-well
  rules with no applicable geometry, `unchecked_rules` is `NW.b1`
  (klayout-tools#3571's net-aware PWell check), `layers_in_stream_without_rules`
  are the pin/label/boundary purposes. **A clean DRC is the curated deck's
  scope only**; it is not a foundry sign-off, and it says nothing about the
  shorts across a shared edge (below).
- **LVS** (gate level, standard cells abstracted) `match`, power connectivity
  `match`, 365 layout nets; the 2 disclosures are the standing ones.
- **ERC** `erc_status: clean`, 0 findings; antenna `not_checked`
  (`missing_antenna_pdk` for every gate × layer, exit 4), the standing
  klayout-tools#3784 gap; the n-well tap stays disclosed, not declared
  (klayout-tools#4194). The antenna evidence is still OpenROAD's
  `antenna_violation_count: 0`.
- **STA** at the ratified 20.0 ns period, propagated clock, SPEF extracted from
  the routed tile (`nets_annotated: 365 / 365`), per position and corner:

| Position | slow_1p08V_125C setup / hold | typ_1p20V_25C | fast_1p32V_m40C |
|---|---|---|---|
| `20261030-09fa1bd` | 17.413 / 0.0569 ns | 18.379 / 0.0359 ns | 18.940 / 0.0267 ns |
| X1Y1 | 17.633 / 0.0523 ns | 18.515 / 0.0332 ns | 19.031 / 0.0249 ns |
| X2Y1 | 17.381 / 0.0588 ns | 18.360 / 0.0371 ns | 18.929 / 0.0275 ns |
| X1Y2 | 17.416 / 0.0596 ns | 18.383 / 0.0375 ns | 18.941 / 0.0278 ns |
| X2Y2 | 17.448 / 0.0679 ns | 18.403 / 0.0424 ns | 18.956 / 0.0311 ns |

0 setup and 0 hold violations at every corner of every position; the tightest
hold margin is X1Y1's 0.0249 ns at the fast corner (was 0.0267 ns). These are
the records' numbers under the period `layout/timing-period.md` fixes; no Fmax
is claimed.

## Fabric: assembly and supplies

- Pitch 102.315 µm (each tile's own bounding box, the same in all four
  positions); the fabric is 204.63 × 204.63 µm, top cell `fabric_2x2`. X1Y1 is
  the north-west copy and X1Y2 the one below it.
- Each copy's geometry digests to its own committed tile (`geometry_sha256` per
  position in `assemble.json`), and its pin labels are that tile's prefixed with
  the coordinate (`x1y1_cfg[0]`, 193 labels per copy). The standard cells under
  the four tiles are one set of 25 child cells, each digested against the first
  copy before reuse. Shapes, instances and instance properties are untouched.
- The stream is written without GDS timestamps: a second assembly reproduced
  `fabric_2x2.gds` byte for byte (sha256 `a29533d11d1e…`, the hash `drc.json` and
  `extract.json` pin).
- `--self-test` rejects a copy displaced by 1 µm (38 findings), by one database
  unit (26), one rotated 90° (54), the tiles of X1Y1 and X2Y1 swapped (171:
  origins, digests and the configuration ports meeting a neighbour) and the
  supplies left unstitched (10); the real assembly passes.
- **Supplies.** The tile PDN stops at the core edge: on this die its TopMetal2
  straps span x = 4.32…97.92 µm and its TopMetal1 straps end 0.63 µm beyond
  their last same-net rail, so no supply shape reaches the 102.315 µm boundary.
  `klt place-and-route` cannot change that (klayout-tools#9946: no
  `-extend_to_boundary`, grid area or ring in the request). The assembler
  therefore stitches: 12 same-layer extensions in `fabric_2x2`, on TopMetal1 and
  TopMetal2 only, each from a strap end to the facing strap of the same net in
  the neighbour — per shared edge one for VDD and two for VSS, on TopMetal2
  across the two vertical edges and on TopMetal1 across the two horizontal ones
  (`fabric.supply_stitches` in `assemble.json`). The check re-derives
  the result from the written stream, not from the stitch list: each supply net
  crosses all 4 shared edges and is one connected piece over the four tiles,
  and on each power layer VDD and VSS never touch (0 shorts). The stitches
  carry no net of their own; the extraction merges the four tiles' supply nets
  through them; in the extracted netlist the merged nets keep one tile's
  prefixed name each (`x2y2_VDD`, `x2y2_VSS`).

## Fabric: DRC and LVS

- **DRC** `clean`, 0 violations, 54 rules, the same scope and gaps as the tile
  records. Abutting the copies and stitching the supplies adds no spacing
  violation.
- **Extraction** 1 422 nets, where four separate copies give 4 × 365 = 1 460:
  32 nets fewer for the 32 inter-tile links and 6 for the supply merges (three
  joins per supply). Exactly the net arithmetic of the described fabric.
- **LVS** against the derived reference `match`: 1 422 layout nets, 1 420
  reference nets, 1 487 matched; 0 errors; the 2 standing disclosures
  (`topology.power_only_pruned`, `topology.top_level_pins_anchored` with all 700
  top-level pins anchored); no other mismatch category remains — the 122
  `hints.rejected`, 176 `net.merged` and 78 `net.split` of `20261215-0ef7e56`
  are gone. Power connectivity `match`: 6 167 instances, every `VDD` pin on one
  net and every `VSS` pin on another.
- The reference is the four positions' committed gate-level netlists, each
  inlined at its coordinate (4 × 188 cells), 24 ports of 700 bits: per tile one
  `clk`, 158 `cfg`, and the 16 track bits that leave the core on its two
  exterior edges (the crossed plan left 8). 8 inter-tile wires stand for the 32
  track links. Its wiring is read back from the fabric description exactly as in
  #189.
- **Per-copy control** `match` × 4: each copy extracted on its own against its
  own committed netlist, 365 nets each, power `match`.

## Claim boundary — what this record does NOT establish

- **No bitstream-level test on the physical fabric.** G3
  (`measurements/g3-fabric-2x2-bitstream/`) verified the described fabric's
  wiring at the bitstream level; this record shows the layout has that wiring.
  The two have not been exercised together: nothing here drives the fabric's
  636 configuration ports and 4 clocks electrically, and no path exists to load
  a FABulous frame stream into the physical fabric other than driving those
  ports. In-tile configuration memory (the rejected-for-now option of ADR-0006)
  is still open.
- **The tile PDN still stops at the core edge.** The assembler's stitches join
  each supply across the fabric. Issue #190 still requires both supplies to
  reach the die boundary of each standalone tile for direct abutment.
  klayout-tools#9946 tracks the tool gap.
- **No timing, area or power claim for the fabric.** The tile STA above is per
  position; the fabric's inter-tile links carry no SDF and were not timed. The
  fabric's ERC was not run.
- **DRC `clean` is the curated deck's scope only**, the same scope and gaps as
  the tile records.
- **Four position variants, one seed each.** The tile is no longer one layout:
  the manifest still cites the crossed-plan tile `20261030-09fa1bd` for items
  2–5 and 11. Re-citing these records is the manifest re-citation item, not
  this one.
- **`klt array-check` is no longer run.** The translation symmetry it attested
  on identical copies does not hold for position-specific tiles; the
  assembler's per-copy check against the committed tile and the pitch square
  replaces it.

## Friction filed at 2AMLogic/klayout-tools

- #9946 `klt place-and-route` has no request field that lets the PDN reach the
  die boundary (`add_pdn_stripe -extend_to_boundary` / `-allow_out_of_core`,
  grid area, ring), so a block that must abut copies of itself is left as
  supply islands. Worked around here with the fabric-level stitch; no verdict
  depends on the workaround being the only way.
- #9935 (`klt lvs` `flatten_reference` flattens library-cell stubs), filed from
  #189, is open and worked around as before.
