# Configured 2×2 fabric timing at 20 ns · 2026-12-28

The six-LUT G3 chain reaches its final output in **14.819072 ns** at the slow corner, leaving **+5.180928 ns** of setup slack. This includes all three active tile crossings and assumes ideal connections around the missing CAP ring. The 20 ns period is the tile implementation budget. The fabric clock rate remains unratified.

| SG13G2 Liberty corner | Setup slack to final stage u5 (ns) | Hold slack to u5 (ns) | Worst hold across all six observations, at u0 (ns) |
|---|---:|---:|---:|
| slow_1p08V_125C | +5.180928 | +12.011114 | +0.375620 |
| typ_1p20V_25C | +10.682458 | +7.466779 | +0.237481 |
| fast_1p32V_m40C | +13.908613 | +4.837734 | +0.159946 |

The worst setup launches at stimulus0 and visits X2Y1 → X2Y2 → X2Y1 → X1Y1 at every corner. The earliest arrival launches at stimulus2. The harness drives four LUT inputs and observes six combinational outputs. Setup and hold here are OpenSTA output checks against a virtual clock, with 0 ns input and output delays. The physical FF clocks are held low as in the [gate-level replay](20261225-fabric-2x2-gatelevel/README.md).

## Paths on the physical core

For these checks the three CAP loopbacks are open at the actual fabric ports. Launch points are the stimulus, each returning edge input, each active BEL output, and the X2Y2 turnaround. Capture points are the BEL outputs, the turnaround, and the three outgoing edge ports. Each launch is checked to every reachable capture, with its own 20 ns setup and 0 ns hold budget. Internal launches retain the calculated driver slew. The table takes the least slack for each check over paths wholly within a tile or crossing exactly one physical boundary. The reports also keep paths crossing multiple boundaries.

| Class · tile sequence | Check | Startpoint → endpoint | Slow (ns) | Typical (ns) | Fast (ns) |
|---|---|---|---:|---:|---:|
| Internal · X1Y1 | Setup | `x1y1_e_in[0]` → `x1y1_n_out[3]` | 18.127839 | 18.819929 | 19.230896 |
| Internal · X2Y1 | Hold | stimulus2 → u0 | 0.375620 | 0.237481 | 0.159946 |
| West · X2Y1 → X1Y1 | Setup | u2 → `x1y1_w_out[3]` | 16.784620 | 17.985620 | 18.680904 |
| West · X2Y1 → X1Y1 | Hold | u2 → u3 | 2.403141 | 1.490547 | 0.968563 |
| North · X2Y2 → X2Y1 | Setup | turn → u2 | 18.470820 | 19.055685 | 19.384473 |
| North · X2Y2 → X2Y1 | Hold | turn → u2 | 1.287795 | 0.802481 | 0.513937 |
| South · X2Y1 → X2Y2 | Setup | `x2y1_w_in[0]` → turn | 16.410116 | 17.724993 | 18.509622 |
| South · X2Y1 → X2Y2 | Hold | u1 → turn | 1.708312 | 1.053905 | 0.691707 |

The east class is empty for both checks. The G3 route selects only `x2y1_s_out[0]`, `x2y2_n_out[0]` and `x2y1_w_out[0]` across the core. The eastward hop from u0 exits at X2Y1's **outer** edge. X2Y2 turns the southbound track back north through its switch matrix. Timing to and from its north driver separates the two crossings even though u1 and u2 are both in X2Y1. The runner verifies each crossing against the net at both expanded path pins. [G3 wiring](../verification/bitstream-2x2/cross_tile.wiring) · [FASM selections](../verification/bitstream-2x2/cross_tile.fasm)

| Observation | Physical pin | Observation | Physical pin |
|---|---|---|---|
| u0 | `x2y1_g_slice_2__u_slice__14_/X` | u3 | `x1y1_g_slice_1__u_slice__14_/X` |
| u1 | `x2y1_g_slice_0__u_slice__14_/X` | u4 | `x1y1_g_slice_0__u_slice__14_/X` |
| u2 | `x2y1_g_slice_3__u_slice__14_/X` | u5 | `x1y1_g_slice_3__u_slice__14_/X` |
| turn | `x2y2_u_sm__229_/Y` | | |

The per-corner reports identify actual pins, tile sequences, traversed nets and slack for every populated launch/capture pair. Rows marked `joined` include the three ideal loopbacks. [Slow report](20261228-fabric-2x2-timing/slow_1p08V_125C.tsv) · [Typical report](20261228-fabric-2x2-timing/typ_1p20V_25C.tsv) · [Fast report](20261228-fabric-2x2-timing/fast_1p32V_m40C.tsv)

## Geometry, configuration and coverage

The assembly record identifies each position's GDS by hash and verifies the 32 abutments. Each tile's committed `extract-parasitics.json` contains the nominal extracted R, ground C and overlap coupling for that exact GDS. These records supply both halves of each link without a routed DEF or another routing run. OpenSTA links the assembly's committed LVS reference and supplies the real terminal names for SPEF. The pinned klt STA request accepts SPEF only in DEF mode. [Assembly and verified joins](../layout/fabric-2x2/records/20261224-d445c14/assemble.json) · [Tile extraction records](../layout/records/20261224-83b43eb) · [klt v0.10.9 STA request](https://github.com/2AMLogic/klayout-tools/blob/v0.10.9/docs/cli/sta.md)

Each tile contributes its recorded lumped R in series with its C to ground. The pin connections to the common net node and the physical seam have zero added resistance. Each side of an abutment retains its own RC branch. The load uses the tile's ground C plus the extracted overlap C to quiet neighbours at unity factor. The model resolves loading and slew at the cells. It has no distributed pin-to-pin wire resistance, extra inter-tile fringe extraction or extracted external CAP-ring delay.

