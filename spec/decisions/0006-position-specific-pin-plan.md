# ADR-0006: The 2×2 fabric uses a position-specific tile pin plan, and each tile brings its supplies to its shared die edges

- **Status**: Proposed — takes effect on merge. Amended 2026-12-24 (issue
  #190): decisions 3 and 4 now read as the tool allows; the pin plan (1, 2, 5)
  is unchanged.
- **Date**: 2026-12-16 (amended 2026-12-24)
- **Decided by**: `/fleet:decide` round `20261215-r43`, `r43-d09` (option
  `position-pin-plan`, auto-selected under `--yolo`, confidence 65 %, recorded
  on #190); implemented by Builder (issue #190)
- **Related**: #190, #189, #14, [`spec/target-spec.md`](../target-spec.md)
  rows 2–4 and 6, [`measurements/20261215-fabric-2x2-layout.md`](../../measurements/20261215-fabric-2x2-layout.md),
  [`measurements/20261216-fabric-abutment.md`](../../measurements/20261216-fabric-abutment.md),
  [`layout/pin-plan.py`](../../layout/pin-plan.py),
  [`measurements/20261224-tile-supplies-to-die-edge.md`](../../measurements/20261224-tile-supplies-to-die-edge.md),
  klayout-tools#9946

## Context

The 2×2 `LOGIC4` demonstration fabric is four abutted copies of the routed tile
on the tile pitch. Record `20261215-0ef7e56` (#189) showed that the abutment
does not implement the fabric and cannot with identical copies:

- **The tracks were crossed.** Issue #14 put every `_<dir>_` pin on the `<dir>`
  edge and faced `n_out` with `s_in`, `e_out` with `w_in`. The fabric
  description — and the stamped `logic_tile_routed.v`, whose `n_in` is `N1END`
  and `n_out` is `N1BEG` — wires `N1BEG` of a tile to the `N1END` of the tile
  *north* of it and `W1BEG` to the `W1END` of the tile *west* of it. Abutment
  made 0 of the fabric's 32 inter-tile links and 32 the fabric does not have.
- **`clk` and `cfg[*]` shorted across every shared edge.** 158 configuration
  bits and a clock are raw top-level ports of the routed tile; two identical
  copies on either side of a shared edge put 52 configuration bits of one on
  the same 0.84 µm grid as 52 of its neighbour, and the clock of one on a
  configuration bit of the other. 106 shorts a DRC cannot see.
- **Each copy was its own power island.** No supply shape reached the tile
  boundary.

The decision on #190 asked which clock and configuration interface the row 6
2×2 layout should use. The two options were a position-specific pin plan, which
keeps the routed tile logic and its exposed `cfg` interface intact, and an
in-tile configuration memory on the FABulous `FrameData`/`FrameStrobe` chain,
which keeps one reusable tile interface but changes the hardware and both the
tile and the fabric LVS references. The pin plan was selected.

## Decision

1. **Same-letter facing pairs.** A tile's `<dir>_out[t]` sits on the `<dir>`
   edge and the `<dir>_in[t]` it drives sits on the opposite edge of the tile
   it drives, so two abutting tiles meet `n_out[t]` with `n_in[t]`,
   `s_out[t]` with `s_in[t]`, `e_out[t]` with `e_in[t]` and `w_out[t]` with
   `w_in[t]` at one coordinate. Every tile therefore carries on each edge one
   `_out` group of that edge's letter and one `_in` group of the opposite
   letter — 4 + 4 track pins per edge, as the inherited routing architecture
   asks — and the track groups occupy the same slots in every position variant,
   so any two abutting tiles meet track to track. This replaces the facing
   pairs of #14 (`n_out`/`s_in`, `e_out`/`w_in`); the stamped RTL does not
   change.
2. **`clk` and `cfg[*]` only on exterior edges.** Each tile is laid out for one
   LOGIC4 coordinate of the 2×2 grid and carries its clock and 158
   configuration bits on the two edges that face out of the fabric from that
   corner: 80 configuration bits on the horizontal exterior edge, 78 and `clk`
   on the vertical one. No configuration or clock port can touch a neighbour's
   port, because none is on a shared edge. The tile is thereby
   position-specific: **four physical variants, one per coordinate**
   (`X1Y1`, `X2Y1`, `X1Y2`, `X2Y2`), all of one die, one core and one slot
   grid. `layout/pin-plan.py` is the one statement of the plan and the source
   of the four `layout/requests/positions/<pos>/place-and-route.json`.
3. **Each tile brings VDD and VSS to its shared die edges; the fabric adds
   nothing.** The tile PDN is the documented `sg13g2` recipe written as
   explicit straps in `layout/pin-plan.py`, with `extend_to_boundary` on the
   TopMetal1 and TopMetal2 straps, so they are drawn to the die bounds: across
   a shared edge a strap meets the facing strap of the same supply net of the
   neighbour, on the same layer at the same coordinate, and each supply is one
   connected net over the four tiles by the abutment alone. `fabric_2x2`
   carries no geometry, and every tile copy enters the fabric byte for byte as
   its record committed it. *(Until 2026-12-24 the straps stopped at the core
   edge and `layout/fabric-2x2/assemble.py` stitched them across each shared
   edge in `fabric_2x2`; record `layout/fabric-2x2/records/20261216-55d0c0d`
   keeps that assembly.)*
4. **Reaching the die boundary is a tool capability, not a spec change.** `klt
   place-and-route` 0.9.0 exposed no `add_pdn_stripe -extend_to_boundary`, so
   a request could not make the PDN reach the die boundary
   (klayout-tools#9946); the fabric-level stitch was the workaround. Upstream
   added `power.straps[].extend_to_boundary` (klayout-tools#9948), released in
   klt v0.10.9, the pin these records are made with. A zero core margin on the
   shared edges was never an option: the IO pins need that margin.
5. **Scope stays where the spec put it.** One logic tile type, 2×2 to 4×4, 4
   tracks per edge, Metal1–Metal5 for signal and TopMetal1/TopMetal2 for
   power (the straps are on those two layers and nowhere else). No tile is
   shrunk and no routing is narrowed: each variant's die is the measured
   102.315 × 102.315 µm, 10 468.4 µm², of every record since #9.

## Consequences

- Spec row 6's fabric half becomes checkable: `layout/fabric-2x2/run.sh` on
  the position-specific records reads DRC `clean` and LVS `match`, with all 32
  fabric links joined by the abutment, no other join across a shared edge, and
  `VDD` and `VSS` one connected net each over the four tiles
  ([`measurements/20261216-fabric-abutment.md`](../../measurements/20261216-fabric-abutment.md)
  with the stitch, [`measurements/20261224-tile-supplies-to-die-edge.md`](../../measurements/20261224-tile-supplies-to-die-edge.md)
  with the straps reaching the die edges).
- The tile PDN is part of the pin plan: `layout/pin-plan.py` writes the
  explicit `sg13g2` strap recipe with `extend_to_boundary` into the four
  requests, and it needs klt v0.10.9 or later. The assembler's `--check-tiles`
  verifies in the four standalone tile streams that each supply reaches each
  shared die edge and that facing tiles agree in layer and position, before the
  fabric check re-derives the same from the assembled stream. The fabric top
  carrying any geometry is a finding.
- The tile is no longer one layout used four times. `layout/run.sh` takes the
  position (`--position x1y1|x1y2|x2y1|x2y2`, `--all` for the four under one
  record id) and writes `layout/records/<id>/<pos>/`; a record id holds four
  complete tile records, each DRC/LVS/ERC/STA in its own right. The fabric
  runner takes such a record. A fabric above 2×2 needs variants for interior
  and edge positions as well as corners; that is a question for the "fabric
  above 2×2" item, not this record.
- The fabric is no longer a regular array of one cell: `klt array-check
  --translate <pitch>`, which `20261215-0ef7e56` recorded as `clean`, no
  longer applies and is no longer run. What replaces it is the assembler's own
  check of every copy against its position's committed tile and the pitch
  square.
- The configuration interface is unchanged at the tile's boundary: `cfg[157:0]`
  and `clk` are still 159 top-level ports per tile, 636 across the fabric plus
  the 64 track bits that leave the core. Nothing here is a configuration
  memory; loading a bitstream into the physical fabric still has no path other
  than driving those ports.

## Rejected for now

**In-tile configuration memory with the FABulous frame chain.** It would keep
one reusable tile interface and remove the position-specific variants, at the
cost of new hardware in the tile (frame registers, a strobe chain), a new tile
RTL and netlist, and new tile and fabric LVS references. That is the wider
change the decision declined for row 6. It stays open as the natural next step
once the fabric's physical abutment is verified, and it would supersede
decision 2 of this record; decisions 1, 3, 4 and 5 would survive it.
