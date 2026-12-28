# The configuration loader laid out as one macro and timed (issue #234)

Question: `cfg_loader` — the circuit that loads a FABulous frame stream into
the 2×2 fabric and holds its 632 configuration bits — existed only as a
mapped netlist of 60,802.5 µm² of cells, 4.27× the four tiles
([`20261228-fabric-2x2-loader/`](20261228-fabric-2x2-loader/README.md)).
What does it cost laid out, does it pass the tile's physical checks, does it
meet the tile's 20 ns period at the three claim corners with extracted
wires, and does the routed netlist still load the stream?

Append-only. The record is `layout/loader/records/20261228-8e42088/`:
one envelope per step of `layout/loader/run.sh` (the tile flow,
`flow/klt-flow.sh`, with `cfg_loader` as top), the routed stream
`cfg_loader.gds`, the as-built netlist `cfg_loader.routed.v`, the synthesized
and the extracted netlists, the STA scripts, `sweep/` the utilization sweep,
`bench/` the loader bench on the routed netlist, `control/` the supply-check
controls, and `summary.json` (`layout/loader/summarize.py`, every figure
below with the envelope it came from). Pin plan and commands:
[`layout/loader/README.md`](../layout/loader/README.md).

## Result

**The smallest die that routed in the sweep used the 85 % target: 75,878.2 µm²
(275.5 µm square), 96.17 % full as built, 1.812× the 204.63 µm square
fabric (41,873.4 µm²). On that stream DRC is clean, LVS matches, the supply
check is clean, setup is met at 20 ns at the three claim corners on every
path, hold is met on the register paths in the flow's own post-route sweep
and **fails on the input and reset paths** under the tile's zero-input-delay
constraints, and the routed netlist loads `cross_tile.bin` and refuses the
malformed streams exactly as the #229 netlist did.**

| Item | Value | Envelope |
|---|---|---|
| Utilization target / as built | 85 % / **96.17 %** | `place-and-route.request.json` `floorplan.utilization_pct` / `place-and-route.json` `utilization_pct` |
| Die / core | **75,878.2 µm²** / 69,607.6 µm², 275.5 µm square | `place-and-route.json` |
| Ratio to the fabric's 41,873.4 µm² | **1.812** | `summary.json` `layout.ratio_to_fabric_die` |
| Routed wire | 160,588 µm; route DRC 0, antenna 0, global-route overflow 0 | `place-and-route.json` |
| `klt drc` | **clean**, 0 violations (six NWell rules and two MiM-related rules skipped) | `drc.json` |
| `klt lvs` | **match**, power connectivity `match`; 6 `warning` disclosures (fill cells pruned, the four `error[*]` ports declared through an `assign`, 668 pins anchored by name) | `lvs.json` |
| `klt erc` | **clean**; `VDD` and `VSS` one island each; antenna `pass` on 10,311 of 10,311 gates, worst ratio 199.36 against 200.0 | `erc.json` |
| STA, 20 ns, SPEF, propagated clock | **setup met at the three corners on every path**; **hold fails on the input and reset paths** (1,570–1,571 violations, worst −0.334 ns), as measured below | `sta.json` |
| Loader bench on `cfg_loader.routed.v` | nine runs, the #229 verdicts | `bench/logs/*.sim.log` |
| Supply-check control | the line cut is reported (`erc.unconnected_net` on `VDD` and `VSS`, exit 3) once both halves carry the net's name; with the stream's single label the same cut reads `clean`; the single missing strap reads `clean` | `control/` |

## The utilization sweep (`sweep/`)

`layout/loader/sweep.sh` ran `klt place-and-route` on the pin plan's request
at each target, same seed, same PDN, two at a time; `sweep/sweep.json` has
one row per target with its envelope beside it (`u<pct>/`), and
`u<pct>/openroad-metrics/` OpenROAD's own per-stage metrics.

