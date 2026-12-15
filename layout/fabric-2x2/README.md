# `layout/fabric-2x2/` — the 2×2 `LOGIC4` fabric layout

Four abutted copies of the committed routed tile on the tile pitch, laid out
where `rtl/fabric-2x2/fabric.csv` puts its `LOGIC4` tiles, then checked with
`klt drc` / `klt lvs` (issue #189, spec row 6's fabric half). No synthesis and
no place-and-route: the tile is the routed GDS and gate-level netlist of a
committed tile record, never re-made here.

| Path | What |
|---|---|
| `assemble.py` | reads the committed tile GDS, places one copy per `LOGIC4` coordinate under a new top cell `fabric_2x2`, derives the fabric's LVS reference from the fabric and tile descriptions, and checks the placed stream (`--check` re-checks an existing stream, `--self-test` runs the negative cases) |
| `requests/` | `klt` request documents for `drc`, `extract`, `lvs` and the per-copy control (`tile-extract`, `tile-lvs`); `__PLACEHOLDERS__` are filled in by the runner |
| `run.sh` | assemble → DRC → extract → LVS → per-copy control → `array-check` → `--check` passes → `summary.json` |
| `records/<UTC date>-<short HEAD>/` | one envelope per step plus `<step>.rc`, the assembled `fabric_2x2.gds`, the derived `fabric_2x2.lvs.v`, `assemble.json` and `summary.json`; append-only, never overwritten |

Interpretation of the record lives in
[`measurements/20261215-fabric-2x2-layout.md`](../../measurements/20261215-fabric-2x2-layout.md).

## Assembly

`assemble.py` runs under the pinned KLayout engine alone (no PDK, no `klt`).
The pitch is the tile's own bounding box (102.315 µm square for
`20261030-09fa1bd`); the FABulous grid's y grows southward, so `X1Y1` is the
north-west copy and `X1Y2` the copy below it. The `CAP_*` ring is harness-only
(spec row 4) and is not laid out: a track that leaves the `LOGIC4` core becomes
a top-level port of the fabric.

Only names are rewritten on the copies. Every pin label and DEF net-name
property is prefixed with the fabric coordinate (`x1y1_cfg[0]`,
`x1y1_u_sm/_061_`) so the four copies do not collide as flat-extraction net
names; shapes, instances and instance properties are untouched, and the check
re-proves it with a geometry digest of each copy against the committed tile.
The stream is written without GDS timestamps, so a re-assembly reproduces it
byte for byte.

The reference `fabric_2x2.lvs.v` is flat: the committed gate-level tile
inlined once per coordinate, its cells and internal nets prefixed, wired
across the shared edges the way the FABulous fabric does — a wire
`DIR,BEG,dx,dy,END,n` in `LOGIC4.csv` has `BEG` at (x,y) drive `END` at
(x+dx,y+dy), and the tile RTL maps `<dir>_out[t]` to `<dir>1BEG<t>` and
`<dir>_in[t]` to `<dir>1END<t>`. It is flat because `klt lvs`'s
`options.flatten_reference` flattens the library-cell stubs of a
`gate-level-verilog` reference together with the design's own modules, leaving
no cell instances to pair with the layout's abstracted cells
(klayout-tools#9935).

## The check

`assemble.py` checks the stream it actually wrote: every copy sits at its
grid origin on the pitch square, every copy digests to the committed tile, and
every track pin on a shared edge joins exactly one facing pin, square to it.
`--self-test` displaces one copy by 1 µm, another by 1 database unit and
rotates a third; the check rejects each. `klt array-check --translate <pitch>`
is klt's own geometric verdict on the same stream.

The check also lists what joins across each shared edge, pin by pin, and sorts
every join into a `fabric_link` (one the fabric description asks for), a
`track` join the description does not ask for, or `other` (a configuration or
clock port meeting a neighbour). Those counts describe the tile's abutment
interface, not the assembly: `klt lvs` grades them.

## Running it

Against the pinned toolchain, from the repo root (the engine gate refuses any
other KLayout before PDK discovery or any record write):

```bash
KLT="uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.9.0 --with klayout==0.30.12 klt" \
  layout/fabric-2x2/run.sh
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py --self-test \
  --tile-gds layout/records/20261030-09fa1bd/logic_tile_routed.gds \
  --tile-verilog layout/records/20261030-09fa1bd/logic_tile_routed.routed.v \
  --fabric-csv rtl/fabric-2x2/fabric.csv \
  --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv
```

`KLT_PY` overrides the assembler's Python (default `uvx --from
klayout==<pin> python`); both it and `KLT` must resolve the pinned engine.
`--tile-record DIR` names the tile record to copy from. Scratch output goes to
the gitignored `flow/build/fabric-2x2/`. To re-check a committed record
without re-running klt:

```bash
uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py \
  --check layout/fabric-2x2/records/20261215-0ef7e56/fabric_2x2.gds \
  --tile-gds layout/records/20261030-09fa1bd/logic_tile_routed.gds \
  --tile-verilog layout/records/20261030-09fa1bd/logic_tile_routed.routed.v \
  --fabric-csv rtl/fabric-2x2/fabric.csv \
  --tile-csv rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv
```
