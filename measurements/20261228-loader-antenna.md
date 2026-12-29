# The configuration loader with a clean `klt erc` (issue #237)

Question: can `cfg_loader` pass `klt erc` on antenna as well as on supplies,
without overriding a limit, and keep the timing result of
[`20261228-loader-timing.md`](20261228-loader-timing.md)?

Append-only. The record is `layout/loader/records/20261228-c44b5c8/`. Earlier
records are unchanged.

## Result

- **`klt erc` 0.10.9 is clean**: `status: clean`, `erc_status: clean`, **0 of
  10,817 gates** over the limit, one island per supply. The ERC spec is
  unchanged, no limit is overridden or waived, and **no diode credit is used**:
  every gate is held to the no-diode `Ant_b` limit (200).
- DRC `clean`, LVS `match` (power connectivity `match`), the bench's nine
  verdicts as before, supply-check controls pass.
- Timing under the same model: zero violations in every path class at the three
  corners, all endpoints covered.

## What changed

1. Place-and-route seed 1 → 3. Utilization target (80 %) and die are as before.
2. A post-route ECO (`layout/loader/requests/eco.json`,
   `klt place-and-route --eco`) inserts **11 `sg13g2_buf_2`** on `rst_n` and
   `word[3,6,7,9,10,13,14,15,16,25]`. These are the input nets that were over,
   or near, the limit in the seed-3 layout: long wires from a south-edge pin to
   small gates. A buffer part-way along splits the wire. Its signal routing is
   capped at Metal5, so it stays off the supply-only TopMetals. The archived
   `eco.pnr-request.json` does **not** show that cap: see the correction below.
3. The repaired DEF is merged with `--from-def`. DRC, LVS, ERC, extraction, STA
   and the bench all read the repaired stream and netlist.

The ECO document names instances of the seed-3 layout. A change to the RTL, the
P&R request or the tool versions can invalidate it; it then has to be rebuilt.

**The ECO is not a local edit.** Legalization moved 641 unedited instances and
981 nets outside the edit set changed route guides (`eco.json`). It runs no
antenna repair; the antenna result is what `klt erc` measures afterwards, not a
property the ECO guarantees.

**Correction: the archived ECO request is not the effective one.** The
record's `eco.pnr-request.json` is the ordinary, uncapped place-and-route
request: it has no `.library.route_layers`. The request the ECO ran with is that
file plus exactly this delta, which `layout/loader/run.sh` applies as
`FLOW_ECO_JQ`:

```sh
jq '.library.route_layers={"low":"Metal2","high":"Metal5"}' eco.pnr-request.json
```

In review of PR #246 the repair Tcl was regenerated with klt `a14b44f11295`
from the recorded edits and paths. The archived request selects
`Metal2-TopMetal2` (SHA-256 `5c943a3e…`); with the delta above the script is
`f1df8085…`, the `script_sha256` in `eco.json`. Replaying the archived file as
is selects the wrong layers.

`layout/loader/run.sh` now applies the ECO and seed 3 only with `LOADER_ECO=1`;
its default is seed 1 with no ECO.

## Versions

| Step | klt |
|---|---|
| Every step but the ECO | 0.10.9 (`af4268097dde4c1abbd3bc862dd3fa95b6c5e952`) |
| The ECO (`eco.json`) | 0.10.15.dev615 (`a14b44f112950352b0c3ee8b27615917e21b952c`, on klayout-tools `main`); 0.10.9 has no `--eco` |

KLayout 0.30.12 throughout.

## How the record was produced

**Not by one uninterrupted `layout/loader/run.sh` run.** `run.sh` ran synthesis
and place-and-route. The ECO was then not run again inside it, for lack of time:
`eco.json` is from a run of the same ECO document and effective request on the
route database of an earlier run of the same place-and-route request. The ECO envelope records its input as
`sha256:d1fcfd1a9a306f86ee8e02802714c64e8697d939d94c65fb83752d71e8962ce8`.
The operator reported a matching hash for the database from this run. The
record omits that database and the repaired DEF, so the comparison cannot
be repeated from this record. The later steps ran through `flow/klt-flow.sh`
with finished steps replayed. This record therefore leaves the end-to-end
`FLOW_ECO` invocation unverified.

