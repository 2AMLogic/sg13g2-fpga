# Timing of the latch-based trial tile: frame interface limits and logic delays at three corners (issue #249)

Question: the trial tile of issue #239 (`logic_tile_cfg_latch`, 158
`sg13g2_dlhq_1`) had no clock on its latches, so nothing checked that a frame
loads safely, and its logic paths had no three-corner report. Does it time,
what must the frame interface hold to, and what does the in-tile storage do to
the logic paths?

Append-only. The record is
`layout/tile-cfgmem/records/20261229-b25ccdc/`; the constraints and the
method are [`layout/tile-cfgmem/timing.md`](../layout/tile-cfgmem/timing.md).
The layout is that of `20261228-303a5aa`, reproduced: the same stream
(sha256 `a7b5bc60…`) and as-built netlist (`c1f2a4e6…`), with SPEF extracted
from it and `klt sta` on the routed DEF. **A single-tile study;** ADR-0006 and
the tile records stay in force.

## Result

- **The tile times at slow, typical and fast with extracted wires, with no
  unclocked register and complete constraints** (`unclocked_registers` 0,
  `constraint_completeness` `complete`, SPEF annotation complete) and, at the
  nominal frame write (10 ns strobe, data held 5 ns), no setup, hold or pulse
  width violation.
- **Frame interface: strobe high at least 0.16 ns, `FrameData` settled 0.16 ns
  before the strobe falls, and held 0 ns after it** (computed hold need
  −0.061 / −0.037 / −0.027 ns). Ideal edges at the tile pins, no margin.
- **Logic paths are slower than the present tile's: the worst input-to-output
  path is 2.610 ns against 2.319 ns at the slow corner** (+0.291 ns, +12.5 %),
  1.632 against 1.452 ns typical, 1.065 against 0.947 ns fast.
- **Control:** with the data edge moved to 1 ns before the strobe falls, all
  158 latches violate hold at every corner (worst −0.939 / −0.963 / −0.973 ns).

## Frame interface limits (`timing.txt`)

| Limit at the tile pins (ns) | slow | typ | fast | Stated |
|---|---:|---:|---:|---:|
| Minimum strobe high time | 0.09416 | 0.05095 | 0.02435 | 0.16 |
| Data setup before the strobe's fall | 0.15411 | 0.09908 | 0.06555 | 0.16 |
| Data hold after the strobe's fall | −0.06131 | −0.03689 | −0.02731 | 0 |

The stated strobe width is the setup figure rounded up (data that settles
only when the strobe rises needs the pulse that long), not the library pulse
width. The `minimum` run applies 0.16 / 0.16 / 0 and is clean at all three
corners.

## Logic paths against the present tile

Both tiles under the same `clk` constraints (20 ns, 0 ns I/O delay), with the
configuration static: cut by asynchronous clock groups on the latch tile and
by `false_path_from` on `cfg[157:0]` on the present tile. The present tile is
position x1y1, rebuilt and accepted only because its stream is that of
`layout/records/20261224-83b43eb/x1y1/` (`baseline.sha256`).

| Worst setup path into the 16 outputs (ns) | latch tile max | present max | latch mean | present mean |
|---|---:|---:|---:|---:|
| slow | 2.610 | 2.319 | 2.434 | 2.280 |
| typ | 1.632 | 1.452 | 1.522 | 1.428 |
| fast | 1.065 | 0.947 | 0.992 | 0.931 |

Per output the difference runs from −0.010 ns to +0.332 ns at the slow corner
(`timing.txt` lists all 16 at each corner). The largest path from any track
input is the same as the largest into any output, so no path into a slice
flip-flop is longer. The configuration paths themselves are not in either
column. These are separate place-and-route results of different die sizes
(23,465.6 against 10,468.4 µm²) at one seed each: the difference is that of
the two layouts, not a cost isolated to the latches.

The present tile's figures here differ in scope from its records', which time
`cfg` as an input with 0 ns delay; its records are unchanged.

## What this does not show

- No frame source, frame chain or second tile: each pass-through is one net
  from pin to pin whose delay is not resolved, and skew between strobe and
  data over a fabric is open (relevant to the 2×2).
- No input slew or output load at the boundary; the limits are of this
  layout, at one seed, without margin, on the library's characterization.
- That the configuration is static during use is an interface assumption, not
  a check. Outputs while a frame is being written are not timed.
- The latch setup slack of the nominal run is 0.000 ns by time borrowing, so
  no `fmax_mhz` or setup slack of these runs is a figure.
- Not a gate-level timed simulation.

## Tools

klt 0.10.9 (the `signoff.yml` pin, `uvx`), OpenROAD 26Q3-1510-g6cb3f2b704,
KLayout 0.30.12, ihp-sg13g2 `sg13g2_stdcell` at `slow_1p08V_125C`,
`typ_1p20V_25C`, `fast_1p32V_m40C`; each envelope's `provenance` names what
ran it, and `sta*.tcl/` keeps every script.

```sh
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
export KLT
layout/tile-cfgmem/run.sh                                        # flow, STA, controls, comparison
python3 layout/tile-cfgmem/sta-request.py --report layout/tile-cfgmem/records/<id>
```
