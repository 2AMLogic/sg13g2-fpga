# `layout/fabric-2x2/` — the 2×2 `LOGIC4` fabric layout

The four position-specific tiles of the routed tile on the tile pitch, laid
out where `rtl/fabric-2x2/fabric.csv` puts its `LOGIC4` tiles, each tile
bringing VDD and VSS to its shared die edges so that the abutment joins them
with no stitch, then checked with `klt drc` / `klt lvs` (issue #189; the
abutment interface is ADR-0006, issue #190, spec row 6's fabric half). No
synthesis and no place-and-route: each tile is the routed GDS and gate-level
netlist of its committed tile record, never re-made here.

| Path | What |
|---|---|
| `assemble.py` | reads the four committed tile records, places each tile at its `LOGIC4` coordinate under a new top cell `fabric_2x2` that carries no geometry, derives the fabric's LVS reference from the fabric and tile descriptions, and checks the placed stream (`--check-tiles` verifies the four standalone tiles, `--check` re-checks an existing stream, `--self-test` runs the negative cases) |
| `requests/` | `klt` request documents for `drc`, `extract`, `lvs` and the per-copy control (`tile-extract`, `tile-lvs`), and the `klt erc` spec (`erc-spec.json`); `__PLACEHOLDERS__` are filled in by the runner |
| `run.sh` | check-tiles → assemble → DRC → extract → LVS → ERC → per-copy control → `--check` passes → `summary.json` |
| `erc-links.jq` | reduces the fabric `erc.json` to the gate count, worst ratio, per-supply result and per-inter-tile-link antenna coverage (`erc-links.json` in the record) |
| `erc-negative-control.py` | writes a scratch copy of the stream with VDD strap crossings cut, which ERC must report |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc`, the assembled `fabric_2x2.gds`, the derived `fabric_2x2.lvs.v`, the extracted netlists the LVS steps compared, `tiles.json`, `assemble.json` and `summary.json`; append-only, never overwritten |

Interpretation of the records lives in
[`measurements/20261215-fabric-2x2-layout.md`](../../measurements/20261215-fabric-2x2-layout.md)
(the crossed tile, LVS `mismatch`) and
[`measurements/20261216-fabric-abutment.md`](../../measurements/20261216-fabric-abutment.md)
(the position-specific tiles with the fabric-level supply stitch, DRC `clean`,
LVS `match`) and
[`measurements/20261224-tile-supplies-to-die-edge.md`](../../measurements/20261224-tile-supplies-to-die-edge.md)
(the tiles' own straps reaching the die edges on klt v0.10.9, no stitch, DRC
`clean`, LVS `match`).

## Assembly

`assemble.py` runs under the pinned KLayout engine alone (no PDK, no `klt`).
The pitch is the tile's own bounding box (102.315 µm square, the same in all
four positions); the FABulous grid's y grows southward, so `X1Y1` is the
north-west copy and `X1Y2` the copy below it. The `CAP_*` ring is harness-only
(spec row 4) and is not laid out: a track that leaves the `LOGIC4` core becomes
a top-level port of the fabric.

The tiles are position-specific ([`layout/pin-plan.py`](../pin-plan.py),
ADR-0006): a corner tile carries `clk` and `cfg[*]` only on the two edges that
face out of the fabric, and every tile carries on each edge one `_out` group of
that edge's letter and one `_in` group of the opposite letter at the same
slots, so two abutting tiles meet `n_out[t]` with `n_in[t]` and so on, and no
configuration or clock port can touch a neighbour's. Each tile enters the
fabric exactly as its record committed it. Only names are rewritten: every pin
label and DEF net-name property is prefixed with the fabric coordinate
(`x1y1_cfg[0]`, `x1y1_u_sm/_061_`) so the four copies do not collide as
flat-extraction net names; shapes, instances and instance properties are
untouched. The check compares each copy's full cell hierarchy with its
committed tile after applying the coordinate prefix to the source annotations.
This includes the shapes and instances inside shared standard cells and vias.
The stream is written without GDS timestamps, so a re-assembly reproduces it
byte for byte.

The reference `fabric_2x2.lvs.v` is flat: each position's committed gate-level
tile inlined once at its coordinate, its cells and internal nets prefixed,
wired across the shared edges the way the FABulous fabric does — a wire
`DIR,BEG,dx,dy,END,n` in `LOGIC4.csv` has `BEG` at (x,y) drive `END` at
(x+dx,y+dy), and the tile RTL maps `<dir>_out[t]` to `<dir>1BEG<t>` and
`<dir>_in[t]` to `<dir>1END<t>`. It is flat because `klt lvs`'s
`options.flatten_reference` flattens the library-cell stubs of a
`gate-level-verilog` reference together with the design's own modules, leaving
no cell instances to pair with the layout's abstracted cells
(klayout-tools#9935).

## Supplies

Each tile brings its own supplies to the die boundary: its TopMetal1 and
TopMetal2 straps are drawn to the die bounds by the tile flow
(`layout/pin-plan.py`, `power.straps[].extend_to_boundary`, klt v0.10.9;
klayout-tools#9946), and the PDN is the same in all four positions. Across a
shared edge a strap therefore meets the facing strap of the same supply net at
the same coordinate and on the same layer — one VDD and two VSS TopMetal2
straps across each vertical shared edge, one VDD and two VSS TopMetal1 straps
across each horizontal one — and the abutment alone makes each supply one
connected net over the four tiles. Nothing is stitched: `fabric_2x2` carries
no geometry, and any shape found in it is a finding. (Until klt could do this
the assembler stitched the straps in `fabric_2x2`; the
`20261216-55d0c0d` records keep that assembly.)

## The check

`--check-tiles` reads the four standalone tile streams before anything is
assembled: in each, VDD and VSS reach every die edge the tile shares with a
neighbour, on a power layer; VDD and VSS do not touch; and facing tiles list
the same straps for a shared edge, in layer and in position. `tiles.json` in
the record lists them.

`assemble.py` then verifies that the assembled stream uses the committed
tiles' database unit. It checks each copy's hierarchy, pin labels, grid origin
and pitch square. It verifies that all 32 inter-tile links meet square to the
shared edge and flags any additional connection or any configuration or clock
port on that edge. Across every shared edge, each supply's straps from the
two sides must pair up, same layer and same span, and the verified within-tile
supply nets (tile LVS) and these contacts must form one group per supply
across all four tiles. VDD and VSS never touch on a power layer, and the
fabric top carries no geometry on any layer. A unit or tile-hierarchy mismatch
leaves connectivity unchecked. `--self-test` checks displaced, rotated and
swapped tiles, a tile whose supply straps stop short of a shared edge, a
VSS shape laid over a VDD strap, a signal bridge, a supply strap and a
VDD-to-VSS via added at the fabric top, removal of the shared TopVia2 cut, and
a stream written with twice the tile database unit.

`klt array-check --translate <pitch>`, which the first record ran on identical
copies, is no longer run: position-specific tiles are not a regular array of
one cell, and the per-copy check against the committed tile and the pitch
square is what the fabric can attest.

## ERC

The tile's ERC spec (`layout/requests/erc-spec.json`) does not apply unchanged:
every supply label of a fabric copy is coordinate-prefixed. `requests/erc-spec.json`
has the tile's stackup, vias and tie, the eight prefixed supply names (the other
three of each supply `same_net_as` the `x1y1_` one, so a split supply is
`erc.expected_short_missing`, while each name's `matched_islands` stays 1), the
`psub` tie on `x1y1_VSS`, and `label_layer` on Metal1–Metal3 and TopMetal1 so
that gate nets carry their port names. The antenna limits are the built-in
`ihp-sg13g2` table. A link counts as covered only if a graded gate's net
carries both of its port names. The four tiles form a ring, so one strap cut
does not split a supply; both crossings of a seam do:

```bash
uvx --from klayout==0.30.12 python layout/fabric-2x2/erc-negative-control.py \
  layout/fabric-2x2/records/<id>/fabric_2x2.gds /tmp/fabric-cut.gds
$KLT_PINNED erc /tmp/fabric-cut.gds layout/fabric-2x2/requests/erc-spec.json \
  --top fabric_2x2 --deck sg13g2 --pdk ihp-sg13g2   # exit 3
```

(`$KLT_PINNED` is the `klt` command below, with `PDK_ROOT` set.) Results:
[`measurements/20261225-fabric-2x2-erc.md`](../../measurements/20261225-fabric-2x2-erc.md).

## Running it

Against the pinned toolchain, from the repo root (the engine gate refuses any
other KLayout before PDK discovery or any record write):

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" \
  layout/fabric-2x2/run.sh
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py --self-test \
  --tile-record x1y1=layout/records/20261224-83b43eb/x1y1 \
  --tile-record x1y2=layout/records/20261224-83b43eb/x1y2 \
  --tile-record x2y1=layout/records/20261224-83b43eb/x2y1 \
  --tile-record x2y2=layout/records/20261224-83b43eb/x2y2 \
  --fabric-csv rtl/fabric-2x2/fabric.csv \
  --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv
```

`run.sh` exits non-zero when any step, consistency check (a check skipped for a
missing envelope counts) or the summary writer fails; `summary.json` records
skipped checks as `"skipped"`. `check-run-status.sh` (same `KLT`) is the
regression: the repo-relative `--tile-record` above must give four `match`
controls, and an injected per-tile LVS failure must exit non-zero with a
parseable summary.

`--tile-record DIR` names the tile record: a `layout/records/<id>/` written by
`layout/run.sh --all`, with one subdirectory per `LOGIC4` coordinate each
holding `logic_tile_routed.gds` and `logic_tile_routed.routed.v`. `KLT_PY`
overrides the assembler's Python (default `uvx --from klayout==<pin> python`);
both it and `KLT` must resolve the pinned engine. `KLT` is probed first,
through the gate `flow/klt-flow.sh` uses (`flow/klt-engine-gate.sh`): a failing
`KLT` probe stops the run, with the probe's own stderr, before `KLT_PY` is
invoked; the `KLT_PY` check follows it, ahead of PDK discovery and any record
write. Scratch output goes to the
gitignored contents of `flow/build/fabric-2x2/`; the record's copies of the
assembled stream and of every netlist an envelope names are what `klt drc`,
`extract` and `lvs` read and what `--check` re-hashes (klt names no path for
an input under a directory git excludes). To re-check a committed record without
re-running klt, use `--check`. Add `--out-dir` to save `check.json` with the
geometric verdict and the input hashes. Generator-only metadata such as the
emitted reference is null in this report.

```bash
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py \
  --tile-record x1y1=layout/records/20261224-83b43eb/x1y1 \
  --tile-record x1y2=layout/records/20261224-83b43eb/x1y2 \
  --tile-record x2y1=layout/records/20261224-83b43eb/x2y1 \
  --tile-record x2y2=layout/records/20261224-83b43eb/x2y2 \
  --check layout/fabric-2x2/records/20261224-d445c14/fabric_2x2.gds \
  --fabric-csv rtl/fabric-2x2/fabric.csv \
  --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv
```

## Workload power

`power/run.py` replays the G3 cross-tile design on the recorded fabric netlist,
turns the simulated toggles into `klt sta` per-pin activity and reports power
beside the engine-default figure. `--check` verifies a committed record with
Python alone. See `measurements/20261231-fabric-2x2-power.md`.