At **each** corner the core has extracted wires on **1,420/1,420** eligible signal nets (100%). Each tile contributes 363 signal nets, and 32 pairs meet at the seams. VDD and VSS are excluded. Joining the three ideal jumpers yields **1,417/1,417**. Eligibility requires at least two linked terminals. OpenSTA reports zero partially annotated drivers. Its four unannotated drivers are the detached switch outputs replaced by the four stimulus sources. The joined run also has three unused input ports whose loads now connect to the outgoing nets. [Counts and SPEF hashes](20261228-fabric-2x2-timing/coverage.tsv)

All 632 `cross_tile.cfg` bits are case-constrained in bench order. The runner reads the 19 forced pins from the harness, including the 15 fixed at zero. A first OpenSTA pass propagates the constants and identifies switch-matrix inputs whose **every** outgoing timing group is case-disabled. A second pass uses per-instance Liberty views that omit just those groups, preserving pin capacitances, Boolean functions and remaining timing tables. This prevents structural feedback from causing automatic cuts on active routes during delay calculation. The same 1,465 input-pin cuts on 532 switch cells apply in all corners. The resulting timing graph has zero structural loop cuts. All four stimulus pins reach all six observations for both checks in the joined run. [Harness](../verification/gatelevel/fabric_2x2_harness.vh) · [Every case-derived cut](20261228-fabric-2x2-timing/case-cuts.tsv)

There are 16 unclocked FFs. In the core run the 16 D pins and 29 unused output ports give 45 unconstrained endpoints. The joined run checks the six BELs and has 48 unconstrained endpoints, comprising the 16 D pins and all 32 physical output ports. Three of those ports carry intermediate harness signals. [Core diagnostics](20261228-fabric-2x2-timing/core-diagnostics.txt) · [Joined diagnostics](20261228-fabric-2x2-timing/joined-diagnostics.txt)

## Isolated-tile check

Replaying the original tile constraints, including the propagated clock and switching cfg inputs, recovers **all 24 archived worst paths** (four tiles × three corners × setup/hold) to within 0.000006 ns with the archive's coupling treatment. The tile SPEF writer emits each coupling pair in its first net's block. The default reader grounds the endpoint in that block. Charging both endpoints with the symmetric quiet-neighbour load used here accounts for the small residuals in the fourth column below.

| X1Y1 corner | Check | Archived slack (ns) | Isolated symmetric minus archive (ns) | Configured internal slack (ns) | Configured minus archive (ns) |
|---|---|---:|---:|---:|---:|
| Slow | Setup | 17.63333 | −0.006285 | 18.127839 | +0.494509 |
| Slow | Hold | 0.05228 | +0.000099 | 0.422676 | +0.370396 |
| Typical | Setup | 18.51511 | −0.003681 | 18.819929 | +0.304819 |
| Typical | Hold | 0.03317 | +0.000055 | 0.259492 | +0.226322 |
| Fast | Setup | 19.03068 | −0.002305 | 19.230896 | +0.200216 |
| Fast | Hold | 0.02489 | +0.000039 | 0.169813 | +0.144923 |

The archived X1Y1 setup path starts at `cfg[132]` and ends at `e_out[2]`. Hold runs from `cfg[99]` to `s_out[2]`. Fixing cfg removes both launches. The worst configured X1Y1 internal hold is u3 → `x1y1_w_out[3]` at every corner. Its setup path appears in the core table above. [All isolated controls and differences](20261228-fabric-2x2-timing/tile-comparison.tsv)

## Boundary load control

At `typ_1p20V_25C` the two halves of `x2y1_w_out[0]` carry 7.721280 fF (driver tile) and 18.624506 fF (receiver tile). Adding a **200 fF grounded capacitor** at their common node reduces u2 → u3 setup slack from **18.277699 to 16.856802 ns**. The arrival difference first appears at the west driver, `x2y1_u_sm__180_/Y`, and increases through the receiving mux as the slower edge propagates. The full path signature, including transition polarity at every pin, matches across runs. [West path trace](20261228-fabric-2x2-timing/load-core-trace.tsv)

In the joined harness, stimulus0 → u0 stays at **19.407011 ns** to 0.000001 ns precision. The paths to u1 and u2 are also stable. Paths to u3, u4 and u5 all traverse the loaded west link and each loses **1.420897 ns** of setup slack. These downstream observations share one delayed prefix. [Matched comparisons](20261228-fabric-2x2-timing/load-joined.tsv) · [Independent and final path traces](20261228-fabric-2x2-timing/load-joined-trace.tsv)

## Reproduce

Use Python 3.10+ and standalone OpenSTA 3.1.0. This run used OpenSTA commit `509913b1398b36eda23caa1f1f380167465dceee`, the STA submodule of the tile flow's OpenROAD `6cb3f2b704`, with CUDD 3.0.0. Point `LIB_DIR` at `ihp-sg13g2/libs.ref/sg13g2_stdcell/lib` from the pinned PDK. The runner checks each Liberty against the corresponding tile STA deck hash. [Toolchain pin](../flow/toolchain.json) · [PDK pin](../flow/pdk.json) · [Input hashes](20261228-fabric-2x2-timing/inputs.sha256) · [Recorded commands and executable](20261228-fabric-2x2-timing/run.txt)

```sh
python3 layout/fabric-2x2/timing/run.py --sta "$STA" --lib-dir "$LIB_DIR" \
    --out flow/build/fabric-timing-replay
```

The destination must be new. The runner publishes the record after the annotation, path, isolated-tile and load checks pass.
