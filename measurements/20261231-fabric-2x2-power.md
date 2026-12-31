# Workload power of the 2×2 fabric on the G3 cross-tile design · 2026-12-31

The assembled 2×2 fabric evaluating the six-LUT G3 parity chain, one input
vector per 20 ns, draws an estimated **0.0776 mW** at `typ_1p20V_25C`. The same
fabric, parasitics and constraints with the engine's default activity give
0.2383 mW. Both are `klt sta` (v0.10.9) estimates from zero-delay toggle counts.
Neither is a measurement of silicon.

| Run | `power_basis.activity_source` | Switching (mW) | Internal (mW) | Leakage (mW) | Total (mW) |
|---|---|---:|---:|---:|---:|
| Workload (simulated activity) | `pins` | 0.035291 | 0.042127 | 0.000171 | **0.077589** |
| Control (engine default) | `engine_default` | 0.092104 | 0.146039 | 0.000192 | 0.238335 |

Components come from each run's OpenROAD metrics
(`power__{switching,internal,leakage,total}__total`, in W there). They add up to
the total within 1 nW, and the total agrees with the response's four-digit
`estimated_power_mw` (0.0776 and 0.2383).

The control's activity is not a model of this design: OpenSTA assumes its
default rate on every input port, including the 632 configuration bits and the
clocks, which do not move in this workload.

This does not compare with the 0.082 mW in
[the tile characterization](20261225-characterization.md). That figure is one
tile (X1Y1), with a clock, at default activity. This one is four tiles, with no
clock, at one workload.

## Scope of the estimate

- **One workload.** `cross_tile.cfg` (the decoded `cross_tile.bin`), a 4-bit
  counter on u0's inputs, every other input static. It exercises X2Y1 and X1Y1
  and one turn through X2Y2. 101 of 1,417 nets toggle.
- **Delay model: zero delay.** No SDF, no specify delays. Each net changes at
  most once per vector, so **glitch power is not counted**.
- **No clock power.** All four clocks are held low. The clock buffers and the
  16 flip-flop clock pins have zero activity. A sequential design would add
  clock power that this record says nothing about.
- **Only the core.** The `CAP_*` ring is absent: three ideal jumpers stand in
  for it, with no wire or buffer of their own. No configuration loader or
  storage, no IO.
- **Only cells and their outputs.** Power is reported per instance. A net
  driven by a top-level port has no switching term. In this harness those are
  all static in the workload; in the control they are not counted either.
- **Physical-only cells.** The layout also holds `sg13g2_fill_1` and
  `sg13g2_fill_2`, which are not in the netlist and contribute nothing.
- **One corner,** `typ_1p20V_25C`, with nominal extracted parasitics and quiet
  neighbours.

## Activity collection

[The bench](../verification/gatelevel/tb_fabric_power.v) replays the
[fabric harness](../verification/gatelevel/fabric_2x2_harness.vh) on the
LVS-matched `fabric_2x2.lvs.v`.

- **Stimulus and window.** Vectors 0–15 every 5 ns, applied twice. The first
  pass (0–80 ns) settles the configuration and leaves the state of vector 15.
  Activity is counted over the second pass, **[80 ns, 160 ns)**, which includes
  the 15 → 0 transition and therefore repeats periodically. Both passes must
  pass the parity test; the [log](20261231-fabric-2x2-power/sim.log) shows 96
  checks, 0 failures and 0 unknown values for the window.
- **Toggles and duty.** A toggle is a change between the settled 0/1 values at
  the ends of successive time steps. Duty is the fraction of the window at 1.
  [Per-net table](20261231-fabric-2x2-power/activity.tsv) ·
  [VCD](20261231-fabric-2x2-power/window.vcd.gz)
- **Normalization.** One vector is one 20 ns reference cycle:
  `activity = toggles / 16` per cycle. The 5 ns simulation cadence has no
  physical meaning in a zero-delay run, and the slow-corner chain
  (14.8 ns, [fabric timing](20261228-fabric-2x2-timing.md)) does not fit in
  5 ns. The 20 ns budget is not a ratified fabric clock. Switching and internal
  power scale linearly with the vector rate; at one vector per 5 ns they would
  be four times these (about 0.310 mW total).
- **Unknown values: none.** Edge inputs that the harness does not loop back are
  tied low (the functional replay leaves them unknown). The 16 flip-flops are
  never clocked, so their Q outputs are **forced to 0**; this is an assumption
  about power-up state, and the other state was not measured. Any x or z inside
  the window stops the script.
- **Inactive nets** get activity 0 and their simulated duty, 0 or 1. They are
  annotated explicitly, so the engine's default applies to none of them. With
  every pin set to activity 0 the engine reports zero switching and internal
  power (a one-off check during development, not part of the record).
