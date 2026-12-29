# One uninterrupted loader run with a clean `klt erc` (issue #237)

Question: does one run of `layout/loader/run.sh` reproduce the split-run result
of [`20261228-loader-antenna.md`](20261228-loader-antenna.md), with the files
that tie its steps together kept in the record?

Append-only. The record is `layout/loader/records/20261229T113832Z-87231f0/`.
Earlier records are unchanged.

## Result

**Yes.** `LOADER_ECO=1 layout/loader/run.sh` ran from synthesis to the last
`--check` in one invocation and exited 0 (about 73 minutes on a loaded host).

| Check | Result | File |
|---|---|---|
| `klt erc` (0.10.9) | `clean`, `erc_status: clean`, 0 of 10,817 gates over the limit | `erc.json` |
| `klt drc` | `clean`, 0 violations | `drc.json` |
| `klt lvs` | `match`, power connectivity `match` | `lvs.json` |
| Loader bench on `cfg_loader.routed.v` | the nine verdicts of `20261228-c44b5c8`, intentional failures and refusals included | `bench/` |
| Supply-check controls (`layout/erc-control.sh`) | `pass`: cut reported, removed strap `bridged` | `erc-control/` |
| STA, 20 ns, SPEF, three corners | zero violations in all eight path classes, all endpoints covered | `sta-classes.json` |

The ERC spec is unchanged, no limit is overridden or waived, and no diode
credit is used. The bench and the supply controls were run on this record's
files after `run.sh` finished; they are separate commands by design.

`cfg_loader.gds` (`00e3478a...`) and `cfg_loader.routed.v` (`eede3607...`) are
byte-identical to those of `20261228-c44b5c8`, and the per-class slacks and
violation counts in `summary.json` are equal. The smallest slacks are at
`fast_1p32V_m40C`: 0.079 ns data-input hold, 0.182 ns register-to-register
hold and 0.182 ns reset removal.

## Lineage

`pnr-evidence/` holds the route script, the route database it wrote and the
repaired DEF. Their SHA-256 values match `place-and-route.json` (script),
`eco.json` (database read) and `from-def.json` (DEF read). The offline check in
[`layout/loader/README.md`](../layout/loader/README.md#running-it) passes. The
database hash, `d1fcfd1a...`, is the one the split run's `eco.json` recorded.

The post-route ODB still has no hash in the envelope of the step that writes it
(klayout-tools#11872). Here the retained file and the consumer's hash stand in.

## Versions

klt 0.10.9 (`af4268097dde4c1abbd3bc862dd3fa95b6c5e952`) for every step but the
ECO; klt 0.10.15.dev615 (`a14b44f112950352b0c3ee8b27615917e21b952c`) for
`eco.json`. KLayout 0.30.12, OpenROAD `26Q3-1510-g6cb3f2b704`, Yosys 0.67+post.

## Area

| | `8e42088` (baseline) | `b0e375b` | This record |
|---|---:|---:|---:|
| Die | 75,878.2 um2 | 80,480 um2 | **80,480 um2** |
| Utilization as built | 96.17 % | 93.42 % | 93.44 % before the ECO's 11 buffers (99.8 um2) |

## What follows

`LOADER_ECO` now defaults to 1. `LOADER_ECO=0` still gives the seed-1 layout.

## Limits

As in the split-run note: one passing layout, the margin to the antenna limit
was not assessed beyond "no gate over", the ECO names instances of this seed-3
layout, and nothing is joined to the fabric.
