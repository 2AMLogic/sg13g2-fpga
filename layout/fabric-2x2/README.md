# `layout/fabric-2x2/` — the 2×2 `LOGIC4` fabric layout

The four position-specific tiles of the routed tile on the tile pitch, laid
out where `rtl/fabric-2x2/fabric.csv` puts its `LOGIC4` tiles, with their
supplies stitched across the shared edges, then checked with `klt drc` / `klt
lvs` (issue #189; the abutment interface is ADR-0006, issue #190, spec row 6's
fabric half). No synthesis and no place-and-route: each tile is the routed GDS
and gate-level netlist of its committed tile record, never re-made here.

| Path | What |
|---|---|
| `assemble.py` | reads the four committed tile records, places each tile at its `LOGIC4` coordinate under a new top cell `fabric_2x2`, extends the PDN straps across every shared edge, derives the fabric's LVS reference from the fabric and tile descriptions, and checks the placed stream (`--check` re-checks an existing stream, `--self-test` runs the negative cases) |
| `requests/` | `klt` request documents for `drc`, `extract`, `lvs` and the per-copy control (`tile-extract`, `tile-lvs`); `__PLACEHOLDERS__` are filled in by the runner |
| `run.sh` | assemble → DRC → extract → LVS → per-copy control → `--check` passes → `summary.json` |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc`, the assembled `fabric_2x2.gds`, the derived `fabric_2x2.lvs.v`, `assemble.json` and `summary.json`; append-only, never overwritten |

Interpretation of the records lives in
[`measurements/20261215-fabric-2x2-layout.md`](../../measurements/20261215-fabric-2x2-layout.md)
(the crossed tile, LVS `mismatch`) and
[`measurements/20261216-fabric-abutment.md`](../../measurements/20261216-fabric-abutment.md)
(the position-specific tiles, DRC `clean`, LVS `match`).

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

The tile PDN does not reach the tile boundary: `klt place-and-route` gives
pdngen no `-extend_to_boundary` (klayout-tools#9946), so the TopMetal1 and
TopMetal2 straps stop at the core edge and two abutting tiles are each their
own supply island. The assembler stitches them: across every shared edge, a
strap that runs up to the edge gets a same-layer, same-width extension from its
end to the end of the facing strap of the same supply net in the neighbour. The
stitch is fabric wiring — it lives in `fabric_2x2` itself, never in a tile
copy — on TopMetal1 and TopMetal2 only, the layers spec row 2 reserves for
power, and it carries no net of its own; the extraction merges the tiles'
supply nets through it.

## The check

`assemble.py` first verifies that the stream uses the committed tiles' database
unit. It checks each copy's hierarchy, pin labels, grid origin and pitch square.
It verifies that all 32 inter-tile links meet square to the shared edge and
flags any additional connection or any configuration or clock port on that
edge. Each supply must cross every shared edge on a single metal layer along
shapes assigned to that supply. The verified
within-tile supply nets (tile LVS) and these links form one group per supply
across all four tiles. A unit or tile-hierarchy mismatch leaves connectivity
unchecked. The checker detects shorts on either stitch layer and
rejects fabric-top geometry on every other layer, including signal metal and
vias. `--self-test` checks displaced, rotated and swapped tiles, unstitched
supplies, a split VDD grid with and without overlays that duplicate existing
VSS metal, a signal bridge, a VDD-to-VSS via, removal of the shared TopVia2
cut, and a stream written with twice the tile database unit.

`klt array-check --translate <pitch>`, which the first record ran on identical
copies, is no longer run: position-specific tiles are not a regular array of
one cell, and the per-copy check against the committed tile and the pitch
square is what the fabric can attest.

## Running it

Against the pinned toolchain, from the repo root (the engine gate refuses any
other KLayout before PDK discovery or any record write):

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 --with klayout==0.30.12 klt" \
  layout/fabric-2x2/run.sh --tile-record layout/records/20261216-55d0c0d
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py --self-test \
  --tile-record x1y1=layout/records/20261216-55d0c0d/x1y1 \
  --tile-record x1y2=layout/records/20261216-55d0c0d/x1y2 \
  --tile-record x2y1=layout/records/20261216-55d0c0d/x2y1 \
  --tile-record x2y2=layout/records/20261216-55d0c0d/x2y2 \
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
gitignored `flow/build/fabric-2x2/`. To re-check a committed record without
re-running klt, use `--check`. Add `--out-dir` to save `check.json` with the
geometric verdict and the input hashes. Generator-only metadata such as the
stitch list and emitted reference is null in this report.

```bash
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py \
  --tile-record x1y1=layout/records/20261216-55d0c0d/x1y1 \
  --tile-record x1y2=layout/records/20261216-55d0c0d/x1y2 \
  --tile-record x2y1=layout/records/20261216-55d0c0d/x2y1 \
  --tile-record x2y2=layout/records/20261216-55d0c0d/x2y2 \
  --check layout/fabric-2x2/records/20261216-55d0c0d/fabric_2x2.gds \
  --fabric-csv rtl/fabric-2x2/fabric.csv \
  --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv
```
