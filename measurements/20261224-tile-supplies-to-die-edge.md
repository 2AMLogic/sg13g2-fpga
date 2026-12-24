# Standalone tile VDD/VSS drawn to the die boundary; the 2×2 fabric abuts with no stitch (issue #190)

Append-only. Corrections go in a new record, not an edit to this one. This is
the remaining half of #190 after #193: each position-specific tile brings its
own `VDD` and `VSS` to the die edges it shares with a neighbour, and the
fabric is assembled from the four tiles with nothing added. The interface is
[ADR-0006](../spec/decisions/0006-position-specific-pin-plan.md) (amended
here); the plan, PDN included, is [`layout/pin-plan.py`](../layout/pin-plan.py).
Compares against
[`measurements/20261216-fabric-abutment.md`](20261216-fabric-abutment.md) (the
same pin plan with core-bounded straps and a fabric-level stitch) and
[`measurements/20261221-tile-klt-0.10-rerun.md`](20261221-tile-klt-0.10-rerun.md)
(the same tile on klt v0.10.0).

## Result

**Every supply reaches every shared die edge of every standalone tile; the
fabric assembled with stitching disabled is DRC `clean` and LVS `match`, each
supply one connected net over the four tiles.**

| Verdict | Tile, each of X1Y1, X2Y1, X1Y2, X2Y2 | Fabric 2×2, no stitch |
|---|---|---|
| `klt drc` (deck `sg13g2`, curated) | `clean`, 0 violations, 60 rules | `clean`, 0 violations, 60 rules |
| `klt lvs` | `match` (0 errors; the 2 standing disclosures), power connectivity `match` | `match` (0 errors; the same 2 disclosures), power connectivity `match` (6 176 instances, 0 findings) |
| `klt erc` | `erc_status: clean`; antenna `pass` on 629/629 gates, worst ratio 77.82 against 200.0 | not run |
| `klt sta` at 20.0 ns, SPEF from the routed tile, propagated clock | setup and hold clean at the three claim corners, every position | not run |
| Standalone supply check (`assemble.py --check-tiles`) | `ok`, 0 findings: per tile one VDD and two VSS straps on each shared die edge; facing tiles list the same straps | — |
| Assembly check (copies, pitch, fabric links, no other join, supplies) | — | `ok`, 0 findings; `fabric_2x2` carries no geometry |
| Inter-tile links | — | 32 of 32 joined by the abutment; 0 track joins the description does not ask for; 0 configuration or clock port meeting a neighbour |
| Supplies across the 4 shared edges | — | `VDD` and `VSS` each cross all 4 (3 strap contacts per edge); each one group of tiles; 0 VDD-to-VSS shorts on TopMetal1 and TopMetal2 |
| Per-copy control: each copy alone vs its own committed netlist | — | `match` × 4 (365 nets each), power `match` × 4 |
| `klt {synthesize,drc,lvs,erc} --check` on the tiles; `{drc,extract,lvs} --check` and the four per-copy checks on the fabric | all exit 0 | all exit 0 |

Every step of every run exits 0. Spec row 6's fabric half holds without the
fabric-level stitch that [`20261216-fabric-abutment.md`](20261216-fabric-abutment.md)
needed, and the standalone tile PDN no longer stops at the core edge.

## Inputs

