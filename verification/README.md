# verification

Bitstream-level and BEL-level verification of the stamped tile, run with
Icarus Verilog (version pinned in `flow/toolchain.json`) against the stamped
RTL in `rtl/common/rtl/`. The benches are self-checking Verilog stamped under
`verification/common/` and are run as stamped (not cocotb; see issue #11).

## Cold start

```bash
verification/cold-start.sh         # the next two lines in one command (the T1 item-9 cold start)
verification/run.sh --setup        # once: fetch the pinned OSS CAD Suite + FABulous venv into flow/build/ (no host-wide EDA install; host prerequisites listed below)
verification/run.sh                # run everything; logs in flow/build/verification/
verification/run.sh --out measurements/<new-id>   # keep a record (refuses a non-empty dir)
verification/run.sh --update-fixtures             # rewrite verification/bitstream/ after an intended change
verification/blinky.sh             # the one-command blinky (README § Reproduce): map verification/blinky/blinky.v, assemble its stream, simulate it; logs in flow/build/blinky-run/
verification/fabric-2x2.sh         # G2 (issue #80): generate the 2×2 fabric, map cross_tile.v, `bit_gen` assemble, check the LOGIC4→LOGIC4 crossing; logs in flow/build/
verification/fabric-2x2-bitstream.sh  # G3 (issue #65): the bitstream-level 2×2 test — multi-tile assembly (== `bit_gen`), fabric replay, one-bit perturbation detected; logs in flow/build/fabric-bitstream-2x2/
verification/fabric-2x2-gatelevel.sh  # issue #219: the cross-tile configuration on the assembled 2×2 fabric netlist, with two negative controls; needs the ihp-sg13g2 PDK, klt and jq, so it is not part of the cold start
KLT="uvx --from klayout-tools==<pin> klt" verification/fabric-2x2-loader.sh  # issue #229: a FABulous frame stream loaded through cfg_loader (synthesized onto sg13g2_stdcell) into that netlist, with two mutants and four malformed streams, and the loader's mapped area; needs the PDK, klt at the pin and yosys
KLT="uvx --from klayout-tools==<pin> klt" verification/fabric-2x2-loader.sh --netlist <loader record>/cfg_loader.routed.v --out DIR  # issue #234: the same nine runs on a routed loader netlist instead of a fresh synthesis
KLT="uvx --from klayout-tools==<pin> klt" verification/tile-cfgmem.sh [--out DIR]  # issue #239: frame transactions into the two experimental tiles of rtl/experimental/ against the committed map and the stamped tile, two broken stores as negative controls, both mapped onto sg13g2_stdcell with the base tile as a control and the area accounting; --netlist FILE replays on a routed latch-tile netlist; needs the PDK, klt at the pin and yosys
verification/fabric-2x2-cfgmem.sh --record <layout/fabric-2x2-cfgmem record> [--out DIR]  # issue #248: cross_tile.bin and perturbed.bin as frame transactions into the assembled latch-tile fabric netlist, zero delay, with a cut-lane control; needs the PDK and klt (to locate it)
```

Needs `iverilog`/`vvp` on `PATH` at the pinned version, `python3`, `uv`, `curl`.
Single process, no `-j`; each `vvp` run is bounded by `SIM_TIMEOUT_SECONDS`
(default 600). Without the toolchain the generated-fabric benches are listed
`NOT-RUN` with the reason. Exit status is nonzero only if a bench FAILs.

## What each stage does and does not prove

| Stage | Proves | Does not prove |
|---|---|---|
| `tb_lut4_slice`, `tb_logic_tile`, `tb_switch_matrix`, `tb_logic_tile_routed`, `tb_logic_tile_gapfill` | stamped RTL behaves as its benches specify | anything about the FABulous-generated modules or a bitstream |
| `gen_switch_matrix_drift` | stamped switch-matrix RTL equals its stamped generator's output | |
| `tb_lut4_ff_bel_equiv`, `tb_switch_matrix_equiv` | FABulous-generated BEL / switch matrix equal the stamped RTL (same pinned generator output) | routing quality |
| `tb_boundary_fwd` | generated tile forwards clock/frame ports | |
| `fixtures_*`, `assembler_reproduce` | `top_io.v`/`top_reg.v` map (yosys + nextpnr-generic) onto the generated fabric; the assembled stream is byte-identical to FABulous `bit_gen`; fixtures in `bitstream/` are reproducible | |
| `tb_logic_tile_bitstream` (`comb`, `reg`) | a stream loaded through the frame interface configures the single-LOGIC4 harness so the mapped design behaves as its independent oracle; every used routing/LUT/FF bit flip is detected (`+mutate`); malformed streams are rejected (`+expect_reject`) | see below |
| `verification/fabric-2x2-bitstream.sh` (G3) | All three mapped streams (`cross_tile`, `top_io`, `top_reg`) match FABulous `bit_gen`. The cross-tile stream passes 96 simulation checks through the configuration port. Flipping one `INIT` bit produces the expected 32 failures. Five hashes tie the generated fabric, cross-tile route and stream to G2. | routing quality, timing, area; the FF path and the wider routing space stay covered by the single-tile mutate sweep |
| `verification/fabric-2x2-gatelevel.sh` (#219) | The LVS-matched netlist of the assembled 2×2 fabric, with the decoded `cross_tile.cfg` on its `cfg` buses, passes 96 checks; `perturbed.cfg` fails 32 and a cut `x2y1_w_out[0]` fails 48. The bench supplies three harness loopbacks and forces 19 LUT input pins (listed in `gatelevel/fabric_2x2_harness.vh`, which `tb_fabric_gatelevel.v` and `tb_fabric_loader.v` share) | frame-stream loading, timing, the FF path, unused routing and LUTs |
| `verification/fabric-2x2-loader.sh` (#229; `--netlist` since #234 replays the same nine runs on a routed loader netlist) | `rtl/fabric-2x2/cfg_loader.v`, mapped onto `sg13g2_stdcell` by `klt synthesize`, takes the unmodified `cross_tile.bin` one word per strobe and holds all 632 configuration bits equal to `cross_tile.cfg`; the fabric it configures passes the same 96 checks. `perturbed.bin` loads to 1 bit off and fails 32; a swap of two frame payloads loads to 10 bits off and fails 48; each mutant's held bits equal the assembler's own decode of its stream; four malformed streams are refused with the fault named. The loader's mapped cell area is recorded beside the four-tile baseline | timing, the loader's layout, the FF path, unused routing and LUTs |
| `verification/tile-cfgmem.sh` (#239) | `rtl/experimental/logic_tile_cfg_{latch,ff}.v` — the stamped `logic_tile_routed` wrapped with its 158 configuration bits held inside the tile behind the FABulous frame interface — take frame transactions (ones, walking one and zero on every frame, unused frames 5..19 strobed, writes that must leave the other frames alone, each variant's storage rule, 2000 random writes, the committed `top_io` and `top_reg` streams) and hold all 158 bits equal to a model read from `verification/bitstream-2x2/logic4_configmem.map`, the frame pass-throughs equal their inputs, and the tile logic under the held bits equals the stamped tile's under the model; at the RTL, on both `klt synthesize` netlists with the PDK cell models and, with `--netlist`, on the routed latch tile. Two broken stores (every latch on one frame's strobe; every register ungated) fail. The mapped cell area of each tile is split into storage and tile logic beside the base tile (mapped as a control) and the loader per tile | timing, the layout (that is `layout/tile-cfgmem/`), any fabric |

`verification/test-fixtures-regenerate-fail.sh` is the committed regression
test for the fixture-stage FAIL path (issue #153): driving
`fixtures-regenerate.sh` with stubbed tools and the real `cmp`, a byte
mismatch on either design must exit nonzero without that design's
`byte-identical` line, and the matching case must still print it for both.

`verification/test-toolchain-pins.sh` is the committed regression test for
the Icarus Verilog / FABulous / nextpnr-generic pin gate that `run.sh`,
`blinky.sh` and `fabric-2x2-bitstream.sh` share through
`common/flow/toolchain-pins.sh` (issues #169, #180): with stubbed tools in a
temp tree, each entry point must accept the pinned iverilog banner and reach
its next stage, and exit 1 at the gate on an iverilog banner naming another
release, a patch release or no version, and (for `run.sh` and `blinky.sh`,
which enforce them) on a FABulous release candidate, a dirty nextpnr version
and a banner carrying the pin without its version field; with the iverilog pin
deleted every entry point stops on the helper's missing-pin line; `env.txt`
must record the banners the bench runner checked.

`verification/test-record-guard.sh` is the committed regression test for
`record-guard.sh`, which `fabric-2x2-gatelevel.sh` and `fabric-2x2-loader.sh`
share: one run per worktree holds the fixed scratch directories (a second one
declines before touching them), and a record is staged beside its destination
and renamed into place, so of two runs naming one `--out` only one publishes.
It also checks that a synthesizing loader bench runs with the layout lock held
and leaves `flow/build/loader/` alone (issue #243).

`verification/test-generator-log-normalize.sh` is the committed regression
test for the FABulous generator-log normalization that
`fabulous-generation.sh` (G1) and `fabric-2x2.sh` (G2) share through
`manifest-mask.sh` (issue #183): with the whole toolchain stubbed in a temp
tree, both drivers must normalize a fixture log — colored lines, tile-name
permutations, duplicates, paths under every masked prefix, the three
tool-probe classes — to the bytes their records document (G1 without the
tool-probe lines, G2 with them), and both must exit 1 on a
`Resolved yosys path:` line: G1 from the raw log, G2 from the normalized one.

**Claim boundary.** Single-LOGIC4 harness; the switch matrix is the sibling's
same-index stand-in, not a verified Wilton-class matrix; no inter-tile routing;
no timing; no area. Sibling gaps G5 and G6 are inherited open. Nothing here
says the fabric is verified. The 2×2 demonstration fabric's bitstream-level
test is `verification/fabric-2x2-bitstream.sh` (G3,
`measurements/g3-fabric-2x2-bitstream/`). On the assembled layout's netlist,
`verification/fabric-2x2-gatelevel.sh` applies the same decoded configuration
directly to the `cfg` buses (`measurements/20261225-fabric-2x2-gatelevel/`),
and `verification/fabric-2x2-loader.sh` loads the same stream through
`cfg_loader`, a loader outside the tiles mapped onto SG13G2 cells
(`measurements/20261228-fabric-2x2-loader/`): functional only, no timing.
With `--netlist` it replays the nine runs on the loader's routed netlist
(issue #234, `measurements/20261228-loader-layout.md`).

Benches `tb_lut_basis`, `tb_route_diag`, `tb_ctrl_route` and `tb_output_route`
run on streams from the vendored generators in `common/flow/`, and
`tb_configmem_equiv` on vectors from `common/flow/configmem_frames.py`
(ADR-0004, which supersedes the ADR-0002 deferral). The four stream benches use
the repository composition (flat cfg port); the sibling's `-DGEN_TILE`
configuration is not exercised. They are in the item-9 evidence inventory.

Sibling `*results*.txt` files are not evidence here; only runs made in this
repo count. Records are in `measurements/`.
