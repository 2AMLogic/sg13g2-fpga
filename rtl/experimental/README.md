# `rtl/experimental/` — the LOGIC4 tile with its configuration bits held inside

Experimental tiles for the storage study of
[`measurements/20261228-tile-cfgmem-storage.md`](../../measurements/20261228-tile-cfgmem-storage.md)
(issue #239). New here; not stamped material. Nothing in this directory is
the tile: the stamped `rtl/common/rtl/logic_tile_routed.v`, ADR-0006, the
tile specification and the 2×2 fabric are unchanged, and no design uses
these modules.

Each tile wraps the stamped `logic_tile_routed` — instantiated as it is —
and closes its `cfg[157:0]` port on 158 bits held inside the tile behind the
FABulous frame interface (`FrameData[31:0]`, `FrameStrobe[19:0]`, passed on
as `FrameData_O` and `FrameStrobe_O` as the generated FABulous tile passes
them). The frame-to-bit map is the committed
`verification/bitstream-2x2/logic4_configmem.map`:
`cfg[157:0] = {f0, f1, f2, f3, f4[31:2]}`.

| File | Storage | Result |
|---|---|---|
| `logic_tile_cfg_latch.v` | one transparent-high latch per bit (the `config_latch` of the stamped `models_pack.v`, `QN` not declared), no clock, no reset, no write logic | +4,873.5 µm² of cells over the base tile; **the variant placed and routed** (`layout/tile-cfgmem/`) |
| `logic_tile_cfg_ff.v` | one flip-flop per bit capturing on `clk` under its frame's strobe, with the async `rst_n` of `rtl/fabric-2x2/logic4_cfg_regs.v` | +10,744.9 µm²; the loader's per-tile storage block, cell for cell |
| `logic_tile_cfg_latch_qn.v` | the latch tile's storage as FABulous's generated `ConfigMem` writes it: `config_latch` instances, `QN` open | kept for its figure: two latches per bit under `klt synthesize`, which keeps module hierarchy; not a candidate |

Verified by `verification/tile-cfgmem.sh` (frame transactions against the
map and against the stamped tile, with two broken stores as negative
controls) at the RTL, on the mapped netlists and on the routed latch tile.
Functional only; no timing.

```sh
KLT="uvx --from klayout-tools==<pin> klt" verification/tile-cfgmem.sh
```
