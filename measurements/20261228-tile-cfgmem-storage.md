# Configuration storage inside the LOGIC4 tile: latch and flip-flop, measured against the base tile and the external loader (issue #239)

Question: the routed tile exposes its 158 configuration bits as the raw
port `cfg[157:0]` and stores nothing (ADR-0006), so the 2×2 fabric hangs
them off exterior edges and an external loader larger than the fabric drives
them (#229, #234). What does it cost to hold those 158 bits inside the tile
behind the FABulous frame interface, as a transparent latch per bit (what
FABulous's generated `ConfigMem` uses) and as a flip-flop per bit, and does
the cheaper tile place and route?

Append-only. The records are `measurements/20261228-tile-cfgmem/` (the
simulation verdicts, the mapped netlists, the `klt synthesize` envelopes and
the area accounting) and `layout/tile-cfgmem/records/20261228-303a5aa/` (the
physical trial of the latch tile through `flow/klt-flow.sh`). **A
single-tile study.** ADR-0006, the tile specification and every record it
cites stay in force: nothing here changes the stamped tile, the 2×2 fabric or
the loader.

## Result

- **A latch per bit adds 4,873.5 µm² of cells to the tile's 3,557.4 µm²
  (×2.37); a flip-flop per bit adds 10,744.9 µm² (×4.02).** The latch
  storage is one `sg13g2_dlhq_1` per bit with no write-control logic at all
  — the frame strobe is the latch enable and the frame data its input. The
  flip-flop storage is, cell for cell, the external loader's per-tile
  storage block (`logic4_cfg_regs`: a flip-flop, a write mux and a share of
  19 buffers per bit), because the library's usable flip-flops have no
  enable.
- **The latch tile places and routes on the tile flow at the baseline's
  floorplan settings: a 23,465.6 µm² die (153.2 µm square, 2.24× the
  baseline's 10,468.4 µm²), 139 pins against 193, route DRC 0, `klt drc`
  clean, `klt lvs` match, `klt erc` clean** (antenna `pass` on 1456 of 1456
  gates). No `cfg[*]` port remains: the tile exposes the FABulous frame
  interface (32 `FrameData` in from the west, 20 `FrameStrobe` in from the
  south, both passed on to the east and the north), one `clk`, the 32 track
  pins and the two supplies.
- **Both storage options hold all 158 bits of frame transactions as the
  committed map says, and the bits configure the stamped tile logic**: the
  same bench passes at the RTL, on both mapped netlists with the PDK's cell
  models, and on the latch tile's routed netlist. Two deliberately broken
  stores fail it.
- **For a fabric above 2×2 this is the option ADR-0006 left open, and it is
  the cheaper one where the loader was the alternative.** The latch tile is
  0.555× the loader's mapped area per tile; a 2×2 of latch tiles and no
  loader is 93,862 µm² of tile dies against 117,752 µm² for the baseline
  tiles plus the laid-out loader. What it buys beyond area is the interior
  tile: one tile for every position, with the frame chain meeting across
  each abutment as the tracks do.

## What was built (`rtl/experimental/`, new here; not stamped material)

| File | What |
|---|---|
| `logic_tile_cfg_latch.v` | `logic4_cfg_latch_store`: one transparent-high latch per held bit — the `config_latch` of the stamped `Fabric/models_pack.v`, transparent while `E` is high — enabled by its frame's `FrameStrobe` bit and fed by its frame's `FrameData` bit; `logic_tile_cfg_latch`: that store, the stamped `logic_tile_routed` instantiated as it is and driven from the held bits, and the frame pass-through (`FrameData_O`, `FrameStrobe_O`) of FABulous's generated tile |
| `logic_tile_cfg_ff.v` | `logic4_cfg_ff_store`: one flip-flop per held bit capturing its frame's `FrameData` bit on a rising edge of `clk` while its frame's `FrameStrobe` bit is high, with the async active-low `rst_n` of `rtl/fabric-2x2/logic4_cfg_regs.v`; `logic_tile_cfg_ff`: the same wrapper around it |
| `logic_tile_cfg_latch_qn.v` | The latch tile with its storage written exactly as FABulous's generated `LOGIC4_ConfigMem` writes it: `config_latch` instances with `QN` open. Kept for the figure below; not a candidate |

Frame-to-bit map, read from `verification/bitstream-2x2/logic4_configmem.map`
(the same 158 rows for each of the four tiles; `verification/bitstream/
logic4_configmem.map` for the single-tile harness): held bit `k` is frame
`q`, `FrameData` bit `b`, with `q = 4, b = k + 2` for `k < 30` and
`q = 3 − (k − 30)/32, b = (k − 30) % 32` otherwise — that is
`cfg[157:0] = {f0, f1, f2, f3, f4[31:2]}` as `logic4_cfg_regs.v` reads it.
Frame 4's bits 0 and 1 and frames 5..19 hold no bit. The driver checks the
RTL's frame and bit against the map for all 158 bits before anything runs
(`measurements/20261228-tile-cfgmem/map.txt`); the bench's model is the map
itself.

## Simulation (`verification/tile-cfgmem.sh`, `verification/tile-cfgmem/tb_logic_tile_cfgmem.v`)

Every check compares all 158 held bits (the tile's internal `cfg` net,
4-state) with a model built from the map, and the two frame pass-throughs
with their inputs; the tile logic under the held bits is compared with the
stamped `logic_tile_routed` under the model on 64 random track vectors per
configuration (256 per run). Functional only, zero delay at gate level: no
timing.

| Run | DUT | Verdict | Log |
|---|---|---|---|
| RTL | `logic_tile_cfg_latch` | **PASS, 3374 checks, 0 failures** | `logs/rtl_latch.sim.log` |
| RTL | `logic_tile_cfg_ff` | **PASS, 3377 checks, 0 failures** | `logs/rtl_ff.sim.log` |
| gate level, mapped by `klt synthesize` | `logic_tile_cfg_latch` (158 `sg13g2_dlhq_1`) | **PASS, 3374 checks, 0 failures** | `logs/gl_latch.sim.log` |
| gate level, mapped | `logic_tile_cfg_ff` | **PASS, 3377 checks, 0 failures** | `logs/gl_ff.sim.log` |
| gate level, as routed (`routed-bench/`) | `logic_tile_cfg_latch.routed.v`, sha256 `c1f2a4e6…` (158 latches, 5 `sg13g2_antennanp`, 3 `sg13g2_buf_16`, 8 `sg13g2_buf_1` among its 351 cells) | **PASS, 3374 checks, 0 failures** | `routed-bench/logs/routed_latch.sim.log` |
| negative control | `logic_tile_cfg_latch_mut_stuck_frame`: every latch on `FrameStrobe[0]` | **FAIL, 2651 failures** | `logs/mut_latch.sim.log` |
| negative control | `logic_tile_cfg_ff_mut_ungated`: every register captures every edge | **FAIL, 3611 failures** | `logs/mut_ff.sim.log` |

What the 3374 / 3377 checks are (the flip-flop tile has three more: reset):

- **Every frame** (0..19) written with ones, then a walking one and a
  walking zero over its 32 bits: 20 × 65 checks.
- **Unused positions.** With the five used frames configured, `FrameData`
  changed and each of frames 5..19 strobed in turn: all 158 bits hold (15
  checks). Frame 4 written with its bits 0 and 1 set: only bits 31..2 of the
  tile move, and nothing else (2 checks).
- **Writes to a used frame preserve the other frames' bits**: each of frames
  0..4 rewritten in turn against the model (5 checks).
- **The storage rule of the variant** (6 checks each). *Latch, data-valid
  rule through the strobe window*: the frame's bits follow `FrameData` from
  the moment its strobe rises (transparent) through every change of
  `FrameData` while the strobe is high; the value held is the `FrameData`
  present when the strobe falls; nothing after the fall reaches them, and
  nothing reaches them with no strobe. So `FrameData` must be valid around
  the strobe's falling edge — physically the `D`-to-`GATE` setup and hold of
  `sg13g2_dlhq_1` — and is free to change before and after.
  *Flip-flop, capture rule*: a strobe with no rising edge of `clk` under it
  writes nothing; the bits take `FrameData` at the first rising edge under
  the strobe; a later edge under the same strobe overwrites (the last edge
  wins); with the strobe low no edge writes. So `FrameData` and `FrameStrobe`
  must meet their setup and hold against `clk`, and a strobe that spans
  several clock edges commits the last `FrameData`.
- **2000 random frame writes** against the model.
- **The committed single-tile streams**, `top_io.bin` and `top_reg.bin`
  (`verification/bitstream/`), unpacked into frame writes by the vendored
  `configmem_frames.py`: each of the 40 frame records checked as written,
  the map model of each stream equal to its recorded `.cfg`, and all 158
  held bits equal to it — `top_io.cfg` = `000aa000…08080`,
  `top_reg.cfg` = `003002a0…1aaaa` — with the tile logic under each stream
  equal to the stamped tile's under it (64 track vectors each).

## Mapped area (`measurements/20261228-tile-cfgmem/area.txt`, `*.synthesize.json`)

`klt synthesize` 0.10.9 → Yosys 0.67+post on
`sg13g2_stdcell_typ_1p20V_25C` (sha256 `7677a891…`), the deck, engine and
release of the four tile records of `layout/records/20261224-83b43eb/`, with
the tile request's 20 ns clock: the request of
`layout/tile-cfgmem/requests/synthesize.json` for the latch tile and the same
without `latch_map` for the others. The base tile mapped in the same run as
a control reproduces the record's 3,557.4336 µm² and its cells exactly.
The split is Yosys's own `stat` per module (`*.stats.json`): in every tile
the stamped `logic_tile_routed` maps to 3,557.4336 µm², so the whole
difference is the storage.

| | Cells | Mapped cell area | Increase over the base tile |
|---|---:|---:|---:|
| base tile `logic_tile_routed` (control = record) | 181 | **3,557.4336 µm²** | — |
| **latch tile** `logic_tile_cfg_latch` | 339 | **8,430.9120 µm²** | **+4,873.4784 µm², ×2.370 (+137.0 %)** |
| — its storage `logic4_cfg_latch_store` | 158 | 4,873.4784 µm² = 158 × `sg13g2_dlhq_1` (30.8448) | no write-control logic, no buffer |
| flip-flop tile `logic_tile_cfg_ff` | 516 | 14,302.3104 µm² | +10,744.8768 µm², ×4.020 (+302.0 %) |
| — its storage `logic4_cfg_ff_store` | 335 | 10,744.8768 µm² = 158 × `sg13g2_dfrbpq_1` (48.9888) + 158 × `sg13g2_mux2_1` (18.144) + 19 × `sg13g2_buf_1` | the write mux is the local write-control cost, 2,866.8 µm² |
| literal `ConfigMem` form `logic_tile_cfg_latch_qn` | 655 | 14,164.4160 µm² | +10,606.9824 µm², ×3.982 |
| — its storage `logic4_cfg_latch_qn_store` | 158 × `config_latch` | 10,606.9824 µm²: 316 × `sg13g2_dlhq_1` + 158 × `sg13g2_inv_1` | two latches per bit (below) |
| external loader per tile (#229; `cfg_loader` + 4 × `logic4_cfg_regs`, 2,115 cells, ÷ 4) | — | 15,200.6369 µm² = storage 10,744.8768 + frame handling 4,455.7601 | — |

- **Mapped cell types, latch tile:** 158 `sg13g2_dlhq_1`, 57 `sg13g2_mux4_1`,
  20 `sg13g2_mux2_1`, 20 `sg13g2_nor2_1`, 20 `sg13g2_nor2b_1`, 16
  `sg13g2_a21oi_1`, 16 `sg13g2_a22oi_1`, 16 `sg13g2_inv_1`, 4 `sg13g2_buf_1`,
  4 `sg13g2_dfrbpq_1`, 4 `sg13g2_nor3_1`, 4 `sg13g2_tiehi` — the base tile's
  181 cells unchanged plus the latches. **Flip-flop tile:** the same 181
  plus 158 `sg13g2_dfrbpq_1`, 158 `sg13g2_mux2_1` and 15 more
  `sg13g2_buf_1`.
- **Against the loader.** The latch tile is 0.555× the loader's 15,200.6 µm²
  per tile and the flip-flop tile 0.941×. Storage against storage, the
  latch costs 0.4536 of the flip-flop's 10,744.9 µm²: 30.8 µm² per bit
  against 68.0. The in-tile stores hold the same 158 bits the loader's
  `logic4_cfg_regs` holds and need no share of the loader's frame
  handling — but they do not *replace* it: something must still turn the
  stream into `FrameData` and a one-hot `FrameStrobe` (below).
- **`latch_map`.** `dfflibmap` maps flip-flops only, so an inferred latch
  survives as a bare `$_DLATCH_P_` that place-and-route cannot place; the
  latch request's `latch_map.positive` names the library latch
  (`sg13g2_dlhq_1`, `GATE`, `D`, `Q`, transparent while `GATE` is high, the
  polarity the liberty declares; `latch_map.validated: true`). The library's
  other latches carry an async reset (`sg13g2_dlhrq_1`, 27.2 µm², smaller)
  that `latch_map`'s 1:1 pin substitution cannot tie off; `sg13g2_lgcp_1`
  and `sg13g2_slgcp_1` are clock-gating cells marked `dont_use`.
- **The literal FABulous `ConfigMem` costs twice.** `config_latch` has a
  second output `QN` that no tile reads; `klt synthesize` keeps module
  hierarchy ("Synthesis is never flattened", its own documentation), so an
  instance with `QN` open keeps the latch behind `QN` and the inverter
  feeding it: 316 latches for 158 bits, 14,164.4 µm² — more than the
  flip-flop tile. A FABulous-generated `ConfigMem` dropped into this flow
  as generated would read 2.2× its own storage; `logic_tile_cfg_latch.v`
  declares the same latch per bit itself to avoid that.

## Physical trial of the latch tile (`layout/tile-cfgmem/records/20261228-303a5aa/`)

The lower-area variant. `layout/tile-cfgmem/run.sh` stages the stamped tile
sources and the experimental wrapper and runs the shared `flow/klt-flow.sh`
(synthesize → place-and-route → DRC → extract/LVS → ERC; no STA). Pin plan
`layout/tile-cfgmem/pin-plan.py`, requests under `requests/`.

| Item | Value | Envelope |
|---|---|---|
| Die / core | **23,465.6 µm²** (153.2 µm square) / 20,207 µm² | `place-and-route.json` |
| Utilization, floorplan → as built | 41.7 % → **42.7 %** (baseline 41.9 % → 43.8 %) | `place-and-route.json` `stages[]` |
| Pins | **139** = 137 signal + `VDD`, `VSS` (baseline 193 = 191 + 2) | `place-and-route.json` `pins[]` |
| Routed wire | 26,423 µm; 411 signal nets, 0 unrouted, 0 partial; route DRC 0, antenna 0; global-route overflow 0 (max layer usage Metal2 29 %) | `place-and-route.json` |
| `klt drc` | **clean**, 0 violations (the same six NWell and two MiM rules skipped as the tile records) | `drc.json` |
| `klt lvs` | **match**, power connectivity `match` | `lvs.json` |
| `klt erc` | **clean**; `VDD`, `VSS` one island each, 0 unlabelled; antenna `pass` on 1456/1456 gates, worst ratio 112.4 against 200.0 | `erc.json` |
| Flow's own timing sweep (no I/O constraints, placement parasitics) | 0 setup and 0 hold violations at six corners **for the 4 clocked flip-flops**; the 158 latches are `unclocked_registers` and excluded | `place-and-route.json` `corners[]`, `timing_coverage` |
| `--check` passes | synthesize, drc, lvs, erc: all `match` | `*.check.txt` |

Stream: `logic_tile_cfg_latch.gds` (sha256 `a7b5bc60…`); as-built netlist
`logic_tile_cfg_latch.routed.v` (sha256 `c1f2a4e6…`), which replays the
bench as above.

**Floorplan and pin assumptions.**

- **Floorplan:** the baseline's — `utilization` method at the same 40 %
  target, `core_margin_um` 4.0, aspect 1.0, site `CoreSite`, seed 1, the
  same io layers (`Metal3` on the vertical edges, `Metal2` on the horizontal
  ones), the same clock (20 ns on `clk`), and the tile's PDN (Metal1
  followpins, `TopMetal1` and `TopMetal2` straps with
  `extend_to_boundary`). The die grows with the cell area at that target;
  no other target was tried, so 23,465.6 µm² is what the baseline settings
  give, not a minimum.
- **Tracks:** the 2×2 plan's track groups (`layout/pin-plan.py`, ADR-0006
  decision 1), imported, in the same slots as every baseline position.
- **The frame signals pass through the trial tile**, as FABulous's generated
  tile passes them (`my_buf`, a wire): `FrameData` enters on the west edge
  and leaves as `FrameData_O` on the east; `FrameStrobe` enters on the south
  edge and leaves as `FrameStrobe_O` on the north. Each pair shares one
  range and one order, so `FrameData[i]` on the west and `FrameData_O[i]`
  on the east sit at the same `y` (8.82 + 0.84 i µm), and `FrameStrobe[i]`
  south / `FrameStrobe_O[i]` north at the same `x` (10.08 + 0.96 i µm):
  klt's `pin_abutment` lists all 52 as aligned pairs beside the 4 track
  pairs, and a fabric of this one tile would carry the frame chain across
  every abutment without a wire between tiles. In the first trial, with
  the frame groups given the baseline's wide `cfg` ranges, the two ends of a
  pass-through landed 15.1 µm (data) and 5.8 µm (strobe) apart; the
  ranges now hold exactly the groups' slots, as the track groups' do.
- **Pins per edge:** west 41 (`FrameData[31:0]`, `clk`, `e_in[3:0]`,
  `w_out[3:0]`), east 42 (`FrameData_O[31:0]`, `e_out[3:0]`, `w_in[3:0]`,
  `VDD`, `VSS` on TopMetal2), south 28 (`FrameStrobe[19:0]`, `n_in[3:0]`,
  `s_out[3:0]`), north 28 (`FrameStrobe_O[19:0]`, `n_out[3:0]`,
  `s_in[3:0]`). The frame groups take the edge lengths the baseline gave
  `cfg[*]`; beyond 36 µm on the vertical edges and 29 µm on the horizontal
  ones every edge is free, so the plan is one for every position, interior
  or not.
- **`clk`** stays one pin (the BEL flip-flops; the latch store needs no
  clock and no reset), on the west edge above `FrameData`.

**Two disclosures in the LVS envelope.** The 52 pass-through ports are
declared by `assign` in the reference and joined onto their input nets
before comparing (52 `topology.reference_port_alias_joined` warnings). The
15 strobes of frames 5..19 are two-pin nets — their input port to their
output port, nothing else — so topology cannot tell them apart and the
name-anchored pairing of `FrameStrobe[5..19]` is reported as 15
`hints.rejected` entries beside the `match`: the layout's strobe bits 5..19
could be permuted among themselves without LVS seeing it. The five used
strobes reach the latches and are confirmed. The fill cells are pruned as
in every record.

## What this implies for a 3×3 or 4×4 fabric

- **The interior tile exists and is one tile.** The latch tile carries
  tracks and frame chain on every edge and no configuration port, so 3×3 and
  4×4 need no position-specific variants of the kind ADR-0006 decision 2
  introduced; the question that record left open ("an interior tile has no
  exterior edge for `clk` and `cfg[*]`") is answered for `cfg[*]` by removing
  it. The pin count falls from 193 to 139 per tile.
- **Area.** A 2×2 of latch tiles measures 4 × 23,465.6 = 93,862 µm² of tile
  dies and needs no loader; the baseline 2×2 plus its laid-out loader is
  41,873.4 + 75,878.2 = 117,752 µm² (`measurements/20261228-loader-layout.md`),
  so the in-tile option is 0.80× of it at 2×2, with the same 40 % floorplan
  target the baseline had. Each tile grows 2.24× in die; a 4×4 of them is
  375,450 µm² of tile dies (613 µm square) before the frame source. A
  denser floorplan target was not tried here; the loader routed at 96 %
  as built, and these cells are a quarter of each die.
- **The latch is the configuration storage to carry forward, with its rule
  stated.** It is 45 % of the flip-flop's area and needs no clock, no reset
  and no write logic; what it needs is `FrameData` held valid across the
  falling edge of its `FrameStrobe`, which is FABulous's own protocol (a row
  register per row holds `FrameData`, a two-cycle `long_frame_strobe`
  selects the column), and a timing constraint on it, which this flow does
  not have (the 158 latches are unclocked registers in the tile flow's
  constraints; no STA was run).

**Remaining assumptions, none of them measured here:**

- **Frame distribution is outside the tile.** FABulous's fabric-level
  hardware — `ConfigFSM`, one 32-bit `Frame_Data_Reg` per row, one
  `Frame_Select` per column — is not in the trial and not in any figure
  above. The nearest figure is the loader's frame handling, 17,823 µm² of
  cells for four tiles (#229). A fabric of these tiles assumes it, or
  something like it, at the fabric's edge, and that `FrameData` reaches a
  whole row and `FrameStrobe` a whole column of tiles through the
  pass-throughs, each a routed net across a 153 µm tile with no buffer
  (FABulous's `my_buf` is a wire too).
- **Clock plan.** `clk` is one west-edge pin. An interior tile has no
  exterior edge, so a fabric needs the clock to travel as the frame signals
  do — a pass-through pair like them, or a grid on the top metals — which
  this pin plan does not provide; the baseline's tiles took `clk` on an
  exterior edge. The flip-flop variant would in addition need `rst_n` and
  `FrameData`/`FrameStrobe` synchronous to `clk` on every tile.
- **The 20-bit strobe is FABulous's** (`max_frames_per_col` 20 in
  `fabric_spec.json`); a `LOGIC4` tile stores frames 0..4 only, so 15 strobe
  bits pass through every tile to no end, cost 30 of the 139 pins, and are
  the bits LVS cannot confirm.
- **One utilization target, one seed.** The die is the baseline settings'
  answer for 339 cells; the storage is a quarter of the tile and the frame
  chain's pass-through pins sit in the first 36 µm of each edge.
- **No timing, no signoff.** The bench is zero-delay; the trial ran no STA
  and makes no Fmax or setup/hold claim; DRC skips the tile records' eight
  rules and evaluates no density; the supply check is single-label as the
  tile's.

## Findings

- **No tool defect found.** klt 0.10.9 `synthesize` (with `latch_map`),
  `place-and-route`, `drc`, `lvs`, `erc`, Yosys 0.67+post, OpenROAD, Icarus
  and the vendored adapter behaved as pinned; the trial ran in 85 s.
- **Friction, recorded rather than filed:** (1) `klt synthesize` keeps
  module hierarchy, so FABulous's `config_latch` with `QN` open costs two
  latches per bit — documented behaviour with a flatten control deferred
  upstream; (2) latches whose enable is a data signal are `unclocked
  registers` to the tile flow's constraints, so a latch store has no timing
  check without a dedicated constraint; (3) LVS cannot confirm the identity
  of pure pass-through nets, which a 20-wide strobe with 15 unused bits
  has 15 of.

## Tools (`env.txt` in both records; each envelope's `provenance`)

| Tool | Version | Role |
|---|---|---|
| klt | 0.10.9 (`af4268097dde…`, the `signoff.yml` pin) | `synthesize`, and every step of the trial, through `uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt` |
| Yosys | 0.67+post (`b8e7da6f40ae8`) | mapping |
| OpenROAD | 26Q3-1510-g6cb3f2b704 | place-and-route |
| KLayout | 0.30.12 | DRC, extract, LVS, ERC engines |
| Icarus Verilog | 13.0 (stable) | the bench |
| PDK | ihp-sg13g2 `fetched:0.3.0`, `sg13g2_stdcell_typ_1p20V_25C` | Liberty, LEF, GDS, cell models |

## Commands

```sh
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
export KLT
verification/tile-cfgmem.sh --out measurements/<new-id>                 # simulation, mutants, mapping, area
layout/tile-cfgmem/run.sh                                               # the physical trial (pin-plan.py --check first)
verification/tile-cfgmem.sh --netlist layout/tile-cfgmem/records/<id>/logic_tile_cfg_latch.routed.v \
    --out measurements/<new-id>/routed-bench                            # the bench on the as-built netlist
```

## Files

`measurements/20261228-tile-cfgmem/`: `area.txt` (the accounting, as the
driver printed it), `map.txt`, `tile.vec` (the 40 frame records),
`{latch,ff,latch_qn,base}.synthesize.json` and `.stats.json` (envelopes and
Yosys `stat`), `logic_tile_cfg_{latch,ff,latch_qn}_synth.v` and
`logic_tile_routed_synth.v` (the mapped netlists that were simulated),
`logs/` (compile and simulation logs), `env.txt`, `inputs.sha256`;
`routed-bench/` the same for the routed netlist.
`layout/tile-cfgmem/records/20261228-303a5aa/`: one envelope per step with
its `.rc` and `--check` result, `logic_tile_cfg_latch.gds`,
`logic_tile_cfg_latch.routed.v`, the synthesized and the extracted
netlists, `synthesize.request.json`, `place-and-route.request.json`,
`sources.sha256`.
