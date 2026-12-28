# `rtl/fabric-2x2/` — the 2×2 demonstration fabric description

The 2×2 `LOGIC4` demonstration fabric named by `spec/target-spec.md` row 4,
plus the design used to show a net crossing a tile boundary (issue #80).

## Provenance: what is new here and what is stamped

This directory holds the fabric description, the cross-tile design and the
2×2 pad placement for the I/O mapping tests. Everything the generator actually
builds — the tile descriptions, the switch-matrix lists, the BEL, the models pack, the FABulous script and the
nextpnr source overlay — is the stamped material under
`rtl/common/fabulous/`, copied from `2AMLogic/sky130-fpga` at the commit in
`reuse.lock.json` and **not edited here**. All 59 `reuse.lock.json`
destinations hash to their recorded sha256 after this work.

| File | Origin |
|---|---|
| `fabric.csv` | **New here.** The 4×4 grid with a 2×2 `LOGIC4` core inside a `CAP_*` ring. |
| `cross_tile.v` | **New here.** A six-`lut4_ff_bel` chain that cannot fit in one tile. |
| `io_overlay.py` | Places the vendored harness pad model on the north (`X1Y0`) and south (`X1Y3`) caps for `top_io` and `top_reg`. |
| `cfg_loader.v`, `logic4_cfg_regs.v` | **New here** (issue #229). The configuration loader for the assembled fabric: a FABulous frame stream in, the 632 `cfg` bits of the four tiles held outside them. Not stamped; the tiles and the fabric description are unchanged by it. |
| `Tile/`, `Fabric/`, `FABulous.tcl`, `nextpnr/` | **Not here.** Stamped, in `rtl/common/fabulous/`. |

`fabric.csv` differs from the stamped `rtl/common/fabulous/fabric.csv` in the
`FabricBegin`…`FabricEnd` grid alone: the `ParametersBegin`…`ParametersEnd`
block (`ConfigBitMode,frame_based`, `GenerateDelayInSwitchMatrix,80`,
`MultiplexerStyle,generic`, `SuperTileEnable,FALSE`) and the five `Tile,` lines
are carried over unchanged.

## Why a one-file overlay rather than a standalone FABulous project

The stamped description is full of **project-relative** paths — `fabric.csv`
names `./Tile/LOGIC4/LOGIC4.csv` and the four `./Tile/CAP_*/…`,
`.FABulous/.env` sets `FAB_MODELS_PACK='../Fabric/models_pack.v'`, and
`LOGIC4.csv` names `./lut4_ff_bel.v` and `./LOGIC4_switch_matrix.list`. A
standalone project here would have to duplicate `.FABulous/.env`,
`FABulous.tcl` and `Fabric/models_pack.v`, all of which are vendored, and
duplicating a vendored file needs a decision record.

So the flow copies `rtl/common/fabulous/` into the ignored `flow/build/` scratch
tree and overlays this one `fabric.csv` on top of the copy. Editing
`rtl/common/fabulous/fabric.csv` in place is not an option either — it is a
`reuse.lock.json` destination (`mode: vendored`), so it diverges only with a
decision record.

## The grid

```
        X0      X1      X2      X3
  Y0    NULL    CAP_N   CAP_N   NULL
  Y1    CAP_W   LOGIC4  LOGIC4  CAP_E
  Y2    CAP_W   LOGIC4  LOGIC4  CAP_E
  Y3    NULL    CAP_S   CAP_S   NULL
```

Logic tiles land at `X1Y1`, `X2Y1`, `X1Y2`, `X2Y2`; the generated
`Fabric/eFPGA.v` instantiates them as `Tile_X1Y1_LOGIC4` and so on. The
`CAP_*` ring is required by FABulous 2.2.0's nextpnr-model step and is
**harness-only**: `CAP_N`/`CAP_S` declare only NORTH/SOUTH wires and
`CAP_E`/`CAP_W` only EAST/WEST, so they are position-agnostic single-axis
terminators and two of the same cap tile side by side is well-formed. A
`CAP_*` cell is not a logic tile.

`LOGIC4.csv` declares span-1 wires in all four directions (`N1`/`E1`/`S1`/`W1`,
offset ±1, four wires each), so adjacent logic tiles are directly connected and
no new routing resource was added.

## `cross_tile.v`

Six `lut4_ff_bel` cells in a chain. `LOGIC4.csv` declares exactly four BELs per
tile (`LA_`, `LB_`, `LC_`, `LD_`), so five or more cells **cannot** be placed in
one tile and the chain must straddle a boundary by pigeonhole — a property of
the fabric, not of the placer's choice. Six leaves margin.

Portless and constant-free, following `rtl/common/fabulous/nextpnr/top.v`: the
generated fabric has no IO BEL and no constant driver (both are recorded G1
findings; the generated `.FABulous/template.pcf` is empty, so no pads exist).

## `cfg_loader`

The routed tile takes its 158 configuration bits as a raw port and stores
nothing (ADR-0006), so the assembled fabric has no path from a bitstream to
those ports other than driving them. `cfg_loader` is that path as hardware:
it takes the FABulous frame stream one 32-bit word per transfer strobe, finds
the sync header, decodes each frame's column and one-hot frame, takes the two
data words as Y2 then Y1, and holds each in the tile's `logic4_cfg_regs` —
tile `cfg[157:0]` is `{f0, f1, f2, f3, f4[31:2]}`, the committed
`logic4_configmem.map`. It sits outside the tiles; nothing in a tile or in
the fabric description changes. `verification/fabric-2x2-loader.sh` maps it
onto `sg13g2_stdcell` and replays `cross_tile.bin` through it into the
assembled fabric's LVS-matched netlist
(`measurements/20261228-fabric-2x2-loader/`). It is laid out as one macro
in `layout/loader/` (issue #234, `measurements/20261228-loader-layout.md`).

## Running it

```sh
verification/run.sh --setup     # once: fetch the pinned toolchain into flow/build/
verification/fabric-2x2.sh      # generate, map, route, assemble, check the crossing
verification/fabric-2x2-bitstream.sh   # G3: assemble with the vendored multi-tile
                                # assembler (== bit_gen), replay through the fabric's
                                # configuration port, detect the one-bit perturbation
KLT="uvx --from klayout-tools==<pin> klt" \
  verification/fabric-2x2-loader.sh  # issue #229: map cfg_loader, load cross_tile.bin
                                # through it into the assembled fabric's netlist
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@<release> --with klayout==<engine pin> klt" \
  layout/loader/run.sh             # issue #234: lay cfg_loader out and check it (layout/loader/)
```

Results and the claim boundary: `measurements/g2-fabric-2x2-generation/`
(generation and mapping), `measurements/g3-fabric-2x2-bitstream/`
(bitstream-level test), `measurements/20261228-fabric-2x2-loader/` (the
loader, functional) and `measurements/20261228-loader-layout.md` (the loader
laid out and timed, issue #234).