| Target | Floorplan utilization | Before legalization | Outcome | Die |
|---|---:|---:|---|---:|
| 80 % | 82.37 % | 90.70 % | routed: route DRC 0, antenna 0 | 80,480 µm² |
| 84 % | 85.64 % | 94.27 % | routed: route DRC 0, antenna 0 | 76,753.9 µm² |
| **85 %** | 87.35 % | 96.17 % | **routed: route DRC 0, antenna 0 — the record** | **75,878.2 µm²** |
| 86 % | 87.83 % | — | failed in `place`: `DPL-0701` NegotiationLegalizer did not fully converge, 2 violations remain | — |
| 87 % | 89.60 % | 98.65 % | failed in `cts`: `DPL-0701`, 14 violations remain | — |
| 90 % | 92.63 % | 101.96 % | failed in `cts`: `DPL-0038` Utilization greater than 100 %, impossible to legalize | — |

- **The limit is legalization, not routing.** No target overflowed the
  global router (every routed target: `total_overflow` 0, max layer usage
  61 % on Metal2); what stops the sweep is OpenROAD's detailed placer. The
  mapped cells grow by about 13 % during placement repair and CTS (60,802.5
  → 66,940.5 µm² at 85 %, 130 `sg13g2_buf_16` clock buffers among them),
  and the floorplan comes out 2–3 points denser than the target. So the
  as-built utilization is the figure to read: 85 % is 96.17 % full, and
  86 % did not legalize.
- **The margin is one point.** 85 % routed with zero violations and 86 %
  failed. The 80 % and 84 % targets also routed on larger dies.
  A 40 % probe (158,312 µm², 44.6 % as built, route DRC 0) timed the flow
  before the sweep; its envelope was not kept and it is not cited. The
  record's own place-and-route reproduces the sweep's 85 % run: die
  75,878.2 µm², 160,588 µm of wire.
- **Signal routing stays on Metal2–Metal5** (global-route usage 61 % on
  Metal2, 35 % on Metal3, 4 % on Metal4, 0 on the top metals); only 904
  fillers fit at this density.
- **Only the smallest routed die was taken through DRC, LVS, ERC, STA and the
  bench** (`run.sh` on 85 %). The flow's own place-and-route reproduces the
  sweep's: same request, same seed, same die.

## Pin plan as placed

The plan ([`layout/loader/pin-plan.py`](../layout/loader/pin-plan.py)) gives
the loader the fabric's own per-tile shape, seen from south of the fabric:
each tile's `cfg[0..79]` on a horizontal loader edge and `cfg[80..157]` on a
vertical one, the two tiles of a fabric edge on the loader edge that faces
it, and the stream port on the far (south) edge. `place-and-route.json`
`pins[]`, as placed (also `summary.json` `layout.pins_by_edge`):

| Edge | Groups in order along the edge | Pins |
|---|---|---:|
| north | `x1y2_cfg[0..79]`, `x2y2_cfg[0..79]` | 160 |
| south | `clk`, `rst_n`, `word_valid`, `word[31:0]`, `loaded`, `error[3:0]`; `x1y1_cfg[0..79]`, `x2y1_cfg[0..79]` | 200 |
| west | `x1y2_cfg[80..157]`, `x1y1_cfg[80..157]` | 156 |
| east | `x2y2_cfg[80..157]`, `x2y1_cfg[80..157]`; `VDD`, `VSS` on TopMetal2 | 156 + 2 |

