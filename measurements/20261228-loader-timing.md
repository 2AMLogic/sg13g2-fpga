# The configuration loader timed under a stated input and reset model (issue #237)

Question: with a declared arrival window for `word`, `word_valid` and the
deassertion of `rst_n`, does `cfg_loader` close 20 ns timing with extracted
wires at the three claim corners, register-to-register hold included?

Append-only. The record is `layout/loader/records/20261228-b0e375b/`, one
`layout/loader/run.sh` run. The baseline
([`20261228-loader-layout.md`](20261228-loader-layout.md), record
`20261228-8e42088`) is unchanged.

## Result

- **Timing closes.** Zero setup, hold, recovery and removal violations at all
  three corners, in every path class, with every endpoint timed.
- **ERC is not clean: the timing result comes with an open antenna item.**
  `klt erc` reports the supplies `clean` but **three gates over the `Ant_b`
  limit** (201.8, 205.9 and 234.0 against 200). `run.sh` exits 3 for this.
  The issue's "ERC `clean`" criterion is **not met**.
- DRC `clean`, LVS `match`, the bench's nine verdicts as before.

## Timing model

Stated and justified in
[`layout/loader/README.md`](../layout/loader/README.md#timing): `word[31:0]`,
`word_valid` and the deassertion of `rst_n` arrive **0.0 ns at the earliest
and 10.0 ns at the latest** after the rising edge of `clk` at the loader's
pin. `rst_n` deassertion is assumed synchronous to `clk`; recovery and removal
are checked on it at every flop. Outputs have zero output delay.

## What timing repair was given and did

`place-and-route.request.json` is the effective request: `input_delay_ns: 0.0`
(the earliest arrival; klt 0.10.9 takes one scalar), `output_delay_ns: 0.0`,
`hold_margin_ns: 0.1`, `max_fanout: 32`, `max_antenna_repair_iterations: 5`,
utilization 80 %. `pnr-evidence/` keeps OpenROAD's place and CTS scripts
(`set_input_delay 0.0`, `repair_timing -hold -hold_margin 0.1`) and logs:
repair found 768 endpoints below the hold margin and inserted 36 hold
buffers. The latest arrival (10 ns) is not given to place-and-route; final
STA (`sta.json`, request `layout/loader/requests/sta.json`) applies both.

## Timing (20 ns, propagated clock, SPEF)

`sta.json`: all 2,522 nets annotated (`annotation_complete: true`), no
unconstrained endpoint, no unclocked register (866 clock sinks), no
max-transition or max-capacitance violation. Per class from
`sta-classes.json`; each cell is worst slack in ns / violation count.

| Class (endpoints timed) | `slow_1p08V_125C` | `typ_1p20V_25C` | `fast_1p32V_m40C` |
|---|---:|---:|---:|
| register-to-register hold (866/866) | +0.425 / 0 | +0.269 / 0 | +0.179 / 0 |
| data-input hold (866/866) | +0.193 / 0 | +0.111 / 0 | +0.070 / 0 |
| reset removal (866/866) | +0.357 / 0 | +0.208 / 0 | +0.124 / 0 |
| output hold (637/637) | +0.720 / 0 | +0.459 / 0 | +0.308 / 0 |
| register-to-register setup (866/866) | +16.262 / 0 | +17.641 / 0 | +18.462 / 0 |
| data-input setup (866/866) | +4.858 / 0 | +6.788 / 0 | +7.890 / 0 |
| reset recovery (866/866) | +6.517 / 0 | +7.755 / 0 | +8.528 / 0 |
| output setup (637/637) | +19.124 / 0 | +19.435 / 0 | +19.622 / 0 |

"Endpoints timed" equals the endpoints in the structural fan-out of each
class's startpoints. **The smallest margins are at the fast corner**: 0.070 ns
data-input hold and 0.124 ns reset removal.

**Loading rate.** At the 20 ns evaluation point, one 32-bit word per cycle
(50 Mword/s) is met **on the condition that the stream source keeps the window
above**. A source that changes an input before the loader's clock edge, or
later than 10 ns after it, or deasserts `rst_n` asynchronously, is outside
this result. Fmax is not reported.

## Physical checks

| Check | Result | File |
|---|---|---|
| `klt drc` | `clean`, 0 violations (same skipped rules as the baseline) | `drc.json` |
| `klt lvs` | `match`, power connectivity `match` | `lvs.json` |
| `klt erc`, supplies | `erc_status: clean`, no finding | `erc.json` |
| `klt erc`, antenna | **`violations`: 3 of 10,805 gates** (Metal4/Metal5) | `erc.json` |
| Loader bench on `cfg_loader.routed.v` | the nine baseline verdicts, intentional failures and refusals included | `bench/logs/` |
| Supply-check controls (`layout/erc-control.sh`) | **not run**: the script stops unless the uncut stream exits 0, and the antenna findings make it exit 3 | |

**About the antenna item.** OpenROAD's own check reports 0 violations
(`antenna_violation_count: 0`) after inserting antenna diodes (29 in the
routed netlist). `klt erc` does not model protection diodes and applies the
no-diode limit to every gate
([klayout-tools#11761](https://github.com/2AMLogic/klayout-tools/issues/11761)).
Whether the three gates have a diode on their nets is **not established**
(`klt erc` does not name them), so this is recorded as a violation, not
explained away.

## Area

| | Baseline `8e42088` | This record |
|---|---:|---:|
| Die | 75,878.2 µm² | **80,480 µm²** (+6.1 %) |
| Ratio to the 41,873.4 µm² fabric | 1.812 | 1.922 |
| Utilization target / as built | 85 % / 96.17 % | 80 % / 93.42 % |

## Layouts rejected on the way (`trials/`)

| Layout | Die | DRC | Supplies (`klt erc`) | Antenna gates over limit |
|---|---:|---|---|---:|
| 85 %, one antenna-repair pass | 75,878.2 µm² | 1 (`metal2.space.1`) | `erc.unlabelled_conductor` on `VDD` (TopMetal1) | 12 |
| 80 %, one antenna-repair pass | 80,480 µm² | clean | clean | 2 |
| 78 %, five passes | 82,483.8 µm² | not run | clean | 6 |
| **80 %, five passes (the record)** | 80,480 µm² | clean | clean | **3** |

No layout tried passed the antenna check. The baseline's passed it by 0.32 %.

## Limits

- One seed. 85 % was not retried with more repair passes.
- `place-and-route.json`'s own corner figures are not cited: klt 0.10.9 times
  them with ideal clocks (klayout-tools#10681).
- `sta-classes.json` comes from OpenSTA run outside `klt`'s envelope, on the
  script `klt sta` generated
  ([klayout-tools#11747](https://github.com/2AMLogic/klayout-tools/issues/11747)).
  Its totals agree with `sta.json` (zero violations).
- Nothing is joined to the fabric; output paths end at the loader's pins.
- The utilization sweep was not repeated under the new constraints.

## Commands

```sh
export KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt"
export RECORD_ID="$(date -u +%Y%m%d)-$(git rev-parse --short HEAD)"
record="layout/loader/records/$RECORD_ID"
layout/loader/run.sh            # exits 3: the antenna violations
verification/fabric-2x2-loader.sh --netlist "$record/cfg_loader.routed.v" --out "$record/bench"
python3 layout/loader/summarize.py "$record"
```