## Physical checks

| Check | Result | File |
|---|---|---|
| `klt erc` | `clean`; 0 antenna-violating gates of 10,817 | `erc.json` |
| `klt drc` | `clean`, 0 violations | `drc.json` |
| `klt lvs` | `match`, power connectivity `match` | `lvs.json` |
| Loader bench on `cfg_loader.routed.v` | nine verdicts as the baseline, intentional failures and refusals included | `bench/logs/` |
| Supply-check controls (`layout/erc-control.sh`) | `pass`: cut reported on both supplies, removed strap `bridged` | `erc-control/` |

## Timing

20 ns, propagated clock, SPEF, on the repaired layout. Worst slack in ns / violation count (`sta-classes.json`).

| Class (endpoints timed) | `slow_1p08V_125C` | `typ_1p20V_25C` | `fast_1p32V_m40C` |
|---|---:|---:|---:|
| register-to-register hold (866/866) | +0.431 / 0 | +0.272 / 0 | +0.182 / 0 |
| data-input hold (866/866) | +0.219 / 0 | +0.126 / 0 | +0.079 / 0 |
| reset removal (866/866) | +0.509 / 0 | +0.299 / 0 | +0.182 / 0 |
| output hold (637/637) | +0.721 / 0 | +0.459 / 0 | +0.309 / 0 |
| register-to-register setup (866/866) | +16.097 / 0 | +17.534 / 0 | +18.389 / 0 |
| data-input setup (866/866) | +4.545 / 0 | +6.593 / 0 | +7.764 / 0 |
| reset recovery (866/866) | +6.475 / 0 | +7.733 / 0 | +8.513 / 0 |
| output setup (637/637) | +19.130 / 0 | +19.439 / 0 | +19.624 / 0 |

Hold margins at the fast corner stay small: 0.079 ns data-input hold, 0.182 ns reset removal.

The model is that of [`layout/loader/README.md`](../layout/loader/README.md#timing).

## Area

| | `8e42088` (baseline) | `b0e375b` | This record |
|---|---:|---:|---:|
| Die | 75,878.2 µm² | 80,480 µm² | **80,480 µm²** |
| Utilization as built | 96.17 % | 93.42 % | 93.44 % before the ECO; the 11 buffers add 99.8 µm² of cells (0.14 % of the core) |

## Tried and rejected (`trials/`)

| Attempt | Antenna gates over limit |
|---|---:|
| Seed 3, no ECO | 2 |
| Seed 1, `max_capacitance_pf` 0.06 | 4 |
| Seed 1, `max_capacitance_pf` 0.05, 78 % | 6 |
| Seed 1, `max_capacitance_pf` 0.04 | place-and-route fails at CTS |
| Seed 3, ECO with 2 buffers | 1 |
| Seed 3, ECO with 3 buffers | 3, and a signal on TopMetal1 |
| **Seed 3, ECO with 11 buffers, Metal5 cap** | **0** |

## The three gates of `20261228-b0e375b`

For information only; no verdict here relies on it. The unmerged fix for
[klayout-tools#11761](https://github.com/2AMLogic/klayout-tools/issues/11761)
(PR #11778, head `2835c9c`) finds a marked diode (4.03 µm²) on `gate1` and
`gate4` and passes them, and finds no diffusion on `gate7`, which stays a
violation (`trials/b0e375b-pr11778.json`). Waiting for that fix would not have
made the earlier layout clean.

## Limits

- One passing layout. The margin to the antenna limit was not assessed beyond
  "no gate over".
- As before: nothing is joined to the fabric; `sta-classes.json` comes from
  OpenSTA outside `klt`'s envelope (klayout-tools#11747);
  `place-and-route.json`'s corner figures are not cited (klayout-tools#10681),
  and they describe the layout before the ECO.
