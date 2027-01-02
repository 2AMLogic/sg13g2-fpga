# `layout/loader/` — the configuration loader laid out as one macro

`cfg_loader` with its four `logic4_cfg_regs` blocks (issue #229, the
circuit that loads a bitstream into the 2×2 fabric and holds its 632
configuration bits), synthesized, placed and routed on IHP SG13G2 as one
macro and checked with `klt drc` / `lvs` / `erc` / `sta` (issue #234). This
directory lays it out alone; [`layout/top/`](../top/README.md) joins it to the
fabric (issue #250).

| Path | What |
|---|---|
| `pin-plan.py` | the loader's pin plan in one place: the fabric's per-tile two-edge `cfg` shape, seen from beside the fabric (below). `--emit <util %>` writes `requests/place-and-route.json`, `--check` exits 3 when it drifts from the plan |
| `run.sh` | wrapper over the shared `flow/klt-flow.sh`: synthesize → place-and-route → DRC → extract/LVS → ERC → SPEF → STA (the tile's three claim corners); single local flow |
| `sweep.sh` | `klt place-and-route` at each named utilization target on the pin plan's request, two at a time, one envelope per target kept: the utilizations tried behind "the smallest area that routed" |
| `test-sweep.sh` | exercises synthesis reuse and collection after changes to the inputs, with a stub klt in a temporary checkout |
| `erc-negative-control.py` | scratch copies of a routed stream (the loader's or the tile's) with supply conductors removed, for the controls of `layout/erc-control.sh`: a full-line cut that strands the west half of each supply (`--cut`), the same cut with each supply also labelled at the west end (`--label-west`), and one strap removed, which the graded spec does not report (`--remove-strap`) |
| `requests/` | `eco.json`, the post-route ECO (one buffer on each long input net; its instance names belong to the seed-3 layout; applied unless `LOADER_ECO=0`); `synthesize`, `lvs`, `erc-spec`, `sta`: the tile flow's request forms with `cfg_loader` as top (`erc-spec.json` is a symlink to the tile's, `layout/requests/erc-spec.json`; edit it there); `place-and-route.json` is `pin-plan.py`'s output |
| `summarize.py` | reduces a record to `summary.json`: verdicts and figures, each named by its envelope |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc`, the routed stream `cfg_loader.gds`, the as-built netlist `cfg_loader.routed.v`, the synthesized and the extracted netlists, the STA scripts, `place-and-route.request.json` (the request as run, with its utilization target); `sweep/` the utilization sweep's envelopes, `bench/` the loader bench on the routed netlist, `control/` the supply-check controls' verdicts (of #234 in `20261228-8e42088`, under the revised check in `20261228-488b258`, which also holds that check's `erc.json` and `supply-check.json`); append-only, never overwritten |

Results and their reading:
[`measurements/20261228-loader-layout.md`](../../measurements/20261228-loader-layout.md)
(record `20261228-8e42088`); the supply check on that record's stream under the
revised spec, and its controls, in
[`measurements/20261228-supply-check-severed-grid.md`](../../measurements/20261228-supply-check-severed-grid.md)
(record `20261228-488b258`). The split-run ECO experiment reported a clean ERC in record
`20261228-c44b5c8`
([`measurements/20261228-loader-antenna.md`](../../measurements/20261228-loader-antenna.md));
record `20261229T113832Z-87231f0` reproduces it in one run
([`measurements/20261229-loader-antenna-continuous.md`](../../measurements/20261229-loader-antenna-continuous.md)).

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
- **What it left to the joining step** (done in [`layout/top/`](../top/README.md)). The loader die is wider than the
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

The STA request is the tile's three claim corners `slow_1p08V_125C`,
`typ_1p20V_25C`, `fast_1p32V_m40C`, 20.0 ns, propagated clock, SPEF from the
routed stream ([`layout/timing-period.md`](../timing-period.md)), with the
loader's own input and reset timing model (issue #237) in place of the
tile's zero input delay.

### Stream-source and reset timing model

All times are relative to the rising edge of `clk` **at the loader's `clk`
pin**.

| Inputs | Earliest arrival | Latest arrival |
|---|---:|---:|
| `word[31:0]`, `word_valid` | 0.0 ns | 10.0 ns |
| `rst_n` deassertion | 0.0 ns | 10.0 ns |

- **Earliest 0 ns.** The source is not designed, so nothing is assumed about
  its clock insertion delay or clock-to-output minimum. The only promise is
  that an input does not change *before* the edge it is launched by, as seen
  at the loader's pins. The hold this leaves the loader to meet (its own
  clock insertion delay) is met by buffers inside the loader. A source whose
  clock reaches it earlier than the loader's `clk` pin, by more than its
  clock-to-output delay, breaks this assumption.
- **Latest 10 ns.** Half the period for the source's clock-to-output, the
  wiring between it and the loader, and any skew; the other half is the
  loader's.
- **`rst_n`** may assert at any time (the reset is asynchronous and assertion
  is not timed). Deassertion is assumed **synchronous to `clk`**, launched by
  the source with the same window as the data. Removal and recovery are then
  checked at every flop's `RESET_B` like a hold and a setup check. There is
  no reset synchronizer in `cfg_loader`: a source that deasserts `rst_n`
  asynchronously is outside this analysis.
- Outputs keep zero output delay, as before. Nothing about the fabric's
  `cfg` timing is modelled.

**What each engine step is given.** `requests/sta.json` applies both bounds
per port. `klt place-and-route` (0.10.9) takes one scalar input delay, so
`requests/place-and-route.json` gives it the earliest arrival
(`input_delay_ns: 0.0`, the bound hold repair works against), a 0.1 ns
`hold_margin_ns`, and `max_fanout: 32`, without which `rst_n` is left as one
866-sink net. The latest arrival is checked by STA only. The constants are
in [`pin-plan.py`](pin-plan.py), whose `--check` also compares `sta.json`
against them.

`klt sta` counts hold violations as one number per corner.
[`sta-classes.py`](sta-classes.py) reruns OpenSTA on the script `klt sta`
generated for each corner, with [`sta-classes.tcl`](sta-classes.tcl)
appended, and writes register-to-register, data-input, reset and output
results, with endpoint coverage, to `<record>/sta-classes.json`.

## Running it

Run from the repo root with the pinned Yosys, OpenROAD and SG13G2 PDK.
Set `PDK_ROOT` if klt cannot discover the installation. The loader checks
the pin plan and probes klt for the pinned KLayout engine.

The default run is place-and-route seed 3 plus the post-route ECO
`requests/eco.json`. Record `20261229T113832Z-87231f0` is one uninterrupted
run of it, with `klt erc` clean
([`measurements/20261229-loader-antenna-continuous.md`](../../measurements/20261229-loader-antenna-continuous.md)).
The ECO step needs `--eco`, so it runs under `KLT_ECO`, which is probed too and
whose default selects the revision that implements it. `LOADER_ECO=0` runs
seed 1 with no ECO, the layout of
[`measurements/20261228-loader-timing.md`](../../measurements/20261228-loader-timing.md),
which has antenna violations in `klt erc`.

```sh
set -e
release=$(jq -r '.["klayout-tools"].release' flow/toolchain.json)
engine=$(jq -r '.klayout.version' flow/toolchain.json)
export KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@$release --with klayout==$engine klt"
export RECORD_ID="$(date -u +%Y%m%dT%H%M%SZ)-$(git rev-parse --short HEAD)"
record="layout/loader/records/$RECORD_ID"
layout/loader/run.sh
verification/fabric-2x2-loader.sh --netlist "$record/cfg_loader.routed.v" --out "$record/bench"
layout/erc-control.sh "$record/cfg_loader.gds" cfg_loader layout/loader/requests/erc-spec.json "$record/erc-control"
python3 layout/loader/summarize.py "$record"
```

For a record produced by this runner with the ECO, recheck the routing script and both ECO
handoffs from the checkout. The routing script writes `cfg_loader_route.odb`.
The ECO envelope identifies the database it read, and the stream-merge
envelope identifies the repaired DEF it read.

```sh
(
  set -eu
  cd "$record"
  script=$(jq -er '.engine_logs[] | select(.script_name == "pnr_cfg_loader_route.tcl") | .script_sha256' place-and-route.json)
  odb=$(jq -er '.eco.input.content_hash' eco.json)
  def=$(jq -er '.from_def.def_content_hash' from-def.json)
  cd pnr-evidence
  printf '%s  %s\n' "$script" pnr_cfg_loader_route.tcl "${odb#sha256:}" cfg_loader_route.odb "${def#sha256:}" cfg_loader_eco.def | sha256sum -c -
)
```

The supply control uses the same checker as the tile (issue #238).
It runs the stream's own single label per supply (`--x` places the cut, `--strap-index`
picks the removed `VDD` strap, default 1), refuses an existing output directory, and exits
non-zero unless the uncut stream is clean, the cut is reported on both supplies, the
removed strap stays clean under the spec, and the rails on that copy read as
`--strap-expect` declares (default `bridged`, which is the loader's).

`run.sh` owns `flow/build/loader/` under `flow/build/loader.lock`. A
synthesizing bench run takes neither: it stages `requests/synthesize.json` and
the two RTL sources in `flow/build/fabric-2x2-loader/synth/`, under the bench's
own lock. Keep the replay input outside `flow/build/fabric-2x2-loader/`, which
the bench clears before each run. `sweep.sh` (including `--collect`) holds
its own lock. It hashes the staged sources and synthesis request before
synthesis and checks them against the live inputs before reuse or publication.
The sweep's `--out` must be a scratch directory while the record does not
exist yet (`run.sh` refuses an existing record directory); `--collect`
publishes the named targets from `flow/build/loader-sweep/` into
`<record>/sweep` afterwards.

Requirements and traps are those of [`flow/README.md`](../../flow/README.md)
(docker `openroad` wrapper mounts only `$PWD`; `PDK_ROOT` is exported by the
runners). Scratch output goes to `flow/build/loader/` and
`flow/build/loader-sweep/`. As for the tile, DRC, LVS, ERC and the parasitic
extraction read the record's copies of the stream and netlists, so their
`--check` passes re-hash committed files in any checkout.
