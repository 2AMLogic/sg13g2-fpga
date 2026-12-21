# 2×2 fabric layout: four abutted copies of the routed tile, `klt drc` and `klt lvs` on them (issue #189)

Append-only. Corrections go in a new record, not an edit to this one. Spec row 6's
Target is "DRC and LVS clean on the tile and on the assembled fabric"; this is the
first layout evidence for the fabric half. Compares against
`measurements/20261024-tile-pin-placement.md` (the tile's abutment interface) and
`measurements/g3-fabric-2x2-bitstream/` (the fabric's wiring at the bitstream level).

## Result

**DRC `clean`; LVS `mismatch`.** Four abutted copies of the committed routed tile
form a DRC-clean 2×2 array that is a regular pitch array by `klt array-check`, and
each copy on its own still matches the committed tile netlist. But the abutment
does not implement the FABulous fabric, and it joins ports the fabric keeps apart:

| Verdict | Value |
|---|---|
| Assembly check (placed copies, pitch, digests, facing track pins) | `ok`, 0 findings |
| `klt array-check --translate <pitch>` (x and y, all 27 layers) | `clean` |
| `klt drc` (deck `sg13g2`, curated) | `clean`, 0 violations, 54 rules |
| `klt lvs` against the derived fabric reference | `mismatch`: 617 mismatches (615 errors); 1139 of 1322 layout nets matched |
| `klt lvs` power connectivity | `mismatch`: `VDD` and `VSS` each reach 4 nets |
| Per-copy control: each copy alone vs the committed `logic_tile_routed.routed.v` | `match` × 4 (365 / 363 / 430 nets, as the tile record) |
| `klt {drc,extract,lvs} --check` | all exit 0 |

Spec row 6's fabric half therefore **stays open**: the clean-fabric verdict is not
reached, and the cause is the tile's abutment interface, not the tool.

## Inputs

| Item | Value |
|---|---|
| Tile | `layout/records/20261030-09fa1bd/logic_tile_routed.gds` (sha256 `339931777dce865e…`), `logic_tile_routed.routed.v` (sha256 `ed9cc81c9c2b…`) |
| Fabric description | `rtl/fabric-2x2/fabric.csv` (`LOGIC4` at X1Y1, X2Y1, X1Y2, X2Y2), `rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv` (span-1 wires `N/E/S/W`, 4 each) |
| Tools | klt `0.9.0` (`5dbbad05ff42…`), KLayout `0.30.12` for every step; the assembler ran on the pip `klayout` `0.30.12` (Python 3.14.10) — `flow/toolchain.json` pins, enforced by `layout/fabric-2x2/run.sh` before any record write |
| Run | `layout/fabric-2x2/run.sh`; envelopes in `layout/fabric-2x2/records/20261215-0ef7e56/`; `summary.json` carries the commands, input hashes and every verdict |
| Live verification | klayout-tools#9935 was filed from this run and is open at 2026-12-15 (below); it did not affect any verdict |

## Assembly

- Pitch 102.315 µm (the tile's own bounding box); the fabric is 204.63 × 204.63 µm,
  41 873.6 µm², top cell `fabric_2x2`. The FABulous grid's y grows southward, so
  X1Y1 is the north-west copy and X1Y2 the one below it.
- Each copy's geometry digests to `b5e3dc40d802…` over 6 855 items (its own
  non-text shapes and child instances), the same digest as the committed tile: no
  shape, instance or instance property differs. Only names were rewritten — 193 pin
  labels and 3 093 DEF net-name properties per copy, prefixed with the coordinate
  (`x1y1_cfg[0]`) — so the copies do not collide as flat-extraction names.
- The stream is written without GDS timestamps: a second assembly reproduced
  `fabric_2x2.gds` byte for byte (sha256 `c19306cc2850…`, the hash `drc.json` and
  `extract.json` pin).
- `--self-test`: the check rejects a copy displaced by 1 µm (18 findings), by one
  database unit (18) and one rotated 90° (34), and passes the real assembly.
- The derived reference `fabric_2x2.lvs.v` is the committed gate-level tile inlined
  once per coordinate: 752 cells (4 × 188), 24 ports (668 bits: per tile one `clk`,
  158 `cfg` and the 8 track bits that leave the core), 8 inter-tile wires. Its
  wiring was read back against the generated `Fabric/eFPGA.v` of the G3 run:
  every `Tile_X?Y?_LOGIC4` connection between two `LOGIC4` tiles is one of the 32
  links (`X1Y1.N1END = X1Y2.N1BEG`, `X2Y1.W1END` ← `X3Y1` is a `CAP_E` and stays a
  port, and so on).

## DRC

`clean`, 0 violations, 54 rules checked, under the same deck scope as the tile
record (`Act`…`pSD`, 19 scopes); `rules_skipped` are the same 8 MIM/n-well rules
with no applicable geometry, `unchecked_rules` is `NW.b1`, and
`layers_in_stream_without_rules` are the pin/label/boundary purposes. Abutting the
copies adds no spacing violation. **A clean DRC here says nothing about the shorts
below** — every join across a shared edge is between two labelled pin stubs, and
two same-layer shapes that touch merge, which no spacing rule sees.

## LVS: what the abutment actually connects

The assembly check lists every same-layer join across each of the 4 shared edges,
pin by pin (`assemble.json`, `check.join_detail`). The extraction agrees with it
exactly: 1322 nets, where four separate copies would give 4 × 365 = 1460, so 138
nets were joined across the edges — the 138 joins below.

1. **The tracks are crossed.** None of the fabric's 32 inter-tile links is made
   (`fabric_links_joined: 0`). The tile's pin plan faces `n_out[t]` with `s_in[t]`
   and `e_out[t]` with `w_in[t]` (issue #14: every `_<dir>_` pin on the `<dir>`
   edge), and the abutment duly makes those 32 joins (`track: 32`). But the fabric
   description — and the stamped tile RTL, which maps `n_in` to `N1END` and `n_out`
   to `N1BEG` — wires `N1BEG` of a tile to the `N1END` of the tile **north** of
   it, `W1BEG` to the `W1END` of the tile **west** of it. The route G3 verified at
   the bitstream level, `X2Y1.W1BEG0 → X1Y1.W1END0`, physically lands on `X1Y1`'s
   **east** edge, where `e_in[0]` (`E1END`) sits, not on `w_in[0]`, which faces
   the `CAP_W` ring. For abutment to implement the description, `n_in` would have
   to sit on the south edge, `s_in` on the north, `e_in` on the west and `w_in` on
   the east — then the facing pairs would be `n_out↔n_in`, `e_out↔e_in` and so on,
   the same letter. The G1 stand-in switch matrix is not symmetric under that
   change: it lets `N1BEG` take `S1END` but not `N1END`, so the crossed fabric can
   run a track straight through a tile, which the described fabric cannot, and
   cannot turn a track back, which the described fabric can. The two are not the
   same fabric.
2. **Configuration and clock ports collide.** 106 joins the description does not
   have (`other: 106`). On each vertical shared edge the west copy's east-edge
   `cfg[106..157]` and the east copy's west-edge `cfg[53..105]` share one 0.84 µm
   grid from 30.66 to 73.5 µm, so **52 configuration bits of one tile are shorted
   to 52 of its neighbour** (e.g. `x1y1_cfg[106]`–`x2y1_cfg[99]`), twice. On each
   horizontal shared edge the north copy's `clk` (south edge, x = 39.84 µm) meets
   the south copy's `cfg[52]` (north edge, x = 39.84 µm): **the clock of one tile
   is shorted to a configuration bit of the tile below it**, twice. Issue #14
   foresaw the first part ("`cfg[*]` pins on a neighbour-facing edge have nothing
   to abut with") and left it to the fabric; with identical copies on every edge
   it is not a gap but a short.
3. **The power grid stops at the tile boundary.** `VDD` and `VSS` each reach 4
   nets, 1 543 instances each: every copy is its own power island. The PDN's
   TopMetal2 straps span x = 4.32…97.92 µm of the 102.315 µm pitch and its
   TopMetal1 straps x = 6.62…94.485 µm; no supply shape reaches a shared edge, so
   nothing carries power from one copy to the next.

The LVS report itself: 122 `hints.rejected` (anchored ports whose layout net the
comparer paired elsewhere — 106 of them the `cfg` bits above, 16 the `_in` track
ports of the crossed links), 176 `net.merged` (reference nets collapsed into one
layout net; 104 are `cfg` bits of the west copy on each vertical edge), 78
`net.split`, and 239 `topology` instance-pairing failures downstream of those.
Every copy on its own matches the committed netlist (`tile-x?y?-lvs.json`), so the
mismatch lives on the shared edges and the supply, not inside a copy.

## Claim boundary — what this record does NOT establish

- **No clean fabric LVS.** Row 6's fabric half stays open until the tile is
  re-placed with an abutment interface that implements the description (track
  inputs on the edge facing their driver, configuration and clock ports that do not
  meet a neighbour, a PDN that reaches the boundary) — or until the fabric
  description is changed by a decision record. That is #190. Nothing here edits
  the committed tile, its record or any vendored file.
- **DRC `clean` is the curated deck's scope only** (above), the same scope and
  gaps as the tile record; it is not a foundry sign-off.
- **No timing, no area claim, no functional claim.** The fabric's `cfg` and `clk`
  as per-tile top-level ports is this assembly's convention for a tile whose config
  port is 158 edge pins; the FABulous tile's `FrameData`/`FrameStrobe` chain is not
  in the physical tile, and nothing here changes that.
- **The routed `DEF`, `ERC` and `STA` of the tile are not re-run** for the fabric.

## Friction filed at 2AMLogic/klayout-tools

- #9935 `klt lvs` `options.flatten_reference` flattens the library-cell stubs of a
  `gate-level-verilog` reference together with the design's modules, leaving no
  cell instances to pair with the layout's abstracted cells: a one-instance wrapper
  around the committed tile netlist reports `mismatch` with 0 nets matched where
  the same layout against the flat netlist matches. Worked around here by inlining
  the tile into a flat reference; no verdict depends on the workaround.