| Item | Value |
|---|---|
| Tile records | `layout/records/20261224-83b43eb/{x1y1,x2y1,x1y2,x2y2}/`, written by `layout/run.sh --all` at revision `83b43eb`: one complete tile record per position (synthesize, place-and-route, DRC, LVS, ERC, SPEF, STA) |
| Fabric record | `layout/fabric-2x2/records/20261224-d445c14/`, written by `layout/fabric-2x2/run.sh` (default `--tile-record`) at revision `d445c14`: `tiles.json` (the standalone check), `assemble.json`, `fabric_2x2.gds`, `fabric_2x2.lvs.v`, the extracted netlists, one envelope per step, `summary.json` |
| Tool | klt `0.10.9` for every step (`provenance.klt_git_commit` `af4268097dde4c…`, the `v0.10.9` release tag; the pin lives in `signoff.yml`). The pin moved from v0.10.0 for `power.straps[].extend_to_boundary` (klayout-tools#9948): the fix merged after v0.10.5 was cut, so v0.10.8 is the first release that carries it and v0.10.9 the current release |
| Engine, PDK | KLayout `0.30.12` (the `flow/toolchain.json` pin, enforced by the engine gate) for every step; OpenROAD `26Q3-1510-g6cb3f2b704`; Yosys `0.67+post`; IHP-Open-PDK `ihp-sg13g2` v0.3.0 (`PDK_ROOT`); `KLT_YOSYS_TIMEOUT_S=3600` |
| Plan | `layout/pin-plan.py` → `layout/requests/positions/<pos>/place-and-route.json`; `python3 layout/pin-plan.py --check` exits 0 on the committed requests |
| Stamped RTL | unchanged (`rtl/common/rtl/`, `reuse.lock.json`); the synthesized netlist is the same 181-cell netlist as every record since #9 (`netlist_sha256` `0ce67b67…`) |

The tile run took 7 min 29 s for the four positions (synthesize through STA
with SPEF) and the fabric run 53 s, on a co-tenanted 16-vCPU host whose 1-min
load average read 15.2 at the start and 5.7 at the end of the tile run.

## The request

A preset takes no straps, so the tile's PDN is now the documented `sg13g2`
recipe written out as explicit straps — the preset's own geometry, with the
opt-in on the two top metals — in `layout/pin-plan.py`:

```json
"power": {
  "power_net": "VDD",
  "ground_net": "VSS",
  "straps": [
    { "layer": "Metal1",    "width_um": 0.44, "pitch_um":  7.56, "offset_um": 0,    "followpins": true },
    { "layer": "TopMetal1", "width_um": 2.2,  "pitch_um": 75.6,  "offset_um": 13.6, "spacing_um": 4.0, "extend_to_boundary": true },
    { "layer": "TopMetal2", "width_um": 2.2,  "pitch_um": 75.6,  "offset_um": 13.6, "spacing_um": 4.0, "extend_to_boundary": true }
  ]
}
```

Everything else in the request is that of `20261216-55d0c0d`: the same
floorplan (`utilization_pct` 40, `core_margin_um` 4.0, `CoreSite`), the same
slot grid and pin constraints of ADR-0006, the same seed. The envelope reads
`power.preset: null`, `power.pdn: true`, `power.tapless: true`, so the item-11
`power.tapless` reading the grader relies on is unchanged in kind.

## Standalone tiles: the straps reach the die edges

Read from each record's committed `logic_tile_routed.gds` on the two power
layers, by the shapes' DEF net name (identical in all four positions):

| Strap | `20261216-55d0c0d` (preset, klt 0.9.0) | `20261224-83b43eb` (opt-in, klt 0.10.9) |
|---|---|---|
| `TopMetal2` `VDD`, y = 26.26 … 28.46 µm | x = 4.32 … 97.92 µm | x = 0 … 102.315 µm (the die's west and east edges) |
| `TopMetal2` `VSS`, y = 20.06 … 22.26 and 95.66 … 97.86 µm | x = 4.32 … 97.92 µm | x = 0 … 102.315 µm |
| `TopMetal1` `VDD`, x = 23.02 … 25.22 µm | y = 10.71 … 95.13 µm | y = 0 … 102.315 µm (the die's south and north edges) |
| `TopMetal1` `VSS`, x = 16.82 … 19.02 and 92.42 … 94.62 µm | y = 6.93 … 98.91 µm | y = 0 … 102.315 µm |

The routed DEF's `SPECIALNETS` carry the same endpoints
(`DIEAREA ( 0 0 ) ( 102315 102315 )`, 1000 DBU/µm):

```text
+ ROUTED TopMetal2 2200 + SHAPE STRIPE ( 0 27360 ) ( 102315 27360 )
NEW TopMetal1 2200 + SHAPE STRIPE ( 24120 0 ) ( 24120 102315 )
NEW TopMetal2 2200 + SHAPE STRIPE ( 0 96760 ) ( 102315 96760 )
NEW TopMetal2 2200 + SHAPE STRIPE ( 0 21160 ) ( 102315 21160 )
NEW TopMetal1 2200 + SHAPE STRIPE ( 17920 0 ) ( 17920 102315 )
NEW TopMetal1 2200 + SHAPE STRIPE ( 93520 0 ) ( 93520 102315 )
```

There is one VDD and two VSS straps per layer: the next VDD strap of the
75.6 µm pitch would lie at x = 99.72 µm (y = 102.96 µm on `TopMetal2`), beyond
the core, and pdngen does not draw it. That is the PDN every record has had
since #9; only its extent changed.

`layout/fabric-2x2/assemble.py --check-tiles` verifies this from the four
standalone streams before anything is assembled (`tiles.json` in the fabric
record): each tile's `VDD` and `VSS` reach both of its shared die edges on a
power layer, `VDD` and `VSS` do not touch, and the two tiles of every shared
edge list the same straps for it, in layer and in position:

| Shared edge | Straps that meet (layer : net : extent along the edge, µm) |
|---|---|
| X1Y1 east — X2Y1 west (x = 102.315) | `TopMetal2` : `VDD` : 26.26–28.46; `VSS` : 20.06–22.26 and 95.66–97.86 |
| X1Y2 east — X2Y2 west (x = 204.63) | the same three on `TopMetal2` |
| X1Y2 north — X1Y1 south (y = 102.315) | `TopMetal1` : `VDD` : 23.02–25.22; `VSS` : 16.82–19.02 and 92.42–94.62 |
| X2Y2 north — X2Y1 south (y = 102.315) | the same three on `TopMetal1` |

The PDN does not depend on the position (the request differs only in its pin
constraints), so facing straps coincide by construction; the check is what
makes that a verified statement rather than an assumption.

One visible change beside the straps: pdngen now reports its supply pins on
the east edge (`VDD` at (101.315, 27.36) µm and `VSS` at (101.315, 96.76) µm,
`TopMetal2`) instead of on the south and north edges, and labels each supply
once per strap layer (`TopMetal1/25` and `TopMetal2/25`). `pins[]` counts per
edge are therefore 88 / 10 / 8 / 87 (north / east / south / west) for X1Y1
against 89 / 8 / 9 / 87 before — the same 8 track pins per edge and the two
supply pins now on the east edge. `layout/check-pin-abutment.py --position
<pos>` reads **abutment satisfied** on all four envelopes.

## Fabric: direct abutment, stitching disabled

The assembler places the four tiles on the 102.315 µm pitch and writes
nothing else: `build()` no longer has a stitch step, `fabric_2x2` carries no
geometry on any layer, and a shape found in it is a finding. The check
re-derives the supplies from the written stream, not from a stitch list:

- each copy's geometry digests to its committed tile and its pin labels are
  that tile's prefixed with the coordinate (`geometry_sha256` per position in
  `assemble.json`);
- all 32 fabric links are joined by the abutment, square to it, and nothing
  else joins across a shared edge;
- across each of the 4 shared edges, the `VDD` straps of the two sides pair
  up with each other and so do the `VSS` straps, same layer and same span
  within 0.005 µm (`check.supply.shared_edges[].contacts` in
  `assemble.json`: the three contacts per edge listed above);
- `VDD` is one group of tiles `{x1y1, x1y2, x2y1, x2y2}` and so is `VSS`
  (`check.supply.connectivity`), and the two never touch on `TopMetal1` or
  `TopMetal2` (0 shorts).

`fabric_2x2.gds` (sha256 `ab999e93eb47…`, 204.63 × 204.63 µm) was written
twice from the same tiles, before and after a cosmetic change to the
assembler's report, and is byte-identical.

`--self-test` rejects a copy displaced by 1 µm (44 findings) and by one
database unit (26), one rotated 90° (58), the tiles of X1Y1 and X2Y1 swapped
(171), the supply straps of X1Y1 cut 2 µm short of its east die edge (the
core-bounded PDN of the earlier records: `X1Y1: VDD does not reach its east
die edge across the edge shared with X2Y1` and the same for `VSS`; each
supply is still one group through the other three edges, which is why the
check judges every edge and not only the groups), a `VSS` shape laid
over a `VDD` strap (`VDD and VSS touch on layer 134/0`, in the standalone
check too), a signal bridge, a supply strap and a VDD-to-VSS via added at the
fabric top, the shared `TopVia2` cut removed, and a stream written with twice
the tile database unit; the real assembly and the real standalone tiles pass.
`check-run-status.sh` passes on the new default `--tile-record`.

## Fabric: DRC and LVS

- **DRC** `clean`, 0 violations, 60 rules, the deck scope and gaps of the
  v0.10.x records: `rules_skipped` are the 8 MIM/n-well rules with no
  applicable geometry, `unchecked_rules` the 7 disclosures below. Straps
  ending flush against the straps of the neighbouring tile add no violation.
- **Extraction** 1 422 nets, exactly as in `20261216-55d0c0d`: 32 fewer than
  four separate copies for the 32 inter-tile links and 6 fewer for the supply
  merges (three strap joins per supply), which is the net arithmetic of the
  described fabric reached without a stitch.
- **LVS** against the derived reference `match`: 1 422 layout nets, 1 420
  reference nets, 1 487 matched; 0 errors; the 2 standing disclosures
  (`topology.power_only_pruned`, `topology.top_level_pins_anchored` with all
  700 top-level pins anchored). **Power connectivity `match`**: 6 176
  instances, every `VDD` pin on one net and every `VSS` pin on another, 0
  findings — the check that read `mismatch` ("reaches 4 distinct nets") on
  abutted core-bounded tiles.
- **Per-copy control** `match` × 4: each copy extracted on its own against
  its own committed netlist, 365 nets each, power `match` × 4.

The LVS reference is derived exactly as in #193 (the four committed gate-level
tile netlists inlined at their coordinates; 752 cells, 24 ports of 700 bits).

## Tile: DRC, LVS, ERC, STA

- **DRC** `clean`, 0 violations, 60 rules. `coverage.unchecked_rules` has 7
  entries against the 5 the v0.10.0 record lists: `NW.b1` and the four `pSD.*`
  disclosures as before, and two the v0.10.0 record did not list, `Cnt.g1`
  and `Cnt.g2` (pSD space to and overlap of Cont on nSD-Activ, `14/0`). They
  are disclosures of rules the curated deck does not implement, not
  violations. `NW.b1` still
  means **a clean DRC is not a claim about different-net well spacing**, and
  **DRC `clean` is the curated deck's scope only**, not a foundry sign-off.
- **LVS** (gate level, standard cells abstracted) `match`, power connectivity
  `match` (1 546 / 1 548 / 1 537 / 1 545 instances for X1Y1 / X2Y1 / X1Y2 /
  X2Y2), 365 layout nets.
- **ERC** `erc_status: clean`, 0 findings, `VDD` and `VSS` one island each;
  antenna `pass` on 629/629 gates with `antenna_ratio_max` 200.0. Worst
  `antenna_ratio`: 69.48 (X1Y1), 69.70 (X2Y1), 72.49 (X1Y2), 77.82 (X2Y2), a
  2.6× margin at the worst. The n-well tap stays disclosed, not declared.
- **STA** at the ratified 20.0 ns period, propagated clock, SPEF from the
  routed tile (`nets_annotated` 365 / 365), setup / hold slack in ns:

| Position | slow_1p08V_125C | typ_1p20V_25C | fast_1p32V_m40C |
|---|---|---|---|
| X1Y1 | 17.6333 / 0.05228 | 18.5151 / 0.03317 | 19.0307 / 0.02489 |
| X2Y1 | 17.3813 / 0.05883 | 18.3603 / 0.03705 | 18.9293 / 0.02750 |
| X1Y2 | 17.4156 / 0.05959 | 18.3825 / 0.03750 | 18.9414 / 0.02780 |
| X2Y2 | 17.4484 / 0.06785 | 18.4032 / 0.04238 | 18.9556 / 0.03108 |

0 setup and 0 hold violations at every corner of every position; each figure
equals the one `measurements/20261216-fabric-abutment.md` quotes for the same
position.

**The signal layout did not change.** Die 10 468.4 µm², core 8 491.39 µm²,
utilization 43.8462 %, wirelength 14 118 / 15 249 / 14 906 / 15 981 µm,
global-route usage 15.5 / 16.4 / 16.3 / 17.2 % (worst layer 35.8 / 35.8 /
38.1 / 40.1 %), 0 route DRC violations and 0 antenna violations — each figure
is that of `20261216-55d0c0d`, and every STA slack above is equal to the
baseline's. The straps grow only through the core margin the signal routing
does not use, so extending them moved no wire. The tile was not shrunk and
nothing was narrowed.

## Tool integration (what moving the pin to v0.10.9 changed in the flow)

- **Paths.** klt 0.10.9 reports `{"path": null, "scope": "external"}` for
  every input under a directory git excludes, and no output paths at all for
  a request anchored in one (issues #9454, #9460, #9510). With the requests in
  the ignored `flow/build/`, the first run under v0.10.9 could not find its
  synthesized netlist (`place-and-route: NOT RUN`), and once it did, `klt
  drc/lvs/erc --check` had nothing to re-hash (`drifted` / `unverifiable`,
  exit 3 and 4). Two changes fix that: `.gitignore` keeps the per-design
  directories under `flow/build/` un-excluded as request anchors (their
  contents is still ignored), and `flow/klt-flow.sh` and
  `layout/fabric-2x2/run.sh` run DRC, LVS, ERC and the parasitic extraction on
  the record's own copies of the stream and netlists. Every envelope now names
  a path a clean checkout has (`layout/records/20261224-83b43eb/x1y1/
  logic_tile_routed.gds`, scope `repo`), the extracted gate-level netlists are
  committed beside the streams, and all `--check` passes exit 0.
- **Engine.** `klayout_version_mismatch: true` on every KLayout-engine step,
  as on the v0.10.0 record: klt 0.10.9 was tested against KLayout 0.30.14 and
  the pin is 0.30.12. The engine that ran is the pinned one in every record;
  deck hash and rule counts are comparable within it only.
- **Pin.** The pin moved from the v0.10.0 release tag to v0.10.9 in
  `signoff.yml`, `flow/toolchain.json`, the engine-gate hint and the item-9
  inventory; the signoff report and the item-9 and item-10 attestations are
  regenerated for it.

## Claim boundary — what this record does NOT establish

- **No bitstream-level test on the physical fabric.** Unchanged from
  `20261216-fabric-abutment.md`: the 636 configuration ports and 4 clocks
  still have no load path other than being driven.
- **No timing, area or power claim for the fabric.** The tile STA is per
  position; the fabric's inter-tile links were not timed. The fabric's ERC
  was not run.
- **DRC `clean` is the curated deck's scope only**, with the 7 unchecked-rule
  disclosures above.
- **The supply straps are the preset's, not a re-designed PDN.** Their IR
  drop, electromigration and the ripple of one net over four tiles were not
  analysed; this record establishes connectivity and geometry only.
- **Four position variants, one seed each**, as before. The manifest still
  cites the crossed-plan tile `20261030-09fa1bd` for items 2–5 and 11;
  re-citing these records is the manifest re-citation item in `ROADMAP.md`.
- **The four-corner fabric is the only size checked.** An edge or interior
  tile of a larger fabric would need variants of its own (ADR-0006).

## Friction filed at 2AMLogic/klayout-tools

- #10993 (new, this run): under klt 0.10.9 a request in a git-ignored
  directory reports no output paths, and `--check` cannot re-hash an excluded
  input. It is documented behaviour (issues #9454, #9460, #9510) — it is what
  makes a committed envelope name only files the checkout has — but a
  `build/` directory is ignored as a whole in most repositories, so the
  handles vanish without a warning. Worked around here as described under
  "Tool integration"; no verdict depends on the workaround.
- #9946 (no request field to reach the die boundary) was closed by #9948 and
  is what this record integrates.
- #9935 (`klt lvs` `flatten_reference` flattens library-cell stubs), filed
  from #189, is open and worked around as before.
