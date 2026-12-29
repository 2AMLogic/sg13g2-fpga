# Trial latch tile: timing constraints and frame interface limits (issue #249)

The constraints of `logic_tile_cfg_latch`, written by
[`sta-request.py`](sta-request.py) into `requests/sta.json`. Results:
[`measurements/20261229-tile-cfgmem-timing.md`](../../measurements/20261229-tile-cfgmem-timing.md).

## Frame write

```
FrameStrobe[q]  _______/‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾‾\______________
FrameData       XXXXXXX< valid                 >XXXXXXXXXXX
                       rise                  fall
                         <-- setup -->|<- hold ->
```

The latches (`sg13g2_dlhq_1`) are transparent while their strobe is high and
keep what is on `D` when it falls. `FrameData` and `FrameStrobe` are
referenced to each other at the tile's own pins.

## Constraints

| Item | Constraint | Meaning |
|---|---|---|
| Strobe pulses | `FrameStrobe[0..4]` are clocks, high 10 ns of 20 ns, propagated | All 158 latch `GATE` pins are clocked. The five share one waveform for analysis; which one pulses is the loader's business. |
| Data setup | `FrameData` settled when the strobe rises (10 ns before it falls) | Input delay max 0 against the strobe. |
| Data hold | `FrameData` unchanged until 5 ns after the strobe falls | Input delay min −5 ns (the next period's launch, at 20 ns, minus 5). |
| Frames 5..19 | strobes are wires to `FrameStrobe_O`, not clocks | They reach no latch. |
| Pass-throughs | `FrameData_O`, `FrameStrobe_O`: max output delay only | Constrained; no hold check is invented at a port with no capturing element. |
| Static configuration | `clk` and the strobes are asynchronous clock groups | No path from a latch or from `FrameData` into the logic, its flip-flops or the outputs is timed. STA does not check that the configuration is in fact static: no frame may be written while the logic is in use. |
| Logic | `clk` 20 ns, 0 ns input and output delay on the 32 track pins | As the present tile ([`layout/timing-period.md`](../timing-period.md)). |
| Boundary | zero-transition edges at input pins, no load on output pins | No drive or load model; the present tile's STA has none either. |

The 10 ns and 5 ns are demonstration values fixed before any run, not limits.
The limits are below.

## Limits of the frame interface

Stated for the slow, typical and fast corners together, from the extracted
wires of the record named in the results note. Computed values, then what the
interface asks for:

| Limit (ns, at the tile pins) | slow | typ | fast | **Stated** |
|---|---:|---:|---:|---:|
| Minimum strobe high time (library pulse width) | 0.094 | 0.051 | 0.024 | **0.16** |
| Data settled before the strobe falls | 0.154 | 0.099 | 0.066 | **0.16** |
| Data held after the strobe falls | −0.061 | −0.037 | −0.027 | **0** |

A strobe of 0.16 ns with data already settled at its rise meets all three;
the `minimum` run checks exactly that (and hold 0) at the three corners. The
stated width is the setup figure rounded up, because data that only settles at
the rise needs the pulse to be that long. A negative hold is the strobe's path
to `GATE` being shorter than the data's to `D`, less the latch's own hold
time.

These are the tile's internal limits under ideal edges, with no margin. They
are not an operating point for a frame source: its edge rates, its skew
between strobe and data, and the frame chain over more than one tile are not
in them. Each pass-through is one net from pin to pin, so its delay is not
resolved here.

## How the limits are read

The runs are one constraint set with three numbers changed
(`sta-request.py` `PROBES`), and `timing.txt` of a record derives the table
from their envelopes (`sta-request.py --report <record>`; it exits 4 when an
expectation fails):

| Run | Strobe high | Data settled before fall | Data held after fall | Gives |
|---|---:|---:|---:|---|
| `sta` | 10 | 10 | 5 | the nominal check; hold need = 5 − hold slack |
| `control` | 10 | 10 | −1 | **control:** the data edge inside the hold window; all 158 latches violate hold, and the hold need agrees with `sta`'s |
| `width` | 0.01 | 0.01 | 0 | 158 pulse width violations; minimum = 0.01 − worst slack |
| `setup` | 10 | 0 | 0 | 158 setup violations; setup = −worst slack |
| `minimum` | 0.16 | 0.16 | 0 | the stated values, clean |

In the nominal run the latch setup slack reads 0.000 ns: the data arrives
while the latch is transparent and OpenSTA borrows time. It is not a margin,
and no `fmax_mhz` of these runs is a figure.
