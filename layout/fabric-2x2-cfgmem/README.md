# `layout/fabric-2x2-cfgmem/` — a 2×2 fabric of latch-configured tiles

The experimental assembly of issue #248: four copies of the routed
`logic_tile_cfg_latch` of [`../tile-cfgmem/`](../tile-cfgmem/README.md) at
X1Y1, X2Y1, X1Y2 and X2Y2, placed by abutment with nothing routed at the top.
A comparison only: ADR-0006 and `../fabric-2x2/` stay in force, and adopting
this tile is a separate decision.

| Path | What |
|---|---|
| `assemble.py` | places the tiles (helpers imported from `../fabric-2x2/assemble.py`), writes the flat LVS reference, and checks the written stream: the edge contacts are exactly 32 track links, 64 frame-data lanes and 40 strobe lanes; the metal/via connectivity groups all 548 signal pin labels exactly as expected; supplies join; `--self-test` rejects a moved tile, two swapped strobe labels and a bridged pair of strobe lanes |
| `controls.py` | the planted faults for DRC, LVS and the supply check |
| `run.sh` | assembly, `klt drc` / `extract` / `lvs` / `erc` with `../fabric-2x2/requests/`, their `--check`s, and the three controls |
| `records/<id>/` | append-only |

```sh
export KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
layout/fabric-2x2-cfgmem/run.sh
verification/fabric-2x2-cfgmem.sh --record layout/fabric-2x2-cfgmem/records/<id> --out measurements/<new-id>
```

Results: [`measurements/20261229-99aa6e2-fabric-2x2-cfgmem/`](../../measurements/20261229-99aa6e2-fabric-2x2-cfgmem/README.md).
