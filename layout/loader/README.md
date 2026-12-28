# `layout/loader/` — the configuration loader laid out as one macro

`cfg_loader` with its four `logic4_cfg_regs` blocks (issue #229, the
circuit that loads a bitstream into the 2×2 fabric and holds its 632
configuration bits), synthesized, placed and routed on IHP SG13G2 as one
macro and checked with `klt drc` / `lvs` / `erc` / `sta` (issue #234). It is
laid out alone: nothing here joins it to the fabric.

| Path | What |
|---|---|
| `pin-plan.py` | the loader's pin plan in one place: the fabric's per-tile two-edge `cfg` shape, seen from beside the fabric (below). `--emit <util %>` writes `requests/place-and-route.json`, `--check` exits 3 when it drifts from the plan |
| `run.sh` | wrapper over the shared `flow/klt-flow.sh`: synthesize → place-and-route → DRC → extract/LVS → ERC → SPEF → STA (the tile's three claim corners); single local flow |
| `sweep.sh` | `klt place-and-route` at each named utilization target on the pin plan's request, two at a time, one envelope per target kept: the utilizations tried behind "the smallest area that routed" |
| `erc-negative-control.py`, `erc-control.sh` | scratch copies of the stream with supply straps removed, and `klt erc` on each: a line cut that the supply check reports only once both halves carry the supply's name (`--cut --label-west`), the same cut with the stream's single label (not reported: `erc.unconnected_net` counts labelled islands), and one strap whose removal the mesh hides (`--remove-strap`) |
| `requests/` | `synthesize`, `lvs`, `erc-spec`, `sta`: the tile flow's request forms with `cfg_loader` as top (`erc-spec.json` is the tile's, byte for byte); `place-and-route.json` is `pin-plan.py`'s output |
| `summarize.py` | reduces a record to `summary.json`: verdicts and figures, each named by its envelope |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc`, the routed stream `cfg_loader.gds`, the as-built netlist `cfg_loader.routed.v`, the synthesized and the extracted netlists, the STA scripts, `place-and-route.request.json` (the request as run, with its utilization target); `sweep/` the utilization sweep's envelopes, `bench/` the loader bench on the routed netlist, `control/` the supply-check controls' verdicts; append-only, never overwritten |

Results and their reading:
[`measurements/20261228-loader-layout.md`](../../measurements/20261228-loader-layout.md)
(record `20261228-8e42088`).

## Pin plan

The fabric spreads its 632 `cfg` ports over all four exterior edges
(ADR-0006): each corner tile carries `cfg[0..79]` on its horizontal exterior
edge and `cfg[80..157]` beside `clk` on its vertical one, so the fabric has
160 on the north, 160 on the south, 156 on the west and 156 on the east. One
macro beside the fabric cannot face all four. The loader therefore gets the
fabric's own per-tile shape, seen from where it would sit — south of the
fabric, its north edge toward the fabric's south edge:

| Loader edge | Pins, in order along the edge | Faces |
|---|---|---|
| north | `x1y2_cfg[0..79]`, `x2y2_cfg[0..79]` (160) | the fabric's south edge, directly |
| west | `x1y2_cfg[80..157]`, `x1y1_cfg[80..157]` (156) | the fabric's west edge, up the fabric's west side |
| east | `x2y2_cfg[80..157]`, `x2y1_cfg[80..157]` (156) | the fabric's east edge, up the fabric's east side |
| south | the stream port `clk`, `rst_n`, `word_valid`, `word[0..31]`, `loaded`, `error[0..3]` (40), then `x1y1_cfg[0..79]`, `x2y1_cfg[0..79]` (160) | away from the fabric; the north-row tiles' wires pass the loader |

- **What it optimizes.** Each tile's bus leaves the loader on two adjacent
  edges, 80 bits on a horizontal one and 78 on a vertical one, exactly as it
  enters the tile; the two tiles of a fabric edge leave on the loader edge
  that faces it, in the fabric's own left-to-right order (`x1` west of `x2`
  on the horizontal edges, the north tile at the north end of the vertical
  ones). No tile's bus is split across non-adjacent loader edges, and no
  bundle has to cross another on its way: this is the fabric's distribution
  mirrored north-to-south. Within a group the bits are ordered (`ordered:
  true`), so every bundle is monotone.
- **What it leaves to the joining step.** The loader die is wider than the
  fabric (about 1.3 to 2×, by utilization), so only its north edge can lie
  along a fabric edge; the west, east and south edges' wires route around on
  the upper metals, and the south edge's 160 `cfg` wires pass the loader
  itself. The exact slot each pin takes within its range is the placer's
  (`pins[]` in the `place-and-route` envelope).
- **The stream port** sits on the far edge, west end, where it competes with
  no `cfg` wiring: the fabric does not need it near.
- **Ranges** are fractions of the die estimated from the mapped cell area
  and the utilization (`pin-plan.py`), so the same plan serves every target
  of the sweep; on this deck the slot pitch is about 0.96 µm on north/south
  and 0.84 µm on west/east, and the ranges hold their groups down to the
  smallest die tried.

The PDN, floorplan method, site, io layers, clock and seed are the tile
flow's (`layout/pin-plan.py` `BASE`): `utilization_pct` is the sweep's
variable, the straps reach the die boundary as the tile's do.

## Timing

The STA request is the tile's `sta.json` with `cfg_loader` as top: the three
claim corners `slow_1p08V_125C`, `typ_1p20V_25C`, `fast_1p32V_m40C`, 20.0 ns,
zero input and output delay, propagated clock, SPEF from the routed stream
([`layout/timing-period.md`](../timing-period.md)). Zero input delay with a
propagated clock applies to `word` and `word_valid`; the input-path hold
result is reported as measured, whatever it is.

## Running it

Against the pinned toolchain, from the repo root (the engine gate refuses
any other KLayout before PDK discovery or any record write):

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
python3 layout/loader/pin-plan.py --emit <util %>; python3 layout/loader/pin-plan.py --check
KLT="$KLT" layout/loader/run.sh                        # the record
KLT="$KLT" layout/loader/sweep.sh --out <scratch> 80 84 85 86 87 90   # the sweep, then --collect --out <record>/sweep
KLT="$KLT" verification/fabric-2x2-loader.sh --netlist <record>/cfg_loader.routed.v --out <record>/bench
KLT="$KLT" KLT_PY="uvx --from klayout==<pin> python" layout/loader/erc-control.sh <record>   # the controls
python3 layout/loader/summarize.py <record>
```

`run.sh` and a synthesizing bench run share `flow/build/loader/` and both
take `flow/build/loader.lock`; a `--netlist` replay leaves that directory
alone. `sweep.sh` (including `--collect`) holds its own lock, and reuses or
publishes a result only if the sources, request and netlist still match.
The sweep's `--out` must be a scratch directory while the record does not
exist yet (`run.sh` refuses an existing record directory); `--collect`
publishes every target still under `flow/build/loader-sweep/` into
`<record>/sweep` afterwards.

Requirements and traps are those of [`flow/README.md`](../flow/README.md)
(docker `openroad` wrapper mounts only `$PWD`; `PDK_ROOT` is exported by the
runners). Scratch output goes to `flow/build/loader/` and
`flow/build/loader-sweep/`. As for the tile, DRC, LVS, ERC and the parasitic
extraction read the record's copies of the stream and netlists, so their
`--check` passes re-hash committed files in any checkout.