Every group sits on its planned edge in its planned order (the two supply
pins are the PDN's straps reaching the die boundary, as on the tile). What
the plan optimizes and what it leaves to the joining step is in
[`layout/loader/README.md`](../layout/loader/README.md); the loader is
about 1.35× the fabric's width at this die, so only its north edge can lie
along a fabric edge. The loader's pins are on Metal2 (north, south) and
Metal3 (west, east), the layers the tile's `cfg` pins are on.

## Timing (`sta.json`)

`klt sta` over the routed DEF with the SPEF extracted from the routed
stream, propagated clock, 20.0 ns, zero input and output delay — the tile's
request and period ([`layout/timing-period.md`](../layout/timing-period.md)).
| Corner | Worst setup | Worst hold | Setup / hold violations | Clock network latency (866 sinks) | Max-transition / max-capacitance violations |
|---|---|---|---:|---|---:|
| `slow_1p08V_125C` | 16.28 ns: `word[1]` → `_1238_/D` | −0.334 ns: removal `rst_n` → `u_x1y1/_511_/RESET_B`; −0.322 ns: hold `word[27]` → `_1304_/D` | 0 / 1,570 | 0.490 ns, skew 0.019 ns | 0 / 0 |
| `typ_1p20V_25C` | 17.67 ns: `word[1]` → `_1238_/D` | −0.223 ns: removal `rst_n` → `u_x1y1/_511_/RESET_B`; −0.210 ns: hold `word[27]` → `_1304_/D` | 0 / 1,571 | 0.317 ns, skew 0.014 ns | 0 / 0 |
| `fast_1p32V_m40C` | 18.47 ns: `word[1]` → `_1238_/D` | −0.152 ns: removal `rst_n` → `u_x1y1/_511_/RESET_B`; −0.140 ns: hold `word[27]` → `_1304_/D` | 0 / 1,571 | 0.214 ns, skew 0.009 ns | 0 / 0 |

All 2,311 nets are annotated from the SPEF (`annotation_complete: true`),
`timing_status: constrained` at every corner, no unclocked register, no
unconstrained endpoint, no max-transition or max-capacitance violation. The
`fmax_mhz` field is not reported here (layout/timing-period.md).

- **Setup is met with margin.** The worst setup path at every corner is an
  input path, `word[1]` → `_1238_/D` (the sync window), about 3.7 ns of data
  delay at the slow corner against 20 ns; the worst recovery (`rst_n` →
  `u_x2y1/_495_/RESET_B`) has more than 20 ns.
- **Hold fails on the paths that start at an input port, and only there is
  it shown to fail.** The worst hold-group paths are the reset removal into
  every flop's `RESET_B` and the data hold from `word` into the storage and
  sync registers. Both are the zero-input-delay assumption acting with a
  propagated clock: the tile's constraints launch `word`, `word_valid` and
  `rst_n` at the ideal clock edge while the flops capture 0.49 ns later at
  the slow corner, and the input paths reach the flops in about 0.15 ns.
  The flow's own post-route sweep (`place-and-route.json` `corners[]`, the
  same clock, no I/O constraints, placement-estimated parasitics) met hold
  at all six decks — 0.424 / 0.268 / 0.179 ns at the claim corners, 0.132 ns
  at `fast_1p65V_m40C` — so the register-to-register paths are met there.
  The `sta.json` envelope does not break its hold count down by path type,
  and the SPEF was not re-run with a path report, so the register paths'
  hold under extracted wires is not separately shown; what is measured is
  the 1,570–1,571 violations above, every worst-group one of them on an
  input or reset path. The P&R request carries no I/O constraints (neither
  does the tile's), so hold repair never saw these paths. A different I/O
  assumption was not tried.

**Word rate.** `cfg_loader` takes one 32-bit word per cycle with
`word_valid` high, so at the 20 ns period the **protocol rate** is one word
per cycle, 50 Mword/s (1.6 Gbit/s); the 246-word `cross_tile.bin` is 246
strobe cycles, 4.92 µs, plus the sync search. Setup is met at 20 ns with
extracted wires at the three claim corners. The rate is **not timing-signed
off**: it holds only under both of these conditions.

1. **Register-to-register hold with extracted wires is unverified.** It was
   met only in the flow's post-route sweep, with placement-estimated
   parasitics.
2. **The stream source meets the input hold and reset removal**, which fail
   at zero input delay by up to 0.334 ns: the source must hold `word`,
   `word_valid` and `rst_n` for at least that long after the clock edge at
   the loader's pins (a source clocked by the same clock network gets that
   from its own insertion delay), or the inputs must be hold-repaired with
   the I/O constraints given to place-and-route.

The bench's one strobe per four cycles is functional only, as in #229. Fmax
is not reported as a figure.

## The loader bench on the routed netlist (`bench/`)

`verification/fabric-2x2-loader.sh --netlist <record>/cfg_loader.routed.v`
skips synthesis and replays the nine runs of #229 on the as-built netlist —
866 `sg13g2_dfrbpq_1`, 754 `sg13g2_mux2_1`, the clock tree's 130
`sg13g2_buf_16` and 152 `sg13g2_buf_1`, as `place-and-route` wrote it — with
zero-delay cell models, wired to the same LVS-matched `fabric_2x2.lvs.v`
(sha256 `c7f6521e…`, checked). The routed netlist is identified by sha256
`c388ac404ce9501cc4457b27dff7a1cadd79086a82d9059553db388a53af41d4`
(`bench/env.txt`, `bench/inputs.sha256`; the netlist itself is the record's
`cfg_loader.routed.v`, `summary.json` `layout.routed_netlist_sha256`).
The replay used the IHP-Open-PDK v0.3.0 source archive at the commit in
`flow/pdk.json`. The archive has no installation stamp, so `bench/env.txt`
reports a null PDK version. The cell model and Liberty hashes match the
original replay.

