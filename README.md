# sg13g2-fpga

A small open-bitstream eFPGA tile on
[IHP SG13G2](https://github.com/IHP-GmbH/IHP-Open-PDK), IHP's open-source
130 nm SiGe BiCMOS PDK — one LUT4-class logic tile and a small
demonstration fabric — designed by AI agents driving
[klayout-tools](https://github.com/2AMLogic/klayout-tools), the
[FABulous](https://github.com/FPGA-Research-Manchester/FABulous) fabric
description format, and the open-source cocotb + Icarus, Yosys, nextpnr and
OpenROAD flow.

**Status: the logic tile is placed, routed, DRC/LVS-clean and STA-closed**
at the three 1.2 V core corners (records in
[`layout/records/20261224-83b43eb/`](layout/records/20261224-83b43eb/), laid
out once per abutment position; the signoff manifest cites its `x1y1` tile,
[`layout/records/20261224-83b43eb/x1y1/`](layout/records/20261224-83b43eb/x1y1/),
which also commits the routed GDS; see
[`measurements/`](measurements/)). A derived, script-regenerated area and
cost per LUT4 estimate — measurement arithmetic on the committed record plus
a cited public IHP shuttle price, labelled an estimate — is in
[`measurements/20261119-cost-per-lut.md`](measurements/20261119-cost-per-lut.md).
The 2×2 demonstration fabric is laid out and DRC- and LVS-clean: the tile is
routed once per abutment position ([ADR-0006](spec/decisions/0006-position-specific-pin-plan.md),
[`layout/records/20261224-83b43eb/`](layout/records/20261224-83b43eb/)), so
its tracks meet their neighbours', no clock or configuration port touches a
neighbour's, and each tile's VDD and VSS straps reach its shared die edges, so
the abutment alone joins them
([`measurements/20261224-tile-supplies-to-die-edge.md`](measurements/20261224-tile-supplies-to-die-edge.md),
[`measurements/20261216-fabric-abutment.md`](measurements/20261216-fabric-abutment.md)).
Not every T1 evidence item is met: the committed grade is in
[`manifests/`](manifests/).

**Built agent-native.** Every specification, decision record, testbench, and
line of documentation here is produced by AI agents working from a ratified
spec and an append-only evidence trail — not human-authored work that agents
merely assisted with. Verification is the product: every claim traces to a
recorded result. Where the agents hit friction with the open-source tooling —
most often [klayout-tools](https://github.com/2AMLogic/klayout-tools) — that
friction is filed as a public issue against the tool itself, so the fix
benefits everyone using SG13G2, not just this repo.

## Why this block, on this PDK

This is a **port, not a new design.** [sky130-fpga](https://github.com/2AMLogic/sky130-fpga)
carries the same tile on sky130: a ratified tile spec (4× LUT4, one output
flip-flop per LUT, no carry chain in v1, a FABulous-style switch matrix with
4 general-purpose tracks per edge, a 2×2 to 4×4 single-tile-type
demonstration fabric, an open bitstream), its framework choice, and a
physical-design and timing-characterization path. The architecture is the
constant; **the PDK is the variable.**

SG13G2 is the same 130 nm class as sky130, which makes it a clean
comparison: the architecture and the node are held, and the standard-cell
library, the metal stack and the rule deck change.

- **A different standard-cell library and supply.** The tile is placed and
  routed with the PDK's `sg13g2_stdcell` library on its 1.2 V core devices.
- **A different metal stack.** SG13G2 has five thin metals (Metal1–Metal5)
  plus two thick top metals (TopMetal1, TopMetal2). Which layers the switch
  matrix may use is a spec decision.
- **A young deck.** The klayout-tools SG13G2 DRC/LVS deck is starter-grade.
  A routing-dense digital tile exercises it very differently from the
  analog SG13G2 canaries; finding what it cannot check yet is part of the
  job.
- **Timing is re-earned.** No sky130 timing number transfers. Every timing
  claim here comes from characterized SG13G2 data at its own corners.

## Target specification (ratified — see [`spec/target-spec.md`](spec/target-spec.md), [ADR-0001](spec/decisions/0001-ratify-target-spec.md), issue #2)

The architectural rows come from the ratified `sky130-fpga` tile spec. The
physical and timing rows use SG13G2 evidence. The tile area and aspect ratio
come from four routed tile streams. Rows awaiting measurement specify the
targets and the evidence needed to ratify a figure.

| Parameter | Fallback | Target | Stretch |
|---|---|---|---|
| Logic tile | 4× LUT4 + 1 FF per LUT, no carry (inherited) | same | carry chain as a later tile revision |
| Routing (architecture) | 4 tracks/edge, FABulous-style switch matrix (inherited) | same | — |
| Bitstream | open, documented, FABulous-generated (inherited) | same | — |
| Library, supply, corners | `sg13g2_stdcell`, 1.2 V core, the three 1.2 V core liberty corners | same, plus the 1.5 V-class corners reported as information | — |
| Routing layers | Metal1–Metal5 signal, TopMetal1/TopMetal2 reserved for power | same | TopMetal signal use only by a later decision record |
| Tile area / aspect | abuts in a grid | 102.315 × 102.315 µm die, 10,468.4 µm², 1:1 ([ADR-0007](spec/decisions/0007-measured-tile-area.md)) | — |
| Demonstration fabric | 2×2 tiles | 2×2 to 4×4, single logic tile type | — |
| Timing | setup/hold-clean at a stated period at every claim corner | same, period fixed before measurement; Fmax only if derived from characterized data | SDF-annotated gate-level re-simulation |
| Signoff | DRC clean, LVS gaps attributed to filed deck issues | DRC/LVS clean on the tile and the assembled fabric | — |

Maturity ladder: framework and port plan → tile spec ratified → tile RTL
and fabric description passing bitstream-level tests → tile layout
DRC/LVS-clean → tile timing characterized → demonstration fabric assembled
and re-verified → shuttle seat → measured silicon.
**Current position: tile layout DRC/LVS-clean and tile timing closed at the claim corners (records cited above); the 2×2 demonstration fabric is laid out, DRC-clean and LVS-clean (issues #189, #190).**

## Tool flow

- **Fabric description**: FABulous tile/fabric format, as in `sky130-fpga`.
- **Verification**: cocotb + Icarus, bitstream-level tests on the simulated
  fabric.
- **Synthesis and mapping**: Yosys; nextpnr for mapping user designs onto
  the fabric.
- **Physical design**: OpenROAD place-and-route; layout, DRC, LVS and STA
  through klayout-tools (`klt`).

## Repo layout

```
spec/          ratified spec + decision records + porting plan
rtl/           tile RTL + fabric description (shared material under rtl/common/)
verification/  cocotb bitstream-level testbenches
flow/          pinned toolchain + shared klt flow scripts + smoke-run records
layout/        tile GDS, routed DEF, DRC/LVS reports (klayout-tools driven)
measurements/  recorded results: characterization report + dated run records (append-only)
manifests/     block manifest, T1 attestations and the committed signoff grade
```

## Reproduce

Each step is a single local run; the toolchain pins are in `flow/`.

- **A blinky from RTL to a simulated bitstream, one command**:
  `verification/blinky.sh` maps the one-bit clock divider in
  [`verification/blinky/`](verification/blinky/) with the pinned
  yosys + nextpnr-generic, assembles the FABulous frame stream
  (cross-checked byte-for-byte against FABulous `bit_gen`) and simulates
  it on the single-LOGIC4 harness with Icarus, printing the sampled
  output pad: `blinky q = 0, 1, 0, 1, 0`. Measured on an 8-vCPU Ubuntu
  24.04 x86_64 host: **30 s** from a clean checkout with no
  `flow/build/` (the timer covers the whole command including the
  one-time toolchain fetch, which is network-bound), **1–2 s** once the
  pinned toolchain is under `flow/build/`. Tool versions of that run:
  iverilog 13.0 (v13_0), yosys 0.69+260 and nextpnr-generic
  nextpnr-0.11.1-54-g861c57be (OSS CAD Suite 2026-10-08), FABulous 2.2.0
  — the pins in `flow/toolchain.json`, which the command checks and
  enforces. Host prerequisites: `iverilog`/`vvp` at the pinned version,
  `python3`, `uv`, `curl`. CI runs this same command on every push and
  pull request that touches `rtl/`, `verification/` or
  `flow/toolchain.json`. This example is single-LOGIC4; the multi-tile
  result — a cross-tile design replayed on the 2×2 fabric at the bitstream
  level, with a one-bit perturbation of its stream detected (issue #65) — is
  the G3 record,
  [`measurements/g3-fabric-2x2-bitstream/`](measurements/g3-fabric-2x2-bitstream/README.md),
  reproduced by `verification/fabric-2x2-bitstream.sh`.
- **Bitstream-level functional tests**: `verification/run.sh` (Icarus +
  cocotb; per-bench verdicts, see [verification/README.md](verification/README.md)).
  `verification/cold-start.sh` fetches the pinned toolchain into `flow/build/`
  first and then runs the same benches; CI re-runs it on every push and pull
  request that touches `rtl/`, `verification/` or `flow/toolchain.json`, and
  fails on any FAIL or NOT-RUN.
- **Synthesis, place-and-route, DRC, LVS, ERC and STA** of the tile:
  `layout/run.sh --all`, which lays the tile out once per abutment position of
  the 2×2 fabric and writes an append-only record under
  `layout/records/<id>/<position>/` (see [layout/README.md](layout/README.md)).
- **The 2×2 fabric layout**: `layout/fabric-2x2/run.sh`, the four
  position-specific tiles on the tile pitch, each bringing its supplies to its
  shared die edges, plus
  `klt drc` / `lvs` on them, which writes an append-only record under
  `layout/fabric-2x2/records/<id>/`
  (see [layout/fabric-2x2/README.md](layout/fabric-2x2/README.md)).
- **SDF-annotated gate-level re-simulation** of the routed tile:
  `layout/sdf-verify.sh <record-id>`, on a record made by `layout/run.sh`.
- **The `klt signoff` re-grade** is committed in `manifests/` and re-checked
  by CI on every push and pull request, together with the T1 item-1 and
  item-10 attestations (`manifests/inventories/item-1.json`,
  `manifests/inventories/item-10.json`). To regenerate any of them,
  follow [manifests/README.md](manifests/README.md).

## License

Apache License 2.0 — see [LICENSE](LICENSE).