- **Held-low clocks** are activity 0, duty 0. OpenSTA gives a declared clock's
  network the clock's own activity and ignores overrides there, so the 20 ns
  clock is declared on an added port, `power_period_ref`, that drives nothing.

## STA inputs and their correspondence to the assembly

The assembly record has GDS and Verilog but no DEF, and `klt sta` takes SPEF
only with a DEF ([klayout-tools#12352](https://github.com/2AMLogic/klayout-tools/issues/12352)).
[`run.py`](../layout/fabric-2x2/power/run.py) writes both files. No
place-and-route runs. [Correspondence record](20261231-fabric-2x2-power/correspondence.json)

- **[DEF](20261231-fabric-2x2-power/fabric_2x2.def)** is connectivity only:
  unplaced components, pins and nets, with no geometry to read. Its 752
  instances and their 3,332 pin connections are those of the netlist. The
  script reads the DEF back and requires net-for-net equality with the netlist
  apart from the three jumpers. The assembly's 32 seam joins are already single
  nets in that netlist.
- **Harness treatment.** The three loopbacks move the receiving pins onto the
  source net (`x2y1_w_in[0]` → `x2y1_e_out[3]`, `x1y1_e_in[0]` →
  `x1y1_w_out[3]`, `x1y1_s_in[0]` → `x1y1_n_out[3]`). The receiving ports
  remain, with no load. The 19 forced LUT inputs keep their driving cells; the
  activity set on each cell output is the forced signal's, so those cells'
  internal and switching power follows the stimulus, not their own inputs.
- **[SPEF](20261231-fabric-2x2-power/fabric_2x2.spef)** is built by the
  [fabric timing runner](../layout/fabric-2x2/timing/run.py)'s own wire model
  from the four tiles' committed `extract-parasitics.json`, with the same
  limits: lumped RC per tile half, no seam resistance, no inter-tile fringe
  capacitance, no added load.
- **Coverage.** 1,417 of 1,417 extracted wires annotate (the joined count in
  the timing record); no net with a cell pin lacks a wire and no wire lacks a
  net. No driver is partially annotated. The four names both responses list as
  missing and unannotated are `power_period_ref` and the three emptied receiver
  ports. The script compares the engine's counts and names in both responses
  with the generated design and refuses any other difference.
- **Overrides.** The workload request names every instance pin in the design,
  grouped by (activity, duty); each pin appears against its net in the activity
  table, and the response echoes the same list.
- **Same inputs in both runs.** The two requests differ only in
  `constraints.power_activity_pins`. There are no output loads, IO delays or
  case constants, so both responses say `timing_status: unconstrained`: no
  timing figure is taken from them. Without case constants the engine breaks
  the switch matrices' structural loops itself for delay and slew calculation,
  identically in both runs.

As an arithmetic check made during development, ½·C·V²·activity / 20 ns summed
over the cell-driven nets, with C the SPEF wire capacitance plus each load's
maximum Liberty rise/fall capacitance and V = 1.2 V, gave 0.035291 mW, the
reported switching power.

## Record and replay

[`20261231-fabric-2x2-power/`](20261231-fabric-2x2-power/) holds the activity
files, DEF, SPEF, both requests, responses, metrics, generated Tcl and engine
logs, the [summary](20261231-fabric-2x2-power/summary.tsv), and SHA-256 lists of
the [inputs](20261231-fabric-2x2-power/inputs.sha256) and
[files](20261231-fabric-2x2-power/outputs.sha256).

Check the record with Python 3.10+ and nothing else:

```sh
python3 layout/fabric-2x2/power/run.py --check measurements/20261231-fabric-2x2-power
```

It re-derives the activity table from the VCD, regenerates the DEF, SPEF,
requests and correspondence record byte for byte, checks every hash and
recomputes the summary. It also rejects a VCD that ends before the window does.
The [toolchain pins](../flow/toolchain.json) are a bound input, so changing that
file invalidates the record. The five PDK files (LEF, Liberty, cell models) are
bound by hash but only re-verified with `--pdk-root <dir>`; the CI workflow
`power-record` runs without a PDK.

To produce a new record (the destination must not exist, and must not be inside
the scratch directory `flow/build/fabric-power`, which every run empties):

```sh
python3 layout/fabric-2x2/power/run.py --out measurements/<new-record>
```

This needs `uvx` (it runs klt v0.10.9; override with `KLT`), Icarus Verilog and
OpenROAD at the [toolchain pins](../flow/toolchain.json), and the
[pinned PDK](../flow/pdk.json) bundle.
