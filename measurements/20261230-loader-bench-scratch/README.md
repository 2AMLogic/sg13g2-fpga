# Loader bench replay after the synthesis scratch change (issue #243)

`verification/fabric-2x2-loader.sh` now stages
`layout/loader/requests/synthesize.json` and the two RTL sources in
`flow/build/fabric-2x2-loader/synth/`. Both entry points were run once from
commit `4dfd4ae`, with klt 0.10.9 (`env.txt`, `inputs.sha256` in each
directory). Functional only: no timing.

| Directory | Command | Baseline compared | Result |
|---|---|---|---|
| `synth/` | `verification/fabric-2x2-loader.sh --out ...` | `../20261228-fabric-2x2-loader/` | nine verdict and mismatch-count line sets equal; `cfg_loader_synth.v` and `area.txt` byte-identical (2115 cells, 60802.5474 um^2) |
| `routed/` | `... --netlist layout/loader/records/20261229T113832Z-87231f0/cfg_loader.routed.v` | that record's `bench/` | nine verdict and mismatch-count line sets equal |

The `inputs.sha256` differences from the baselines are the bench script and
testbench (both changed since those runs), plus, for `synth/`, the added
`record-guard.sh` and `synthesize.json` lines.

A synthesizing run was started with a sentinel file in `flow/build/loader/`;
the sentinel was still there afterwards. The lock-held case is covered by
`verification/test-record-guard.sh` with stub tools.
