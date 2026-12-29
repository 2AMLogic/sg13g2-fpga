# `layout/top/` — the loader and the 2×2 fabric in one layout

`demo_2x2` (issue #250): the configuration loader
([`layout/loader/`](../loader/README.md)) and the 2×2 fabric
([`layout/fabric-2x2/`](../fabric-2x2/README.md)) as two hard macros, with the
632 `cfg` wires between them routed and the supplies joined. Each macro is the
stream of a committed record; nothing inside either is re-made, and the tile is
unchanged.

| Path | What |
|---|---|
| `run.sh` | the whole flow: abstracts → netlists → place-and-route → supply stitch → DRC → LVS → ERC → negative controls → frame stream test → wire extraction → timing → `summary.json` |
| `sockets.py` | the `klt socket` descriptor of each macro (every netlist port at its stream label), from which `klt lef-abstract` writes its LEF |
| `netlist.py` | the connection list (`<tile>_cfg[i]` to `<tile>_cfg[i]`; every other port is a top port), the two-instance netlist place-and-route reads, and the flat LVS reference made of the macros' committed gate-level netlists |
| `requests/` | `place-and-route.json` (the floorplan is here), `drc`, `lvs`, `erc-spec` |
| `stitch.py` | the supply join in `TopMetal1`/`TopMetal2`, and a shape-for-shape check of each macro against its committed stream |
| `open-wire.py` | negative control: one `cfg` wire opened |
| `timing.py`, `sta.tcl` | loader-to-fabric timing; the path definition is at the head of `timing.py` |
| `summarize.py` | verdicts, areas and wirelength of a record |
| `records/<UTC time>-<short HEAD>/` | append-only evidence |

Results and their reading:
[`measurements/20261229-loader-fabric-join.md`](../../measurements/20261229-loader-fabric-join.md).

## Floorplan

The die is 364.32 × 579.6 µm. The loader is at the bottom and the fabric above
it, centred, with about 40 µm of channel between them and beside the loader,
which is where the loader's pin plan expects the fabric to be. These margins
were chosen, not minimized: no smaller floorplan was tried.

**Ports.** Every port is at a die edge except `word[31:0]`, which stay on the
loader's own pin pads (on its south edge, 40 µm inside the die edge) and are
labelled there by `stitch.py`. With every port routed to an edge, seven `word[]`
input nets were over the antenna limit (`die-edge-erc.json`): an input has no
diffusion on its net to earn a higher limit. A narrower channel under the
loader, to shorten those wires, failed global routing at 20 µm and at 10 µm.

Signals use `Metal2`–`Metal5`. `TopMetal1`/`TopMetal2` carry only supplies, as
the ERC spec declares them. Both macros bring `VDD` and `VSS` to their edges on
`TopMetal1` straps; `stitch.py` adds one `TopMetal2` bar per supply in the
channel between them and a `TopMetal1` stub from each facing strap end.

## Antennas

The LEF abstracts carry no antenna gate or diffusion area, so the router's
antenna check has nothing to measure and repair is off
(`max_antenna_repair_iterations: 0`). The antenna verdict is `klt erc`'s, on
the merged stream with both macros' gates.

`klt erc` alone runs under a later klt than the other steps (`KLT_ERC` in
`run.sh`). The pinned v0.10.9 holds every gate to the no-diode limit (200); the
PDK allows more on a net with a connected diffusion, which klt models since
klayout-tools#11761. The pinned release's verdict on the same stream is kept in
`erc-pinned.json.gz`. The antenna criterion at the repository pin remains open
pending a release containing that fix. Both checks use the PDK limits.

## Running it

From the repo root, with the pinned OpenROAD and SG13G2 PDK. One run takes
about half an hour, most of it in routing.

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" \
  layout/top/run.sh
```

`LOADER_RECORD` and `FABRIC_RECORD` select other macro records. The stitch and
the supply bar positions assume the loader below the fabric.
