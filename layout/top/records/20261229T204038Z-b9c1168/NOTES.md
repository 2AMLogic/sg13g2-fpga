# What happened after `run.sh` (record 20261229T204038Z-b9c1168)

`run.log` is the run's output, produced by `layout/top/run.sh` at `b9c1168`.
Every step through `extract-parasitics` ran in it. Two things were then
corrected by hand, and the run was not repeated:

1. **Cut-supply control assertion.** The script expected the finding
   `erc.expected_short_missing`. `klt erc` reported the cut as
   `erc.unconnected_net` on `VDD` (2 islands), so the script printed `FAIL`.
   The corrected assertion (`erc_status == "violations"` and an
   `erc.unconnected_net` finding naming `VDD`) is true on
   `control/cut-erc.json.gz` and false on the uncut `erc.json`.
2. **The last two steps.** `run.sh` was edited for (1) while bash was still
   reading it, which ended the run with a syntax error after the extraction.
   `timing.py` and `summarize.py` were then run on this record directly, with
   the arguments the script gives them. `timing.json`, `timing-nets.tsv`,
   `timing-example-*.txt` and `summary.json` come from those runs.

`erc-pinned.json`, `extract-parasitics.json` and `control/cut-erc.json` were
compressed afterwards (`gzip -n -9`), as the script now does itself.

`bench/inputs.sha256` also lists the standalone fabric netlist
(`layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v`). The joined
replay does not compile it: its only design netlist is `demo_2x2.lvs.v`
(`bench/cfg_loader_routed.v`, the runner's name for the replayed file). The
script no longer lists it in this mode.