| Run | Stream | Held bits vs oracle | Parity test |
|---|---|---|---|
| clean | `cross_tile.bin` | 632 compared, 0 mismatches, 0 unknowns | PASS, 96 checks, 0 failures |
| one bit | `perturbed.bin` | 1 mismatch | FAIL, 32 failures |
| swapped frames | `swapped.bin` | 10 mismatches | FAIL, 48 failures, 48 unknowns |
| one bit, loader fidelity | `perturbed.bin` vs `perturbed.cfg` | 0 mismatches | FAIL, 32 failures |
| swapped, loader fidelity | `swapped.bin` vs `swapped.cfg` | 0 mismatches | FAIL, 48 failures, 48 unknowns |
| `bad_select.bin` | select word not one-hot | refused, `error=0001` | — |
| `dup_frame.bin` | a frame selected twice | refused, `error=0010` | — |
| `incomplete.bin` | 79 of 80 frames at desync | refused, `error=0100` | — |
| `trailing.bin` | a word after desync | refused, `error=1000` | — |

The same verdicts as the #229 record, on the netlist as routed.

## The supply check and its controls (`control/`)

`klt erc` with the tile's spec (`layout/loader/requests/erc-spec.json`,
byte for byte the tile's: `VDD` and `VSS` as supplies, the `psub` tie, the
n-well disclosure) on the routed stream is `erc_status: clean`, `VDD` and
`VSS` one matched island each, no finding; antenna `pass` on 10,311 of
10,311 gates against the built-in `ihp-sg13g2` `Ant_b` table (limit 200.0),
worst ratio **199.36** on `gate2588` (an unlabelled gate net; 7 gates above
150, 123 above 100). The margin is 0.6353 ratio units, about 0.32 % of the
limit. The 632 `cfg`
outputs run from their flops to the die edges on Metal2–Metal5, and
OpenROAD's own antenna check (`antenna_violation_count: 0`, the tech LEF's
model) did not insert a diode. The fabric's worst was 77.8.

The loader PDN is a mesh — a Metal1 followpin rail on each of the 70 row
boundaries, 4 VDD and 4 VSS TopMetal1 straps across the height, as many
TopMetal2 straps across the width, each pair joined by a via stack — so one
missing strap strands nothing. `layout/loader/erc-control.sh` ran the same
`klt erc` on three scratch copies of the stream (`control/streams.sha256`
names them; the copies and their full envelopes are scratch):

| Control | What `erc-negative-control.py` did | `klt erc` |
|---|---|---|
| the line cut (`--cut`, x = 134.42 µm, between the two middle TopMetal1 straps) | within a 1 µm strip: removed the strip's part of all 70 Metal1 rails (and of the cell supply pins and PDN pads on them: 141 pieces, 43.19 µm²) and of the 8 TopMetal2 straps crossing (17.6 µm²); no TopMetal1 strap touched | `erc_status: clean`, exit 0: **the severed halves are not reported** |
| the same cut, west-labelled (`--label-west`) | as above, and first a `VDD` and a `VSS` label on each supply's straps at the west end (8 labels on 134/25), so both halves carry the net's name | **`erc_status: violations`, exit 3**: `erc.unconnected_net` on `VDD` and on `VSS`, each "resolves to 2 disconnected electrical islands", a west island (x 0–133.9 µm) and an east one (134.9–275.5 µm) |
| one strap (`--remove-strap VDD --index 1`) | removed the second VDD TopMetal1 strap from the west (x = 99.72 µm, 606.0 µm²) with all 4 TopVia2 and 70 TopVia1 cuts | `erc_status: clean`, exit 0: the mesh hides it |

- **The control that must fail fails on the supply check**: with both halves
  named, the cut is two `erc.unconnected_net` findings on the two supplies
  and nothing else (`control/cutwl.summary.json`).
