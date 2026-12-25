# Cross-tile configuration test on the assembled 2x2 fabric netlist (issue #219)

**Functional only. No timing:** no SDF or SPEF is annotated, no setup, hold or
path delay is checked, and nothing here supports an Fmax or delay claim.

Command: `verification/fabric-2x2-gatelevel.sh --out measurements/20261225-fabric-2x2-gatelevel`.
Tool versions and the commit are in `env.txt`; input hashes are in
`inputs.sha256`.

## What was simulated

`layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.lvs.v` (sha256
`c7f6521e…`), the reference netlist that `klt lvs` matched against that
record's layout, with the PDK's `sg13g2_stdcell` Verilog models under Icarus.
It is not a netlist extracted from the GDS; the tie to the layout is that LVS
record. The bench is `verification/gatelevel/tb_fabric_gatelevel.v`.

The configuration is G3's decoded `verification/bitstream-2x2/cross_tile.cfg`,
driven directly onto the four `cfg` buses (632 bits). Each of u0..u5 must equal
the parity of the 4-bit stimulus for all 16 vectors: 96 checks, and an unknown
value counts as a failure.

## Results

| Run | Netlist | Configuration | Failures of 96 | Unknown values | Log |
|---|---|---|---|---|---|
| cross-tile | committed | `cross_tile.cfg` | 0 | 0 | `cross_tile.sim.log` |
| negative control: one configuration bit | committed | `perturbed.cfg` | 32 | 0 | `perturbed.sim.log` |
| negative control: cut link | scratch copy, `x2y1_w_out[0]` cut between the tiles (9 X1Y1 loads left undriven) | `cross_tile.cfg` | 48 | 48 | `cut.sim.log` |

The cut control shows that the path under test crosses the X2Y1 to X1Y1
boundary through the netlist's own `x2y1_w_out[0]`.

## Supplied by the bench, not by the netlist

The list is in the bench itself; this is a summary.

- **Three harness loopbacks** (the `CAP_*` ring is not laid out):
  `x2y1_e_out[3]` to `x2y1_w_in[0]`, `x1y1_w_out[3]` to `x1y1_e_in[0]`, and
  `x1y1_n_out[3]` to `x1y1_s_in[0]`.
- **19 forced LUT input pins**, at the output of each one's driving mux cell:
  all four of u0 (the stimulus) and `I[3:1]` of u1..u5 (zero). No inter-tile
  net is forced.
- `clk` is held low, and the other edge inputs are left unknown.

## Not covered

- No FABulous frame stream was loaded on the physical fabric: it has no in-tile
  configuration memory (ADR-0006). Loading a stream through a configuration
  port is covered only on the generated RTL fabric
  (`measurements/g3-fabric-2x2-bitstream/`).
- Timing, the flip-flop path, and any routing or LUT not used by this design.
  Tiles X1Y2 and X2Y2 receive their configuration but the chain uses no LUT in
  them.
