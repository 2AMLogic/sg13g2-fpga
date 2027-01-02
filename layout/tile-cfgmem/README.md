# `layout/tile-cfgmem/` — the tile with in-tile configuration storage, laid out

The physical trial of issue #239: `logic_tile_cfg_latch`, the stamped tile
with its 158 configuration bits held in frame latches inside it
(`rtl/experimental/`), synthesized, placed and routed on IHP SG13G2 through
the shared `flow/klt-flow.sh` (synthesize → place-and-route → DRC →
extract/LVS → ERC → SPEF and STA), with the tile flow's request forms. A
single-tile study: nothing here is joined to anything, and ADR-0006 and the
tile records stay in force.

| Path | What |
|---|---|
| `pin-plan.py` | the trial tile's pin plan in one place: the 2×2 plan's track groups imported from `layout/pin-plan.py`, the FABulous frame interface (`FrameData` west → `FrameData_O` east, `FrameStrobe` south → `FrameStrobe_O` north, each pair in one range and one order so abutting copies meet bit to bit), and `clk`. `--emit` writes `requests/place-and-route.json`, `--check` exits 3 on drift |
| `run.sh` | stages the stamped tile sources and the experimental wrapper into `flow/build/tile-cfgmem-src/` (the shared runner copies its sources from one directory) and runs `flow/klt-flow.sh`; writes `sources.sha256` and the requests as run into the record |
| `sta-request.py`, `sta-extra.sh`, [`timing.md`](timing.md) | the timing constraints (issue #249): the latch tile's and the present tile's STA requests, the control and limit runs, the report over their envelopes, and the frame interface's limits |
| `requests/` | `sta`, `sta-baseline` (`sta-request.py`'s output), `synthesize` (the tile's request plus `latch_map` onto `sg13g2_dlhq_1`; the same file `verification/tile-cfgmem.sh` maps the latch tile with), `lvs`, `erc-spec` (a symlink to the tile's, `layout/requests/erc-spec.json`; edit it there), `place-and-route` (the pin plan's output) |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc` and its `--check` result, the routed stream, the as-built, synthesized and extracted netlists, `sources.sha256`; append-only, never overwritten |

Timing (strobe width, data setup and hold, logic delays against the present
tile): [`measurements/20261229-tile-cfgmem-timing.md`](../../measurements/20261229-tile-cfgmem-timing.md).

Results and their reading:
[`measurements/20261228-tile-cfgmem-storage.md`](../../measurements/20261228-tile-cfgmem-storage.md)
(record `20261228-303a5aa`: 23,465.6 µm², 139 pins, DRC `clean`, LVS
`match`, ERC `clean`).

## Pin plan

The trial tile is one for every position of a 3×3 or 4×4 fabric, interior
included: it has no `cfg[*]` port, so no edge has to face out of the fabric.

| Edge | Pins | Groups |
|---|---:|---|
| west | 41 | `e_in[3:0]`, `w_out[3:0]` (the baseline's track slots), `FrameData[31:0]` at y = 8.82 + 0.84 i µm, `clk` at 35.7 µm |
| east | 42 | `e_out[3:0]`, `w_in[3:0]`, `FrameData_O[31:0]` at the same y as `FrameData`, `VDD` and `VSS` (TopMetal2, the PDN's straps) |
| south | 28 | `n_in[3:0]`, `s_out[3:0]`, `FrameStrobe[19:0]` at x = 10.08 + 0.96 i µm |
| north | 28 | `n_out[3:0]`, `s_in[3:0]`, `FrameStrobe_O[19:0]` at the same x as `FrameStrobe` |

Each frame signal enters on one edge and leaves on the opposite one in the
same range and order, and each range holds exactly its group's slots as the
track groups' do, so `FrameData_O[i]` of one tile meets `FrameData[i]` of the
next at one coordinate, and the strobe likewise: the frame chain is
continuous over a fabric by the abutment alone. `clk` is one west-edge pin;
how a clock reaches an interior tile is not this plan's to say (see the
note's clock assumption).

The floorplan, io layers, clock, PDN and seed are the baseline's
(`layout/pin-plan.py` `BASE`): the die follows the mapped cell area at the
40 % utilization target, so it is comparable with the baseline tile's and
larger by what the storage adds.

## Running it

Against the pinned toolchain, from the repo root (the engine gate refuses
any other KLayout before PDK discovery or any record write):

```sh
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" \
  layout/tile-cfgmem/run.sh
python3 layout/tile-cfgmem/pin-plan.py --check
python3 layout/tile-cfgmem/sta-request.py --check
```

`RECORD_ID=<id>` overrides the record id; an existing record directory is
refused. `run.sh` holds `flow/build/tile-cfgmem.lock` and clears
`flow/build/tile-cfgmem/` through the shared runner. The staged sources
under `flow/build/tile-cfgmem-src/` are scratch; the record's
`sources.sha256` names the committed files. Requirements and traps are those
of [`flow/README.md`](../../flow/README.md) (the docker `openroad` wrapper
mounts only `$PWD`; `PDK_ROOT` is exported by the runner).
