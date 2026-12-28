# ADR-0007: Die area and aspect ratio of the SG13G2 LOGIC4 tile

- **Status**: Proposed. This decision and [spec row 3](../target-spec.md) take effect together on merge under [ADR-0001](0001-ratify-target-spec.md).
- **Date**: 2026-12-28
- **Issue**: [#240](https://github.com/2AMLogic/sg13g2-fpga/issues/240)

## Decision

One routed SG13G2 LOGIC4 tile measures **102.315 × 102.315 µm** (width × height).
Its die area is **10,468.359225 µm²** (10,468.4 µm² rounded to one decimal place)
and its width-to-height ratio is **1:1**. The tile must abut its neighbours in a grid.
This footprint covers the tile alone. The external configuration loader and the
assembled fabric have separate layouts.

## Measurement

The [tile record](../../layout/records/20261224-83b43eb/) contains one routed
stream per position in the [ADR-0006 pin plan](0006-position-specific-pin-plan.md).
In each stream the `logic_tile_routed` top-cell bounding box spans 102,315
database units on each axis. The stream unit is 0.001 µm, giving a side of
102.315 µm. Multiplying the measured width by the height gives the die area.

| Position in record `20261224-83b43eb` | SHA-256 of `logic_tile_routed.gds` |
|---|---|
| x1y1 | `515463e48a3019b630c935b4c444280f5f9b4ea47b9ab9fac040d73c2d1a4c8b` |
| x1y2 | `1db4342db63c43f8b665df1ec99f7f3ee1f9d6a2cd85204a8241947ed9f49862` |
| x2y1 | `c6299871e414e31675a65b3ba6be0d19276c2a8165f3aa2710d2ecbbd3401154` |
| x2y2 | `b7a1d4420677e3ceba381d0a5b3c54b8ba7531a867a61d61943b928b9bd5e37d` |

These hashes also identify the four inputs in the [fabric assembly manifest](../../layout/fabric-2x2/records/20261225-db589e1/tiles.json).
To reproduce the measurement from the repository root with the pinned KLayout Python bindings, run

```sh
uv run --no-project --with "klayout==$(jq -r .klayout.version flow/toolchain.json)" \
  python layout/check-tile-dimensions.py layout/records/20261224-83b43eb
```

The [checker](../../layout/check-tile-dimensions.py) reads each GDS using its
own database unit and reports the width and height by position. A missing
stream or a mismatch on either axis makes the command exit nonzero.

## When to revisit

Reopen row 3 if the tile design or floorplan changes its footprint. Adopting
in-tile configuration storage would require routing and measuring the revised
tile before carrying this figure forward. The [storage study (#239)](https://github.com/2AMLogic/sg13g2-fpga/issues/239)
can evaluate that option independently using this footprint as its baseline.
