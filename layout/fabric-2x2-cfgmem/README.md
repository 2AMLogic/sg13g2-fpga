# `layout/fabric-2x2-cfgmem/` — a 2×2 fabric of latch-configured tiles

The experimental assembly of issue #248: four copies of the routed
`logic_tile_cfg_latch` of [`../tile-cfgmem/`](../tile-cfgmem/README.md) at
X1Y1, X2Y1, X1Y2 and X2Y2, placed by abutment with nothing routed at the top.
A comparison only: ADR-0006 and `../fabric-2x2/` stay in force, and adopting
this tile is a separate decision.

| Path | What |
|---|---|
| `assemble.py` | places the tiles (helpers imported from `../fabric-2x2/assemble.py`), writes the flat LVS reference, and checks the written stream: the edge contacts are exactly 32 track links, 64 frame-data lanes and 40 strobe lanes; the metal/via connectivity groups all 548 signal pin labels exactly as expected; supplies join; `--self-test` rejects a moved tile, a two-element tile array, two swapped strobe labels and a bridged pair of strobe lanes |
| `check-latches.py` | compares the extracted SPICE and simulated Verilog by configuration output Q, checking the data and strobe pins of all 632 latches |
| `controls.py` | plants the Metal3 sliver, the LVS reference swap, the VDD split, and the physical permutation of frame-data lanes 0 and 1 |
| `run.sh` | assembly, `klt drc` / `extract` / `lvs` / `erc` with `../fabric-2x2/requests/`, their `--check`s, and the diagnostic for each planted fault |
| `records/<id>/` | append-only |

```sh
export KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
layout/fabric-2x2-cfgmem/run.sh
verification/fabric-2x2-cfgmem.sh --record layout/fabric-2x2-cfgmem/records/<id> --out measurements/<new-id>
```

Each layout and simulation run works in its own new directory under
`flow/build/` and removes only that, so a path passed to either driver is never
deleted. The layout run re-extracts the lane-permuted GDS and checks for 32 D pins
on the opposite lane in their row. The simulation driver also runs the latch
pin comparison and verifies the recorded digests from the GDS through the
extracted SPICE to both LVS inputs before invoking Icarus.

To replay the digest, gate-pin and diagnostic regressions against the
committed envelopes, run `verification/test-fabric-2x2-cfgmem.sh`.
`verification/test-record-guard.sh` checks that both drivers preserve those paths.

Results: [`measurements/20261229-99aa6e2-fabric-2x2-cfgmem/`](../../measurements/20261229-99aa6e2-fabric-2x2-cfgmem/README.md).
