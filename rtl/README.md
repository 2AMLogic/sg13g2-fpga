# rtl

Tile RTL. `rtl/common/` holds the stamped material copied from
`2AMLogic/sky130-fpga` at the commit pinned in `reuse.lock.json`, in three
groups: the FABulous tile/fabric description (`rtl/common/fabulous/`), the
tile RTL (`rtl/common/rtl/*.v`) and the switch-matrix generator
(`rtl/common/gen/gen_switch_matrix.py`). A vendored file diverges from the
master only with a decision record (CLAUDE.md, § "Scope discipline").

`rtl/fabric-2x2/` holds the generated 2×2 demonstration fabric and its
cross-tile mapping (issue #80); see
[`measurements/g2-fabric-2x2-generation/`](../measurements/g2-fabric-2x2-generation/).
It also holds the fabric's configuration loader, `cfg_loader.v` with
`logic4_cfg_regs.v` (issue #229): new here, not stamped material, outside the
tiles, and the only configuration hardware in this repository
([`measurements/20261228-fabric-2x2-loader/`](../measurements/20261228-fabric-2x2-loader/)).

`rtl/experimental/` holds the experimental tiles of the in-tile
configuration storage study (issue #239): the stamped `logic_tile_routed`
wrapped with its 158 configuration bits held inside the tile, as a latch per
bit and as a flip-flop per bit, behind the FABulous frame interface. New
here, not stamped, and not the tile; see
[`rtl/experimental/README.md`](experimental/README.md) and
[`measurements/20261228-tile-cfgmem-storage.md`](../measurements/20261228-tile-cfgmem-storage.md).
