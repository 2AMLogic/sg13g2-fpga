# 2×2 fabric assembled from the tile that stores its own configuration (issue #248)

**Functional and physical only. No timing:** no STA, no SDF or SPEF, and no
setup, hold or Fmax claim (#249). Experimental: ADR-0006 stays in force.

Layout record: `layout/fabric-2x2-cfgmem/records/20261230-586e220/` (`summary.json` has
every verdict and exit status). Simulation logs and input hashes: this
directory. Tile: `layout/tile-cfgmem/records/20261228-303a5aa/`, used
unchanged (GDS sha256 `a7b5bc60…`, netlist `c1f2a4e6…`). Tools: klt 0.10.9,
KLayout 0.30.12, Icarus 13.0, PDK `fetched:0.3.0`.

## Commands

```sh
export KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
layout/fabric-2x2-cfgmem/run.sh
verification/fabric-2x2-cfgmem.sh --record layout/fabric-2x2-cfgmem/records/20261230-586e220 --out <new dir>
```

## Connectivity across the seams

| Across | Lanes | Joined |
|---|---|---|
| ordinary inter-tile tracks | 32 | 32 |
| `FrameData`, both east–west pairs | 2 × 32 | 64 |
| `FrameStrobe`, both north–south pairs | 2 × 20 | 40 |

Each contact is square (cross offset 0 within 5 nm), and there is no other
signal contact across a shared edge. The metal and via connectivity of the
flattened stream groups the 548 signal pin labels into exactly the 204 nets
the fabric asks for. That covers the unused strobe lanes 5..19 by pin
identity: 15 of 15 per column. **No pin mismatch was found**, so the tile is
unchanged.

LVS cannot make that last check. It reports `match` with 30 `hints.rejected`
entries, the 15 unused lanes of each column, which are pure pass-through nets
(filed as 2AMLogic/klayout-tools#12104). The geometric check above is what
covers them.

## Clocks

None of the four `clk` pins is routed or joined by the layout. Each is a
separate fabric port `<pos>_clk` (Metal3):

| Pin | (x, y) µm | Where | Who must provide the clock |
|---|---|---|---|
| `x1y1_clk` | 0.36, 188.885 | fabric west edge | an outside route to the edge |
| `x1y2_clk` | 0.36, 35.7 | fabric west edge | an outside route to the edge |
| `x2y1_clk` | 153.545, 188.885 | internal X1\|X2 seam | **not provided**: needs a route over the tile, or a changed tile pin plan |
| `x2y2_clk` | 153.545, 35.7 | internal X1\|X2 seam | **not provided**, as above |

The test harness ties all four to 0 (the reference design is combinational).
The layout therefore has no working clock distribution. The latch storage
needs no clock; the BEL flip-flops do.

## DRC, extraction, LVS, supplies

| Check | Result | Exit |
|---|---|---|
| `klt drc` | clean, 0 violations. Skipped, as in the tile records: `metal5.enclosing.mim.1`, `mim.enclosing.topvia1.1`, `nwell.enclosing.nactiv.{1,dig.1,hv.1}`, `nwell.space.nactiv.{1,dig.1,hv.1}`. No density check | 0 |
| `klt extract` | ok | 0 |
| latch `D`/`GATE` comparison, extracted SPICE vs Verilog by `Q` (`check-latches.py`) | match, 632 latches | 0 |
| `klt lvs` | match, power connectivity match | 0 |
| `klt erc` | clean; antenna pass on 5750/5750 gates; `VDD` and `VSS` one island each | 0 |
| assembly supply check | one connected group of four tiles per supply, 0 VDD–VSS shorts | 0 |

Planted faults:

| Control | Expected finding (observed) | Exit |
|---|---|---|
| DRC: 0.05 µm Metal3 sliver beside the fabric | `metal3.width.1`, 1 violation | 3 |
| LVS: `D` nets of two X2Y1 latches exchanged in the reference | `mismatch`: 2 `topology` entries beyond the clean run's | 3 |
| supply: all four `VDD` TopMetal2 crossings of the X1\|X2 seam cut | `erc.expected_short_missing` ×2 (`x1y1_VDD` not joined to `x2y1_VDD`, `x2y2_VDD`) | 3 |
| lanes: `FrameData[0]` and `[1]` pin labels and DEF net names exchanged in all four tiles, then re-extracted | latch comparison `mismatch`: 32 `D` pins on the other lane of their row | 3 |

The supply control's envelope is kept without its per-gate list.

## Frame streams through the assembled netlist

Zero delay, on `fabric_2x2.lvs.v` of the record (the driver checks it is the
reference the LVS envelope matched), with the PDK cell models.
`verification/fabric-2x2-cfgmem/tb_fabric_cfgmem.v` reads the stream words and
drives `FrameData` at the west edge (`x1y1`, `x1y2`) and `FrameStrobe` at the
south edge (`x1y2`, `x2y2`), holding data across each strobe's fall and then
inverting it. All latches start unknown. The `.cfg` file is only an oracle.

| Run | Held bits vs `cross_tile.cfg` (632) | Reference checks | Log |
|---|---|---|---|
| `cross_tile.bin`, unmodified | 0 mismatches, 0 unknowns | **96 checks, 0 failures** | `logs/cross_tile.sim.log` |
| `perturbed.bin` | 1 mismatch, 0 unknowns | 96 checks, 32 failures | `logs/perturbed.sim.log` |
| `cross_tile.bin`, `FrameData[3]` cut inside X1Y1 (scratch netlist) | 0 mismatches, 5 unknowns | 96 checks, 40 failures | `logs/cut.sim.log` |

The bench supplies, from the unchanged
`verification/gatelevel/fabric_2x2_harness.vh`:

- three loopbacks for the absent `CAP_*` ring: `x2y1_e_out[3]`→`x2y1_w_in[0]`,
  `x1y1_w_out[3]`→`x1y1_e_in[0]`, `x1y1_n_out[3]`→`x1y1_s_in[0]`;
- 19 forced LUT input pins: all four of u0 (the stimulus) and `I[3:1]` of
  u1..u5 (zero). No inter-tile or frame net is forced.

The frame source (stream parsing, row data registers, column strobe decode) is
bench code. It is not in the layout and not in any area figure here. X1Y2 and
X2Y2 are configured and checked bit for bit, but the reference design uses no
LUT in them.

## Area

| | µm² |
|---|---:|
| assembled 2×2 of latch tiles (306.37 × 306.37 µm) | **93,862.6** |
| baseline fabric (41,873.4) + default loader ECO, `layout/loader/records/20261229T113832Z-87231f0` (80,480) | 122,353.4 |
| ratio | **0.767** |

The 93,862.6 µm² is the four abutted tile dies: logic, 632 latches, frame
pass-through wiring, per-tile PDN and each tile's own internal clock buffers.
It includes **no** fabric-level clock route and **no** frame source. The
122,353.4 µm² is the sum of two separate footprints; it includes the loader,
which is a frame source, and no route between loader and fabric (#250). So the
ratio is not like for like: the latch side still lacks its frame source.

The 0.80× of `measurements/20261228-tile-cfgmem-storage.md` used the older
loader die (41,873.4 + 75,878.2 = 117,751.6 µm²) and the same four tile dies.

## Not covered

Timing, including the latches' data-to-strobe setup and hold and the
unbuffered frame nets across two tiles; clock distribution; a frame source in
silicon; the FF path; routing and LUTs the reference design does not use.