- **A finding about the check itself.** The tile's spec names each supply
  once, at its pin, and `erc.unconnected_net` counts *labelled* islands:
  the same cut with the stream's own labels reads `clean` while the west
  half of the PDN is stranded (`control/cut.summary.json`: `VDD` and `VSS`
  one matched island each). The fabric record saw its split only because
  each tile carries its own prefixed label; a single-label block's severed
  supply is invisible to this check unless the spec declares `roles` for
  the net (klt's `erc.unlabelled_conductor`, which would grade every
  unlabelled conductor on the owned layers). So the loader's own `clean`
  establishes one labelled island per supply, not that every strap contact
  is made; the per-strap contact check the tile has (`assemble.py`'s) has
  no counterpart here.
- **One removed strap is hidden** by the mesh (the redundancy case), which
  is why the control cuts a line, not a strap.

## What this record does NOT establish

- **85 % gave the smallest routed die among the trials.** 86 %
  failed to legalize; nothing between 85 and 86 was tried, and the sweep is
  one seed (`seed: 1`) per target.
- **No sign-off.** `klt drc` skips six NWell rules on `nactiv` and two
  MiM-related rules (`metal5.enclosing.mim.1` and `mim.enclosing.topvia1.1`,
  listed in `drc.json` `coverage.rules_skipped`) and has no rule for pSD;
  `klt erc` grades the `Ant_b` antenna
  ratio only; density, IR drop and electromigration are not evaluated.
- **Input-path and reset hold at zero input delay fails** (above). The
  stream source's own timing is not modelled, and the P&R request carries
  no I/O constraints (the tile's does not either), so hold repair did not
  see those paths. The register paths' hold under the SPEF is not separately
  reported. The word-rate statement is conditional on it.
- **Antenna is within 0.32 % of the `Ant_b` limit** on one gate (199.36 of
  200.0), by klt erc's model; a different model or a longer wire would fail
  it.
- **The supply check is single-label** (`erc.unconnected_net` counts
  labelled islands): a severed rail or strap in the loader's own stream
  would not be reported, as the first control shows.
- **Nothing is joined.** The loader is laid out alone; where it sits against
  the fabric and how its 632 outputs reach the tiles' `cfg` pins is the
  later step the pin plan prepares for.
- **No timing on the fabric or on the loader's outputs into it.** The
  output paths end at the loader's pins with zero output delay; the tiles'
  `cfg` setup is not in this analysis.
- **The bench is zero-delay** (functional); the SDF was not exported
  (`sta.json` `sdf: false`).

## Tools (`summary.json` `tools`, each envelope's `provenance`)

| Tool | Version | Role |
|---|---|---|
| klt | 0.10.9 (`af4268097dde…`, the `signoff.yml` pin) | every step, through `uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt`; the host `klt` is newer and was not used |
| KLayout | 0.30.12 | DRC, extract, LVS, ERC engines (`flow/klt-engine-gate.sh`) |
| OpenROAD | 26Q3-1510-g6cb3f2b704 (docker `openroad/orfs@sha256:bb7f3169…`) | place-and-route, STA; `-threads 1`; about 16 min to route at 85 %, 5.5 min for the SPEF |
| Yosys | 0.67+post (`b8e7da6f40ae`) | mapping; the synthesized netlist is byte-identical to the #229 record's (sha256 `2c3e1c5e…`) |
| PDK | ihp-sg13g2 `fetched:0.3.0`, `sg13g2_stdcell_typ_1p20V_25C` for implementation; the three claim decks for STA | Liberty, LEF, GDS, cell models |
| Icarus Verilog | 13.0 (stable) | the bench |

## Commands

```sh
set -e
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
export KLT
export RECORD_ID="$(date -u +%Y%m%d)-$(git rev-parse --short HEAD)"
record="layout/loader/records/$RECORD_ID"
scratch="$(mktemp -d)"
layout/loader/sweep.sh --out "$scratch/sweep" 80 84 85 86 87 90
layout/loader/run.sh
layout/loader/sweep.sh --collect --out "$record/sweep" 80 84 85 86 87 90
verification/fabric-2x2-loader.sh --netlist "$record/cfg_loader.routed.v" --out "$record/bench"
layout/loader/erc-control.sh "$record"
python3 layout/loader/summarize.py "$record"
```
