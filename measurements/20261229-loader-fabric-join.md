# The configuration loader joined to the 2×2 fabric (issue #250)

Question: do the laid-out loader and the laid-out fabric make one checked
layout once the 632 configuration wires between them are routed?

The [append-only record](../layout/top/records/20261229T204038Z-b9c1168/)
contains runner output through parasitic extraction. Its cut-supply ERC run
reported the disconnected `VDD`, and the runner's assertion looked for a
different rule. The timing and summary files came from separate invocations.
End-to-end reproduction with the corrected runner remains open.
See the [run log](../layout/top/records/20261229T204038Z-b9c1168/run.log) and
[record notes](../layout/top/records/20261229T204038Z-b9c1168/NOTES.md).

Inputs (hashes in `inputs.sha256`): loader
`layout/loader/records/20261229T113832Z-87231f0/`, fabric
`layout/fabric-2x2/records/20261225-db589e1/`. Neither macro and no tile is
changed: `stitch.py` compares each macro in the top with its committed stream,
layer by layer.

## Result

| Check | Result |
|---|---|
| `cfg` connections routed | 632 of 632 |
| Route violations | 0 |
| `klt drc` (0.10.9) | `clean`: 60 rules checked; 8 skipped (MiM and nSD rules, no such geometry), 7 reported unchecked, 230 PDK rules not modelled |
| `klt lvs` (0.10.9) | `match`, supply connectivity `match`, against the flat netlist made of the two macros' committed netlists and the connection list |
| `klt erc` (pinned v0.10.9) | Antenna criterion unmet pending a release containing klayout-tools#11761. 143 gates over the limit. |
| `klt erc` with diffusion credit (`bd9b4840`, below) | `clean`: 12,701 of 12,701 gates graded and within the antenna limit, 1 island per supply; 0 connectivity and 0 antenna checks skipped, 1 inapplicable in each; `Ant.a` not evaluated |
| Frame stream test on the LVS reference netlist | `cross_tile.bin`: 632 bits, 0 mismatches, 96 checks, 0 failures; both mutants fail, all four malformed streams refused |

Negative controls, each failing as required:

| Control | Outcome |
|---|---|
| `x1y1_cfg[0]` opened in the top routing | LVS `mismatch` |
| `x1y1_cfg[0]` and `x2y2_cfg[5]` swapped in the reference | LVS `mismatch` |
| The fabric-side `VDD` stubs left out | ERC `violations`: `erc.unconnected_net` on `VDD`, 2 islands |

## Ports

The loader's `clk`, `rst_n`, stream port and status outputs, the four fabric
user clocks and the fabric boundary ports are ports of `demo_2x2`, at die edges
except `word[31:0]`. Those 32 are on the loader's own pin pads, 40 µm inside the
south edge, labelled in the top cell. LVS matches them as top ports. A pad
ring that brings `word[]` out to the die edge needs its own antenna check.
The edge-routed trial exceeded the diffusion-aware limit on seven input nets.

## Antenna: which klt, and why

The pinned klt v0.10.9 holds every gate to the no-diode `Ant_b` limit (200). On
this record's stream it reports **143 gates over** (`erc-pinned.json.gz`). The
ERC verdict above is from klt at `bd9b48408a33`, which credits diffusion
connected to the net (klayout-tools#11761): the same stream is clean, with no
limit overridden in the spec. Under the pinned release this layout does **not**
pass antenna. Every other step is the pinned release.

With the `word[]` ports also routed to the die edge, seven of their nets were
over even with the credit, because an input has no diffusion
(`layout/top/die-edge-erc.json`, an earlier stream that was not kept). Moving the
loader to 20 µm and 10 µm from the south edge, to shorten those wires, failed
global routing on `Metal4`.

## Area and wirelength

Die 364.32 × 579.6 µm.

| | µm² | Share of top |
|---|---:|---:|
| Top | 211,159.9 | 100 % |
| Loader macro | 80,480.0 | 38.1 % |
| Fabric macro | 41,873.4 | 19.8 % |
| Outside both macros | 88,806.4 | 42.1 % |
| Attributed to the 632 wires | 86,646.1 | 41.0 % |

**Attribution.** The area outside both macros, times the 632 nets' fraction of
the top's routed wirelength (236,336 of 242,229 µm). It charges the channels to
the wires that need them. The channel margins were chosen and not minimized, so
this is the cost of this floorplan, not a lower bound. Another measure, the
wires' length times their layer's track pitch, is 110,347 µm²; it exceeds the
outside area because wires also cross the macros.

Routed wirelength of the 632 nets: 236,336 µm (`Metal2` 66,867, `Metal3`
44,670, `Metal4` 117,903, `Metal5` 6,896).

## Timing: loader to fabric

**Path definition.** Start: a loader configuration flip-flop, launched by a
rising edge of `clk` at the top port, clock propagated, so the loader's clock
tree is included. End: every fabric standard-cell input on a `cfg` net (952
pins on 632 nets). Setup: latest arrival against one 20 ns period. Hold:
earliest arrival against the launching edge itself. `cfg` is static while the
fabric runs: no fabric clock is created and no fabric register captures it, so
these two figures bound when `cfg` settles and are not a register-to-register
check.

**Wires.** One nominal RC at all three corners, composed per net in series from
extractions: the loader record's, the top routing's (this record), and the four
tile records'. All 632 nets are annotated and constrained. The 4 unannotated
drivers in the design are unused clock-load buffer outputs.

| Corner | Setup: worst slack / arrival | Hold: worst slack (earliest arrival) | Nets timed / unconstrained |
|---|---|---|---|
| `slow_1p08V_125C` | +18.813 ns / 1.187 ns | +0.789 ns | 632 / 0 |
| `typ_1p20V_25C` | +19.224 ns / 0.776 ns | +0.508 ns | 632 / 0 |
| `fast_1p32V_m40C` | +19.477 ns / 0.523 ns | +0.347 ns | 632 / 0 |

No end pin violates either check. OpenSTA runs outside `klt sta`
(`layout/top/timing.py`), as the fabric's timing does.

## Limits

- One floorplan and one seed.
- The antenna result depends on a klt later than the repository's pin.
- Loader and fabric timing inside each macro are not re-run here; see
  [`20261228-loader-timing.md`](20261228-loader-timing.md) and
  [`20261228-fabric-2x2-timing.md`](20261228-fabric-2x2-timing.md). No path from
  the fabric's ports through the joined design is timed.
- No pad ring, no density fill, no IR-drop analysis of the supply stitch.
- Functional evidence is zero-delay.

## klt gaps filed

klayout-tools#12116 (antenna passes re-route with nothing to repair), #12117 (no
port on a macro pin), #12118 (abstracting a routed block needs a generated pin
descriptor).
