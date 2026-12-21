#!/usr/bin/env python3
"""Assemble the 2x2 LOGIC4 fabric layout from the position-specific tile records,
derive its LVS reference netlist, stitch the supplies across the shared edges,
and check the result (issue #189; the abutment interface is ADR-0006, issue #190).

One tile per LOGIC4 coordinate of rtl/fabric-2x2/fabric.csv under one new top
cell `fabric_2x2`. The tiles are position-specific (layout/pin-plan.py): a
corner tile carries its clk and cfg[*] ports only on the two edges that face out
of the fabric, and every tile carries on each edge one `_out` group of that
edge's letter and one `_in` group of the opposite letter, at the same slots in
every position, so two abutting tiles meet track to track and no configuration
or clock port meets a neighbour. The CAP_* ring is harness-only (spec/
target-spec.md row 4) and is not laid out: a track that leaves the LOGIC4 core
becomes a top-level port of the fabric.

Each tile enters the fabric exactly as its record committed it: every pin label
and DEF net-name property is prefixed with the fabric coordinate (`x1y1_cfg[0]`,
`x1y1_u_sm/_061_`) so the four copies do not collide as flat-extraction net
names, and no shape, instance or instance property is touched. The standard
cells under the four tiles are shared: a child cell is copied once and reused
by every tile that instantiates its name. The check compares each written
tile hierarchy with its committed source, including the shared cell definitions.

The tile PDN does not reach the tile boundary: klt place-and-route gives the
pdngen straps of `power.preset: sg13g2` no `-extend_to_boundary`, so they stop
at the core edge and two abutting tiles are each their own supply island (the
20261215-0ef7e56 record; klayout-tools#9946). The assembly therefore stitches
them: across every shared edge, a strap of a tile that runs up to the shared
edge gets a same-layer, same-width extension on TopMetal1 or TopMetal2 (the
layers spec row 2 reserves for power) from its end to the end of the facing
strap of the same supply net in the neighbour. The stitch is fabric-level
wiring: it lives in `fabric_2x2` itself, never in a tile copy, and the check
re-derives the supply connectivity of the written stream from geometry alone.

The reference `fabric_2x2.lvs.v` is flat: each tile's committed gate-level
netlist (logic_tile_routed.routed.v) inlined once at its coordinate with its
cells and internal nets prefixed by the coordinate, wired across the shared
edges the way the FABulous fabric does -- a wire `DIR,BEG,dx,dy,END,n` in
LOGIC4.csv has BEG at (x,y) drive END at (x+dx,y+dy), and the tile RTL maps
<dir>_out[t] to <dir>1BEG<t> and <dir>_in[t] to <dir>1END<t>. It is flat
because `klt lvs`'s `options.flatten_reference` flattens the library-cell stubs
of a gate-level-verilog reference along with the design hierarchy, leaving no
cell instances to match the layout's abstracted cells (klayout-tools#9935).

The check exercises the placed instances of the written stream: every copy sits
at its FABulous-grid origin on the pitch square, digests to its committed tile
and carries that tile's pin labels; every fabric link the description asks for
is joined by the abutment, square to it; nothing else joins across a shared
edge (a track the description does not ask for, or a configuration or clock
port meeting a neighbour); and every supply net is one connected net over the
four tiles, never touching the other supply on a power layer. The fabric top
may carry geometry only on the two power layers. `--self-test` checks moved,
rotated and swapped tiles, broken supply stitches, a signal bridge and supply
via added at the fabric top, a missing shared via cut and a changed stream unit.

Run under the pinned KLayout engine (flow/toolchain.json), klayout and the
standard library only:
  uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py ...

Usage: assemble.py --tile-record x1y1=DIR --tile-record x1y2=DIR --tile-record x2y1=DIR
            --tile-record x2y2=DIR --fabric-csv F --tile-csv T --out-dir DIR
            each DIR holds logic_tile_routed.gds and logic_tile_routed.routed.v
            (a position subdirectory of a layout/records/<id>/ made by
            layout/run.sh); write DIR/fabric_2x2.gds, DIR/fabric_2x2.lvs.v and
            DIR/assemble.json; check the stream actually written; exit 1 on a
            finding
        assemble.py ... --check GDS [--out-dir DIR]
            the same check on an existing stream (report as DIR/check.json)
        assemble.py ... --self-test
            negative cases: the check must reject each
"""
import argparse
import hashlib
import json
import os
import re
import sys

import klayout
import klayout.db as kdb

TILE_CELL = "logic_tile_routed"
FABRIC_TOP = "fabric_2x2"
LOGIC_TILE = "LOGIC4"
TOL_UM = 0.005  # same tolerance as layout/check-pin-abutment.py
DEF_NET_PROP = 1  # DEF net name the LEF/DEF -> GDS merge stamps on routed shapes
DIRS = {"NORTH": "n", "EAST": "e", "SOUTH": "s", "WEST": "w"}
NEIGHBOUR = {"n": (0, -1), "s": (0, 1), "e": (1, 0), "w": (-1, 0)}  # FABulous offsets: y grows southward
TRACK_PIN = re.compile(r"[nesw]_(in|out)\[\d+\]$")
CONFIG_PIN = re.compile(r"(cfg\[\d+\]|clk)$")
# sg13g2 conductor drawing layers, bottom-up (klt decks/sg13g2.py, EXTRACTION_DECK.metals)
METALS = [(8, 0), (10, 0), (30, 0), (50, 0), (67, 0), (126, 0), (134, 0)]
# TopMetal1, TopMetal2: reserved for power (spec/target-spec.md row 2). The PDN
# straps of power.preset sg13g2 live here, and nowhere else does the stitch go.
POWER_LAYERS = [(126, 0), (134, 0)]
SUPPLY_NETS = ("VDD", "VSS")  # layout/requests/erc-spec.json, the nets of kind supply
STRIP_UM = 1.0  # how far either side of a shared edge the contact scan looks
STITCH_OVERLAP_UM = 0.5  # how far a stitch reaches into each strap it joins
_DETERMINISTIC = kdb.SaveLayoutOptions()
_DETERMINISTIC.gds2_write_timestamps = False


def sha256_file(path):
    h = hashlib.sha256()
    with open(path, "rb") as fh:
        for chunk in iter(lambda: fh.read(1 << 20), b""):
            h.update(chunk)
    return h.hexdigest()


def coord(x, y):
    return f"x{x}y{y}"


def box_um(b, dbu):
    return {"left": b.left * dbu, "bottom": b.bottom * dbu, "right": b.right * dbu, "top": b.top * dbu}


def close(a, b, tol_dbu):
    return max(abs(x - y) for x, y in zip(a, b)) <= tol_dbu


# ------------------------------------------------------------------ inputs

def parse_fabric_grid(path):
    """The FabricBegin..FabricEnd grid and the LOGIC4 coordinates in it."""
    grid, inside = [], False
    with open(path) as fh:
        for line in fh:
            line = line.rstrip("\n")
            if line.startswith("FabricBegin"):
                inside = True
                continue
            if line.startswith("FabricEnd"):
                break
            if not inside or not line or line.startswith("#"):
                continue
            cells = [c.strip() for c in line.split(",")]
            while cells and cells[-1] == "":
                cells.pop()
            grid.append(cells)
    tiles = sorted((x, y) for y, row in enumerate(grid) for x, c in enumerate(row) if c == LOGIC_TILE)
    if not tiles:
        raise SystemExit(f"{path}: no {LOGIC_TILE} tile in the FabricBegin..FabricEnd grid")
    return grid, tiles


def parse_tile_wires(path):
    """[(dir, dx, dy, wires)]: the tile's span wires to its neighbours."""
    wires = []
    with open(path) as fh:
        for line in fh:
            if line.startswith("#") or not line.strip():
                continue
            f = [c.strip() for c in line.split(",")]
            if f[0] not in DIRS:
                continue  # BEL / MATRIX / JUMP entries live inside the tile RTL
            if f[1] != f"{f[0][0]}1BEG" or f[4] != f"{f[0][0]}1END":
                raise SystemExit(f"{path}: unsupported wire {f[:6]}: expected a span-1 <D>1BEG -> <D>1END wire")
            wires.append((DIRS[f[0]], int(f[2]), int(f[3]), int(f[5])))
    if not wires:
        raise SystemExit(f"{path}: no span wires")
    return wires


def parse_tile_ports(text):
    """[(name, direction, width)] in header order, from the gate-level tile netlist."""
    m = re.search(r"\bmodule\s+(\w+)\s*\(([^;]*)\)\s*;", text)
    if not m or m.group(1) != TILE_CELL:
        raise SystemExit("tile netlist: no `module logic_tile_routed (...)` header")
    names = [p.strip() for p in m.group(2).split(",") if p.strip()]
    body = text[m.end():text.find("endmodule", m.end())]
    decl = {}
    for d, msb, lsb, n in re.findall(r"\b(input|output|inout)\s*(?:\[\s*(\d+)\s*:\s*(\d+)\s*\])?\s*(\w+)\s*;", body):
        decl[n] = (d, int(msb) - int(lsb) + 1 if msb else 1)
    if sorted(decl) != sorted(names):
        raise SystemExit("tile netlist: port list and direction declarations disagree")
    return [(n, *decl[n]) for n in names]


def shape_geo(s):
    """The shape's geometry: a Box, a Path or a Polygon."""
    if s.is_box():
        return s.box
    if s.is_path():
        return s.path
    if s.is_polygon():
        return s.polygon
    raise SystemExit(f"unsupported shape {s.to_s()}")


class Tile:
    """One position's committed tile: its routed stream and gate-level netlist."""

    def __init__(self, tile, record):
        self.record = record
        self.gds = os.path.join(record, f"{TILE_CELL}.gds")
        self.verilog = os.path.join(record, f"{TILE_CELL}.routed.v")
        for p in (self.gds, self.verilog):
            if not os.path.isfile(p):
                raise SystemExit(f"{coord(*tile).upper()}: no {os.path.basename(p)} in {record}")
        self.prefix = coord(*tile) + "_"
        self.layout = kdb.Layout()
        self.layout.read(self.gds)
        tops = self.layout.top_cells()
        if len(tops) != 1 or tops[0].name != TILE_CELL:
            raise SystemExit(f"{self.gds}: expected one top cell named {TILE_CELL}, got {[c.name for c in tops]}")
        self.top = tops[0]
        self.bbox = self.top.bbox()
        self.digest, self.items = geometry_digest(self.layout, self.top)
        self.pins = pin_shapes(self.layout, self.top)
        with open(self.verilog) as fh:
            text = fh.read()
        self.ports = parse_tile_ports(text)
        self.body = parse_tile_body(text)
        self.verilog_sha256 = sha256_file(self.verilog)
        self.gds_sha256 = sha256_file(self.gds)


class Tiles:
    """The tile records by LOGIC4 coordinate; all one pitch, one dbu and one port list."""

    def __init__(self, coords, records):
        missing = [coord(*t).upper() for t in coords if t not in records]
        if missing:
            raise SystemExit(f"no --tile-record for {', '.join(missing)}")
        extra = sorted(set(records) - set(coords))
        if extra:
            raise SystemExit(f"--tile-record {coord(*extra[0]).upper()}: no {LOGIC_TILE} tile at that coordinate")
        self.by_tile = {t: Tile(t, records[t]) for t in coords}
        first = self.by_tile[coords[0]]
        for tile, t in self.by_tile.items():
            if t.bbox.width() != first.bbox.width() or t.bbox.height() != first.bbox.height():
                raise SystemExit(f"{coord(*tile).upper()}: tile is {t.bbox.width() * t.layout.dbu} x "
                                 f"{t.bbox.height() * t.layout.dbu} um, {coord(*coords[0]).upper()} is "
                                 f"{first.bbox.width() * first.layout.dbu} x {first.bbox.height() * first.layout.dbu} um")
            if t.ports != first.ports or t.layout.dbu != first.layout.dbu:
                raise SystemExit(f"{coord(*tile).upper()}: tile ports or dbu differ from {coord(*coords[0]).upper()}")
        self.pitch = (first.bbox.width(), first.bbox.height())
        self.dbu = first.layout.dbu
        self.ports = first.ports

    def __getitem__(self, tile):
        return self.by_tile[tile]


class Fabric:
    """The LOGIC4 core: its coordinates, the tile's span wires and the connections between them."""

    def __init__(self, grid, tiles, wires, ports):
        self.grid, self.tiles, self.ports = grid, tiles, ports
        self.wires = {d: (dx, dy, n) for d, dx, dy, n in wires}
        # (src, dir, t, dst): src.<dir>_out[t] drives dst.<dir>_in[t]
        self.internal = [((x, y), d, t, self.reach((x, y), d, "out"))
                         for x, y in tiles for d, (dx, dy, n) in self.wires.items()
                         for t in range(n) if self.reach((x, y), d, "out") in tiles]
        for name, _, width in ports:
            m = re.fullmatch(r"([nesw])_(in|out)", name)
            if m and width != self.wires[m.group(1)][2]:
                raise SystemExit(f"tile port {name} is {width} wide but the tile csv declares "
                                 f"{self.wires[m.group(1)][2]} {m.group(1)} wires")

    def reach(self, tile, d, io):
        """The coordinate a <dir> track of `tile` runs to: away for an output, from for an input."""
        dx, dy, _ = self.wires[d]
        return (tile[0] + dx, tile[1] + dy) if io == "out" else (tile[0] - dx, tile[1] - dy)

    def internal_side(self, tile, d, io):
        return self.reach(tile, d, io) in self.tiles

    def origin(self, tile, pitch_x, pitch_y):
        """Bottom-left corner of a tile's pitch square (dbu). FABulous x grows east, y south."""
        xs = [x for x, _ in self.tiles]
        ys = [y for _, y in self.tiles]
        return (tile[0] - min(xs)) * pitch_x, (max(ys) - tile[1]) * pitch_y

    def shared_edges(self):
        """[(tile, side, other), ...]: each pair of neighbours once, as its east and its north side."""
        out = []
        for tile in sorted(self.tiles):
            for side in ("e", "n"):
                dx, dy = NEIGHBOUR[side]
                other = (tile[0] + dx, tile[1] + dy)
                if other in self.tiles:
                    out.append((tile, side, other))
        return out


# ------------------------------------------------------------------ reference

def parse_tile_body(tile_text):
    """The tile netlist's body: ([(range | None, net)], [(cell, instance, [(pin, net)])]).

    OpenROAD's escaped identifiers (`\\g_slice[0].u_slice/_01_ `, ended by the
    whitespace) are mapped to plain names here, the way the inlined reference
    spells them: every character outside [A-Za-z0-9_] becomes `_`."""
    esc = {}

    def plain(name):
        return re.sub(r"\W", "_", name)

    def repl(m):
        esc.setdefault(m.group(1), plain(m.group(1)))
        return esc[m.group(1)]
    text = re.sub(r"\\(\S+)\s", repl, tile_text)
    body = text[text.find(");", text.find("module")) + 2:text.find("endmodule")]
    decls = [(rng.strip() if rng else None, n.strip())
             for rng, names in re.findall(r"\bwire\s*(\[[^\]]*\]\s*)?([^;]+);", body) for n in names.split(",")]
    rest = re.sub(r"\bwire\s*(?:\[[^\]]*\]\s*)?[^;]+;", "", body)
    insts = [(cell, inst, re.findall(r"\.(\w+)\s*\(\s*([^()]*?)\s*\)", conns))
             for cell, inst, conns in re.findall(r"(\w+)\s+(\w+)\s*\((.*?)\)\s*;", rest, re.DOTALL)]
    if not insts or len(set(esc.values())) != len(esc):
        raise SystemExit("tile netlist: no cell instances, or escaped names collide when spelled plain")
    return decls, insts


def fabric_net(fab, tile, port, bit):
    """The fabric net a tile's port bit is wired to."""
    m = re.fullmatch(r"([nesw])_(in|out)", port)
    if m and fab.internal_side(tile, m.group(1), m.group(2)):
        d, io = m.group(1), m.group(2)
        driver = tile if io == "out" else fab.reach(tile, d, "in")
        return f"{coord(*driver)}_{d}_out[{bit}]"
    return f"{coord(*tile)}_{port}" + (f"[{bit}]" if bit is not None else "")


def emit_reference(path, fab, tiles):
    """Write the flat LVS reference: the fabric top with every tile's gate-level cells inlined.

    Returns (ports, [(width, wire, comment)], [(tile, cells)])."""
    port_names = {name for name, _, _ in fab.ports}
    ports, wires, inlined = [], {}, []
    for tile in fab.tiles:
        decls, insts = tiles[tile].body
        c = coord(*tile)
        declared = {net for _, net in decls}
        for name, direction, width in fab.ports:
            m = re.fullmatch(r"([nesw])_(in|out)", name)
            if not (m and fab.internal_side(tile, m.group(1), m.group(2))):
                ports.append((("input" if m.group(2) == "in" else "output") if m else direction, width, f"{c}_{name}"))
            elif m.group(2) == "out":
                d, D = m.group(1), m.group(1).upper()
                wires.setdefault(f"{c}_{d}_out", (width, (f"{c.upper()}.{D}1BEG[{width - 1}:0] -> "
                                                    f"{coord(*fab.reach(tile, d, 'out')).upper()}.{D}1END[{width - 1}:0]")))
        lines = [f"    wire {rng + ' ' if rng else ''}{c}_{net};" for rng, net in decls]
        for cell, inst, conns in insts:
            mapped = []
            for pin, net in conns:
                base, bit = re.fullmatch(r"(\w+)(?:\[(\d+)\])?", net).groups()
                if base in port_names:
                    net = fabric_net(fab, tile, base, int(bit) if bit is not None else None)
                elif base in declared:
                    net = f"{c}_{net}"
                else:
                    raise SystemExit(f"tile netlist {c}: instance {inst} connects undeclared net {net}")
                mapped.append((pin, net))
            lines.append(f"    {cell} {c}_{inst} (")
            lines += [f"        .{pin}({net}){',' if i < len(mapped) - 1 else ''}" for i, (pin, net) in enumerate(mapped)]
            lines.append("    );")
        inlined.append((tile, len(insts), lines))
    L = [
        f"// {os.path.basename(path)} -- generated by layout/fabric-2x2/assemble.py (issue #189); do not edit.",
        "//",
        f"// {FABRIC_TOP}: the {LOGIC_TILE} core of rtl/fabric-2x2/fabric.csv as the layout sees it. The CAP_* ring",
        "// is harness-only (spec/target-spec.md row 4) and is not instantiated: a track that leaves the core is a",
        f"// top-level port. Inter-tile wiring follows the span-1 wires of the {LOGIC_TILE} tile description (BEG at",
        "// (x,y) drives END at (x+dx,y+dy)); the tile RTL maps <dir>_out[t] to <dir>1BEG<t> and <dir>_in[t] to",
        "// <dir>1END<t>. Each tile's own non-track ports (clk, cfg) are prefixed with its fabric coordinate. Tile",
        "// positions follow the FABulous grid, whose y grows southward.",
        "//",
        f"// LVS reference for `klt lvs` (reference.top = {FABRIC_TOP}). Flat: each position's committed gate-level",
        "// tile (logic_tile_routed.routed.v, sha256 under its coordinate's comment) is inlined once at its",
        "// coordinate below, its cells and internal nets prefixed with the coordinate; the tile's track ports",
        "// that face a neighbour are wired to that neighbour, the rest are the fabric's ports.",
        "",
        f"module {FABRIC_TOP} ({', '.join(n for _, _, n in ports)});",
    ]
    for direction, width, name in ports:
        L.append(f"    {direction} {f'[{width - 1}:0] ' if width > 1 else ''}{name};")
    L.append("")
    for net, (width, comment) in wires.items():
        L.append(f"    wire [{width - 1}:0] {net};   // {comment}")
    for tile, _, lines in inlined:
        L += ["", f"    // {TILE_CELL} {coord(*tile).upper()}: the committed gate-level tile of this position, inlined",
              f"    // (logic_tile_routed.routed.v sha256 {tiles[tile].verilog_sha256})"] + lines
    L += ["", "endmodule", ""]
    with open(path, "w") as fh:
        fh.write("\n".join(L))
    return ports, [(w, n, c) for n, (w, c) in wires.items()], [(t, n) for t, n, _ in inlined]


# ------------------------------------------------------------------ assembly

def geometry_digest(ly, cell):
    """sha256 over the cell's own non-text shapes and child instances, local frame."""
    items = []
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        items += [f"{info.layer}/{info.datatype} {shape_geo(s).to_s()}" for s in cell.shapes(li).each() if not s.is_text()]
    for inst in cell.each_inst():
        if inst.is_regular_array():
            raise SystemExit("array instance inside the tile cell")
        props = sorted(dict(ly.properties(inst.prop_id)).items()) if inst.prop_id else []
        for tr in inst.cell_inst.each_trans():
            items.append(f"inst {ly.cell(inst.cell_index).name} {tr.to_s()} {props}")
    items.sort()
    return hashlib.sha256("\n".join(items).encode()).hexdigest(), len(items)


def prefix_annotations(cell, prefix):
    """Prefix every pin label and DEF net-name property of the cell; returns their counts."""
    texts = props = 0
    for li in cell.layout().layer_indexes():
        for s in list(cell.shapes(li).each()):  # set_property invalidates live iterators
            if s.is_text():
                s.text_string = prefix + s.text_string
                texts += 1
            else:
                p = dict(s.properties())
                if DEF_NET_PROP in p:
                    s.set_property(DEF_NET_PROP, prefix + p[DEF_NET_PROP])
                    props += 1
    return texts, props


def copy_tile(ly, tile, name, children):
    """Bring one committed tile's top cell into the fabric layout under `name`, its own shapes and
    instances intact. A child cell already in the fabric under its name is reused once its geometry
    digests to the copy already there, so the standard cells are shared between the tiles."""
    src, cell = tile.layout, ly.create_cell(name)
    for inst in src.top_cell().each_inst():
        sc = src.cell(inst.cell_index)
        existing = ly.cell(sc.name)
        if existing is None:
            existing = ly.create_cell(sc.name)
            existing.copy_tree(sc)
            children[sc.name] = geometry_digest(ly, existing)[0]
        elif children[sc.name] != geometry_digest(src, sc)[0]:
            raise SystemExit(f"{name}: child cell {sc.name} differs from the copy already in the fabric")
        ni = cell.insert(kdb.CellInstArray(existing.cell_index(), inst.trans))
        if inst.prop_id:
            for k, v in src.properties(inst.prop_id):
                ni.set_property(k, v)
    for li in src.layer_indexes():
        info = src.get_info(li)
        for s in src.top_cell().shapes(li).each():
            cell.shapes(ly.layer(info.layer, info.datatype)).insert(s)
    return cell


def net_of(shape, prefix):
    """The supply net a shape's DEF net-name property names under `prefix`, else None."""
    net = dict(shape.properties()).get(DEF_NET_PROP, "")
    return net[len(prefix):] if net.startswith(prefix) and net[len(prefix):] in SUPPLY_NETS else None


def supply_straps(cell, ly, prefix):
    """{(layer, net): [Box, ...]}: the PDN straps of a tile cell on the power layers, by supply net.

    The routed stream draws each strap as a path and as the box of that path;
    the two are one strap."""
    out = {}
    for layer in POWER_LAYERS:
        li = ly.find_layer(*layer)
        if li is None:
            continue
        for s in cell.shapes(li).each():
            if s.is_text():
                continue
            net = net_of(s, prefix)
            if net is not None:
                boxes = out.setdefault((layer, net), [])
                if s.bbox() not in boxes:
                    boxes.append(s.bbox())
    return out


def stitch_supplies(ly, top, placed, fab, pitch):
    """Extend the PDN straps across every shared edge (see the module docstring).

    Returns [{between, axis, layer, net, bbox_um}]."""
    bridges = []
    for tile, side, other in fab.shared_edges():
        p, q = placed[tile], placed[other]
        axis = "x" if side == "e" else "y"
        edge = p["origin"][0] + pitch[0] if axis == "x" else p["origin"][1] + pitch[1]
        for (layer, net), boxes in sorted(supply_straps(p["cell"], ly, p["prefix"]).items()):
            facing = supply_straps(q["cell"], ly, q["prefix"]).get((layer, net), [])
            for b in boxes:
                if axis == "x":
                    if b.width() <= b.height():
                        continue  # runs along the shared edge, not across it
                    reach, span = p["origin"][0] + b.right, (p["origin"][1] + b.bottom, p["origin"][1] + b.top)
                else:
                    if b.height() <= b.width():
                        continue
                    reach, span = p["origin"][1] + b.top, (p["origin"][0] + b.left, p["origin"][0] + b.right)
                if reach >= edge:
                    continue  # the strap already reaches the shared edge
                for c in facing:
                    if axis == "x":
                        if c.width() <= c.height():
                            continue
                        near, span_c = q["origin"][0] + c.left, (q["origin"][1] + c.bottom, q["origin"][1] + c.top)
                    else:
                        if c.height() <= c.width():
                            continue
                        near, span_c = q["origin"][1] + c.bottom, (q["origin"][0] + c.left, q["origin"][0] + c.right)
                    if near <= edge or not close(span, span_c, round(TOL_UM / ly.dbu)):
                        continue  # the facing strap does not start beyond the shared edge, or is another strap
                    ov = round(STITCH_OVERLAP_UM / ly.dbu)
                    if axis == "x":
                        box = kdb.Box(reach - ov, span[0], near + ov, span[1])
                    else:
                        box = kdb.Box(span[0], reach - ov, span[1], near + ov)
                    top.shapes(ly.find_layer(*layer)).insert(box)
                    bridges.append({"between": [coord(*tile).upper(), coord(*other).upper()], "axis": axis,
                                    "layer": f"{layer[0]}/{layer[1]}", "net": net, "bbox_um": box_um(box, ly.dbu)})
                    break
    return bridges


def build(tiles, fab, displacements=None, rotated=(), swapped=None, stitch=True):
    """Place each position's tile at its LOGIC4 coordinate and stitch the supplies.

    `displacements` and `rotated` corrupt a copy's placement and `swapped` puts
    one position's tile at another's origin; `stitch` off leaves the supplies
    as the tiles brought them. The self-test uses each."""
    displacements, swapped = displacements or {}, swapped or {}
    ly = kdb.Layout()
    ly.dbu = tiles.dbu
    top, children, placed = ly.create_cell(FABRIC_TOP), {}, {}
    pitch = tiles.pitch
    for tile in fab.tiles:
        t = tiles[tile]
        cell = copy_tile(ly, t, f"{TILE_CELL}_{coord(*tile)}", children)
        prefix_annotations(cell, t.prefix)
        ox, oy = fab.origin(swapped.get(tile, tile), *pitch)
        dx, dy = displacements.get(tile, (0, 0))
        top.insert(kdb.CellInstArray(cell.cell_index(), kdb.Trans(
            kdb.Trans.R90 if tile in rotated else kdb.Trans.R0, kdb.Vector(ox - t.bbox.left + dx, oy - t.bbox.bottom + dy))))
        placed[tile] = {"cell": cell, "prefix": t.prefix, "origin": (ox, oy)}
    bridges = stitch_supplies(ly, top, placed, fab, pitch) if stitch else []
    return ly, bridges


# ------------------------------------------------------------------ check

def pin_shapes(ly, cell):
    """{label: (layer number, Box)}: the x/2 pin shape under each x/25 label of the cell."""
    pins = {}
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        pli = ly.find_layer(info.layer, 2)
        if info.datatype != 25 or pli is None:
            continue
        boxes = [s.box for s in cell.shapes(pli).each() if not s.is_text()]
        for s in cell.shapes(li).each():
            if not s.is_text():
                continue
            hits = [b for b in boxes if b.contains(s.text_pos)]
            if len(hits) != 1 or s.text_string in pins:
                raise SystemExit(f"{cell.name}: pin label {s.text_string} is ambiguous ({len(hits)} shapes under it)")
            pins[s.text_string] = (info.layer, hits[0])
    return pins


def contacts(ly, west_south, east_north, axis, at, strip):
    """Same-layer shapes of two neighbouring tiles that join across their shared edge.

    axis 'x': a vertical edge at x=at between a tile to its west and one to its east;
    axis 'y': a horizontal edge at y=at between a tile below and one above.
    Returns [{layer, west_south, east_north, bbox_um}] with the pin names on each side."""
    if axis == "x":
        y0 = min(west_south["origin"][1], east_north["origin"][1])
        y1 = max(west_south["origin"][1], east_north["origin"][1]) + west_south["size"][1]
        common = kdb.Region(kdb.Box(at - strip, y0, at + strip, y1))
        halves = (kdb.Box(at - strip, y0, at, y1), kdb.Box(at, y0, at + strip, y1))
    else:
        x0 = min(west_south["origin"][0], east_north["origin"][0])
        x1 = max(west_south["origin"][0], east_north["origin"][0]) + west_south["size"][0]
        common = kdb.Region(kdb.Box(x0, at - strip, x1, at + strip))
        halves = (kdb.Box(x0, at - strip, x1, at), kdb.Box(x0, at, x1, at + strip))
    out = []
    for layer in METALS:
        li = ly.find_layer(*layer)
        if li is None:
            continue
        regs = [(kdb.Region(p["cell"].begin_shapes_rec(li)).merged().transformed(p["trans"]) & common).merged()
                for p in (west_south, east_north)]
        for poly in (regs[0] + regs[1]).merged().each():
            # a join has area on both sides of the edge; a shape merely ending on it does not
            if any(kdb.Region(poly).overlapping(kdb.Region(h)).is_empty() for h in halves):
                continue

            def names(p, poly=poly, layer=layer):
                return sorted(n for n, (ln, b) in p["pins"].items()
                              if ln == layer[0] and not kdb.Region(b.transformed(p["trans"])).overlapping(kdb.Region(poly)).is_empty())
            out.append({"layer": f"{layer[0]}/{layer[1]}", "a": names(west_south) or [None], "b": names(east_north) or [None],
                        "bbox_um": box_um(poly.bbox(), ly.dbu)})
    return out


def side_of(pin_box, tile_box):
    """The edge of the pitch square a pin shape sits on."""
    for side, hit in (("e", pin_box.right == tile_box.right), ("w", pin_box.left == tile_box.left),
                      ("n", pin_box.top == tile_box.top), ("s", pin_box.bottom == tile_box.bottom)):
        if hit:
            return side
    return None


def supply_region(cell, layer, prefix, net, trans):
    """This tile's tagged supply shapes on one conductor layer, in fabric coordinates."""
    region = kdb.Region()
    for shape in cell.shapes(layer).each():
        if not shape.is_text() and net_of(shape, prefix) == net:
            region.insert(shape_geo(shape).transformed(trans))
    return region.merged()


def check_supplies(ly, top, fab, placed, pitch, findings):
    """Verify same-layer stitches between the internally connected tile supplies."""
    supply = {"shared_edges": [], "connectivity": {}, "shorts": 0}
    layers = []
    for layer in POWER_LAYERS:
        li = ly.find_layer(*layer)
        if li is None:
            continue
        regions = {(tile, net): supply_region(p["cell"], li, p["prefix"], net, p["trans"])
                   for tile, p in placed.items() for net in SUPPLY_NETS}
        net_metal = {net: kdb.Region() for net in SUPPLY_NETS}
        for (_, net), region in regions.items():
            net_metal[net] += region
        vdd, vss = (net_metal[net].merged() for net in SUPPLY_NETS)
        layer_name = f"{layer[0]}/{layer[1]}"
        if not vdd.interacting(vss).is_empty():
            supply["shorts"] += 1
            findings.append(f"VDD and VSS touch on layer {layer_name}")

        # Classify connected top-level metal before checking any edges. A chain
        # of touching stitch shapes can reach a strap through another stitch.
        stitches = {net: kdb.Region() for net in SUPPLY_NETS}
        top_metal = kdb.Region(top.shapes(li)).merged()
        for poly in top_metal.each():
            piece = kdb.Region(poly)
            touched = [net for net in SUPPLY_NETS if not piece.interacting(net_metal[net]).is_empty()]
            if len(touched) == 1:
                stitches[touched[0]].insert(poly)
            elif not touched:
                findings.append(f"shape on {layer_name} at {box_um(poly.bbox(), ly.dbu)} reaches no supply strap")
            else:
                supply["shorts"] += 1
                findings.append(f"a stitch on {layer_name} at {box_um(poly.bbox(), ly.dbu)} joins VDD to VSS")
        layers.append((regions, stitches))

    groups = {net: [{tile} for tile in placed] for net in SUPPLY_NETS}
    for tile, _, other in fab.shared_edges():
        if tile not in placed or other not in placed:
            continue
        x0, y0 = placed[tile]["origin"]
        x1, y1 = placed[other]["origin"]
        pair = kdb.Region(kdb.Box(x0, y0, x1 + pitch[0], y1 + pitch[1]))
        edge = {"between": [coord(*tile).upper(), coord(*other).upper()], "joined": {}}
        supply["shared_edges"].append(edge)
        for net in SUPPLY_NETS:
            ok = False
            for regions, stitches in layers:
                a, b = regions[(tile, net)], regions[(other, net)]
                conductor = ((a + b + stitches[net]) & pair).merged()
                if not conductor.interacting(a).interacting(b).is_empty():
                    ok = True
                    break
            edge["joined"][net] = ok
            if not ok:
                findings.append(f"{net} does not cross the shared edge of {coord(*tile).upper()} and {coord(*other).upper()}")
                continue
            touching = [g for g in groups[net] if tile in g or other in g]
            groups[net] = [g for g in groups[net] if g not in touching] + [set().union(*touching)]
    for net in SUPPLY_NETS:
        supply["connectivity"][net] = [sorted(coord(*t) for t in g) for g in groups[net]]
        if len(groups[net]) != 1:
            findings.append(f"{net} reaches {len(groups[net])} groups of tiles, expected 1")
    return supply


def matches_committed_tile(cell, tile):
    """Compare the entire placed cell hierarchy after the permitted annotation edits."""
    expected = tile.layout.dup()
    source = expected.top_cell()
    source.name = cell.name
    prefix_annotations(source, tile.prefix)
    # LayoutDiff also compares the global layer tables. Another tile or the
    # fabric top can legitimately introduce a layer absent from this source.
    for info in cell.layout().layer_infos():
        expected.layer(info)
    return kdb.LayoutDiff().compare(source, cell, kdb.LayoutDiff.Silent)


def check(ly, fab, tiles):
    """Geometric check of an assembled stream: (findings, report)."""
    findings, placed = [], {}
    dbu, pitch = ly.dbu, tiles.pitch
    unchecked = {"tiles": [], "fabric_links": [], "joins": [],
                 "supply": {"shared_edges": [], "connectivity": {}, "shorts": 0}}
    if dbu != tiles.dbu:
        return [f"stream database unit {dbu} um differs from the committed tiles' {tiles.dbu} um"], unchecked
    tops = ly.top_cells()
    if [c.name for c in tops] != [FABRIC_TOP]:
        return [f"top cells are {[c.name for c in tops]}, expected [{FABRIC_TOP}]"], unchecked
    top = tops[0]
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        if (info.layer, info.datatype) not in POWER_LAYERS and any(not s.is_text() for s in top.shapes(li).each()):
            findings.append(f"{FABRIC_TOP}: unexpected geometry on layer {info.layer}/{info.datatype}")
    insts = list(top.each_inst())
    if len(insts) != len(fab.tiles):
        findings.append(f"{len(insts)} tile instances under {FABRIC_TOP}, expected {len(fab.tiles)}")
    for inst in insts:
        cell = ly.cell(inst.cell_index)
        m = re.fullmatch(rf"{TILE_CELL}_(x(\d+)y(\d+))", cell.name)
        if not m or (int(m.group(2)), int(m.group(3))) not in fab.tiles:
            findings.append(f"instance of unexpected cell {cell.name}")
            continue
        tile, tr = (int(m.group(2)), int(m.group(3))), inst.trans
        origin = fab.origin(tile, *pitch)
        if inst.is_regular_array() or tr.rot != 0 or tr.is_mirror():
            findings.append(f"{cell.name}: not a pure translation ({tr})")
        if (tr.disp.x, tr.disp.y) != origin:
            findings.append(f"{cell.name}: origin ({tr.disp.x * dbu}, {tr.disp.y * dbu}) um, "
                            f"expected ({origin[0] * dbu}, {origin[1] * dbu}) um)")
        if inst.bbox() != kdb.Box(origin[0], origin[1], origin[0] + pitch[0], origin[1] + pitch[1]):
            findings.append(f"{cell.name}: placed box {box_um(inst.bbox(), dbu)} um is not the pitch square at its origin")
        t = tiles[tile]
        if not matches_committed_tile(cell, t):
            findings.append(f"{cell.name}: cell hierarchy differs from the committed tile")
            continue
        digest, n = geometry_digest(ly, cell)
        if digest != t.digest:
            findings.append(f"{cell.name}: geometry digest {digest[:12]} differs from the committed tile {t.digest[:12]}")
        pins = pin_shapes(ly, cell)
        if pins != {t.prefix + k: v for k, v in t.pins.items()}:
            findings.append(f"{cell.name}: pin labels are not the committed tile's prefixed with {t.prefix}")
        placed[tile] = {"cell": cell, "trans": tr, "pins": pins, "digest": digest, "items": n, "size": pitch,
                        "origin": origin, "prefix": t.prefix}
    missing = sorted(set(fab.tiles) - placed.keys())
    if missing:
        findings.append("no verified tile at " + ", ".join(coord(*tile).upper() for tile in missing))
        return findings, unchecked
    # what joins across every shared edge, pin by pin (each pair of neighbours once)
    joins = []
    for tile, side, other in fab.shared_edges():
        if tile not in placed or other not in placed:
            continue
        p, q = placed[tile], placed[other]
        axis = "x" if side == "e" else "y"
        at = p["origin"][0] + pitch[0] if axis == "x" else p["origin"][1] + pitch[1]
        for c in contacts(ly, p, q, axis, at, round(STRIP_UM / dbu)):
            for a in c["a"]:
                for b in c["b"]:
                    ba = p["pins"][a][1].transformed(p["trans"]) if a else None
                    bb = q["pins"][b][1].transformed(q["trans"]) if b else None
                    cross = ("bottom", "top") if axis == "x" else ("left", "right")
                    offset = max(abs(getattr(ba, k) - getattr(bb, k)) for k in cross) if ba and bb else None
                    joins.append({"between": [coord(*tile).upper(), coord(*other).upper()], "axis": axis, "at_um": at * dbu,
                                  "layer": c["layer"], "pins": [a, b], "cross_offset_um": None if offset is None else offset * dbu,
                                  "bbox_um": c["bbox_um"]})
    fabric = {frozenset((f"{coord(*s)}_{d}_out[{t}]", f"{coord(*e)}_{d}_in[{t}]")): (s, d, t, e) for s, d, t, e in fab.internal}
    for j in joins:
        if frozenset(j["pins"]) in fabric:
            j["kind"] = "fabric_link"
        elif all(n and TRACK_PIN.search(n) for n in j["pins"]):
            j["kind"] = "track"
        else:
            j["kind"] = "other"
    joined = {frozenset(j["pins"]) for j in joins}
    kinds = {k: [j for j in joins if j["kind"] == k] for k in ("fabric_link", "track", "other")}
    # every link the fabric asks for is made by the abutment, and nothing else joins
    for name, (s, d, t, e) in fabric.items():
        if frozenset(name) not in joined:
            findings.append(f"{coord(*s).upper()}.{d.upper()}1BEG{t} does not meet {coord(*e).upper()}.{d.upper()}1END{t}")
    for j in kinds["track"]:
        findings.append(f"track join the fabric does not ask for: {j['pins'][0]} meets {j['pins'][1]} across {j['between']}")
    for j in kinds["other"]:
        findings.append(f"configuration or clock port meets a neighbour: {j['pins']} across {j['between']}")
    # every track pin on a shared edge joins exactly one facing pin, square to it, and no
    # configuration or clock port sits on a shared edge at all
    for tile, p in sorted(placed.items()):
        for name, (_, b) in sorted(p["pins"].items()):
            if not (TRACK_PIN.search(name) or CONFIG_PIN.search(name)):
                continue
            dx, dy = NEIGHBOUR.get(side_of(b, kdb.Box(0, 0, pitch[0], pitch[1])), (0, 0))
            if (tile[0] + dx, tile[1] + dy) not in placed:
                continue
            if not TRACK_PIN.search(name):
                findings.append(f"{name}: a configuration or clock port on the edge shared with "
                                f"{coord(tile[0] + dx, tile[1] + dy).upper()}")
                continue
            mine = [j for j in joins if name in j["pins"]]
            if len(mine) != 1:
                findings.append(f"{name}: on a shared edge but joins {len(mine)} facing pin(s)")
            elif mine[0]["cross_offset_um"] is None or mine[0]["cross_offset_um"] > TOL_UM:
                findings.append(f"{name}: joins {mine[0]['pins'][1 - mine[0]['pins'].index(name)]} "
                                f"{mine[0]['cross_offset_um']} um off square")
    supply = check_supplies(ly, top, fab, placed, pitch, findings)
    report = {
        "tiles": [{"tile": coord(*tile).upper(), "cell": p["cell"].name, "tile_gds_sha256": tiles[tile].gds_sha256,
                   "origin_um": {"x": p["origin"][0] * dbu, "y": p["origin"][1] * dbu}, "geometry_sha256": p["digest"],
                   "geometry_items": p["items"], "pin_labels": len(p["pins"])} for tile, p in sorted(placed.items())],
        "fabric_links": [{"from": f"{coord(*s)}_{d}_out[{t}]", "to": f"{coord(*e)}_{d}_in[{t}]",
                          "joined": frozenset((f"{coord(*s)}_{d}_out[{t}]", f"{coord(*e)}_{d}_in[{t}]")) in joined}
                         for s, d, t, e in fabric.values()],
        "joins": joins,
        "supply": supply,
    }
    return findings, report


# ------------------------------------------------------------------ main

def test_split_vdd(ly, stitches, fab, tiles):
    """Remove both east–west VDD bridges, then overlay existing VSS metal."""
    top = ly.top_cell()
    layer = ly.find_layer(134, 0)
    shapes = top.shapes(layer)

    def bridges(net):
        boxes = [b["bbox_um"] for b in stitches if b["layer"] == "134/0" and b["axis"] == "x" and b["net"] == net]
        return [shape for shape in shapes.each() if box_um(shape.bbox(), ly.dbu) in boxes]

    removed = bridges("VDD")
    if len(removed) != 2:
        print(f"split VDD fixture: expected two bridges to remove, found {len(removed)}")
        return False
    vss_bridges = kdb.Region()
    for shape in bridges("VSS"):
        vss_bridges.insert(shape_geo(shape))
    for shape in removed:
        shape.delete()
    metal = kdb.Region(top.begin_shapes_rec(layer)).merged()

    def reports_split(name):
        findings, report = check(ly, fab, tiles)
        supply = report["supply"]
        ok = ("VDD reaches 2 groups of tiles, expected 1" in findings
              and len(supply["connectivity"]["VSS"]) == 1 and supply["shorts"] == 0)
        print(f"{name}: {'split detected' if ok else 'failed'}")
        return ok

    without_bridges = reports_split("VDD bridges removed")
    for poly in metal.overlapping(vss_bridges).each():
        shapes.insert(poly)
    if vss_bridges.is_empty() or not (metal ^ kdb.Region(top.begin_shapes_rec(layer)).merged()).is_empty():
        print("split VDD fixture: VSS overlay must duplicate existing metal")
        return False
    with_overlay = reports_split("VDD bridges removed with same-layer VSS overlays")
    return without_bridges and with_overlay


def test_stream_changes(ly, fab, tiles):
    """Re-read two independent GDS edits that preserve the tile placements."""
    def rejects_stream(name, candidate, expected_finding):
        written = kdb.Layout()
        written.read_bytes(candidate.write_bytes(_DETERMINISTIC))
        found, report = check(written, fab, tiles)
        rejected = any(expected_finding in f for f in found) and not report["supply"]["connectivity"]
        print(f"{name}: {'rejected' if rejected else 'failed'}")
        return rejected

    scaled = ly.dup()
    scaled.dbu *= 2
    rejected_scale = rejects_stream("stream database unit doubled", scaled, "stream database unit")
    missing_cut = ly.dup()
    via = missing_cut.cell("VIA_via6_7_2200_2200_1_1_1960_1960")
    cut_layer = missing_cut.find_layer(133, 0)
    if via is None or cut_layer is None or via.shapes(cut_layer).size() != 1:
        print("missing-cut fixture: expected one TopVia2 cut in the shared via cell")
        return False
    via.shapes(cut_layer).clear()
    rejected_cut = rejects_stream("shared TopVia2 cut removed", missing_cut, "cell hierarchy differs")
    return rejected_scale and rejected_cut


def self_test(fab, tiles):
    """Negative cases, each of which the check must reject."""
    ly, stitches = build(tiles, fab)
    real, _ = check(ly, fab, tiles)
    t = fab.tiles  # sorted by FABulous coordinate: x1y1, x1y2, x2y1, x2y2
    x1y2, x2y1, x2y2 = t[1], t[2], t[3]
    cases = [("real assembly", {}),
             (f"{coord(*x1y2)} displaced +1.0 um in x", {"displacements": {x1y2: (round(1.0 / ly.dbu), 0)}}),
             (f"{coord(*x2y1)} displaced 1 dbu in y", {"displacements": {x2y1: (0, 1)}}),
             (f"{coord(*x2y2)} rotated 90 degrees", {"rotated": (x2y2,)}),
             (f"{coord(*t[0])} and {coord(*x2y1)} given each other's tile", {"swapped": {t[0]: x2y1, x2y1: t[0]}}),
             ("supplies left unstitched", {"stitch": False})]
    ok = True
    for name, kwargs in cases:
        if kwargs:
            bad, _ = build(tiles, fab, **kwargs)
            found, _ = check(bad, fab, tiles)
        else:
            found = real
        want_bad = name != "real assembly"
        print(f"{name}: {'FAIL' if found else 'ok'} ({len(found)} findings)")
        if bool(found) != want_bad:
            ok = False
    for name, layer, bounds in (
        ("fabric-top signal bridge", (30, 0), (102.215, 104.350, 102.415, 105.250)),
        ("fabric-top VDD-to-VSS via", (133, 0), (23.670, 20.710, 24.570, 21.610)),
    ):
        box = kdb.Box(*(round(value / ly.dbu) for value in bounds))
        shape = ly.top_cell().shapes(ly.layer(*layer)).insert(box)
        found, _ = check(ly, fab, tiles)
        shape.delete()
        rejected = any(f"unexpected geometry on layer {layer[0]}/{layer[1]}" in f for f in found)
        print(f"{name}: {'rejected' if rejected else 'accepted'}")
        ok = rejected and ok
    ok = test_stream_changes(ly, fab, tiles) and ok
    ok = test_split_vdd(ly, stitches, fab, tiles) and ok
    print("self-test passed" if ok else "self-test failed")
    return 0 if ok else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--tile-record", action="append", metavar="xNy=DIR", required=True,
                    help="a LOGIC4 coordinate and the directory holding its committed logic_tile_routed.{gds,routed.v}")
    for k in ("fabric-csv", "tile-csv"):
        ap.add_argument(f"--{k}", required=True)
    ap.add_argument("--out-dir")
    ap.add_argument("--check", metavar="GDS")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args(argv)
    records = {}
    for entry in a.tile_record:
        m = re.fullmatch(r"(x(\d+)y(\d+))=(.+)", entry)
        if not m:
            ap.error(f"--tile-record {entry}: expected xNy=DIR")
        records[(int(m.group(2)), int(m.group(3)))] = m.group(4)
    grid, coords = parse_fabric_grid(a.fabric_csv)
    tiles = Tiles(coords, records)
    fab = Fabric(grid, coords, parse_tile_wires(a.tile_csv), tiles.ports)

    if a.self_test:
        return self_test(fab, tiles)
    if not a.check and not a.out_dir:
        ap.error("one of --out-dir, --check, --self-test")

    reference = stitches = None
    if a.check:
        ly = kdb.Layout()
        ly.read(a.check)
        stream, gds = a.check, sha256_file(a.check)
    else:
        built, stitches = build(tiles, fab)
        os.makedirs(a.out_dir, exist_ok=True)
        stream = os.path.join(a.out_dir, FABRIC_TOP + ".gds")
        built.write(stream, _DETERMINISTIC)  # no timestamps: a re-assembly reproduces the stream byte for byte
        ly = kdb.Layout()
        ly.read(stream)  # check the stream that was actually written
        gds = sha256_file(stream)
        ref = os.path.join(a.out_dir, FABRIC_TOP + ".lvs.v")
        ports, wires, inlined = emit_reference(ref, fab, tiles)
        reference = {"path": ref, "sha256": sha256_file(ref), "top": FABRIC_TOP, "tile_module": TILE_CELL,
                     "form": "flat: each position's committed gate-level tile inlined once at its coordinate, cells and "
                             "internal nets prefixed with the coordinate",
                     "tile_netlists": {coord(*t).upper(): tiles[t].verilog_sha256 for t in fab.tiles},
                     "cells_per_tile": {coord(*t).upper(): n for t, n in inlined}, "cell_count": sum(n for _, n in inlined),
                     "port_count": len(ports), "ports": [{"name": n, "direction": d, "width": w} for d, w, n in ports],
                     "internal_wires": [n for _, n, _ in wires]}
    findings, report = check(ly, fab, tiles)
    kinds = {k: sum(1 for j in report["joins"] if j["kind"] == k) for k in ("fabric_link", "track", "other")}
    links_joined = sum(1 for l in report["fabric_links"] if l["joined"])
    supply = report["supply"]
    for f in findings:
        print(f)
    details = "connectivity unchecked"
    if supply["connectivity"]:
        details = (f"{links_joined} of {len(report['fabric_links'])} fabric links joined by the abutment, "
                   f"{kinds['track']} track join(s) the fabric does not ask for, {kinds['other']} other join(s); "
                   + "; ".join(f"{net} over {len(g)} group(s) of tiles" for net, g in supply["connectivity"].items())
                   + f"; {supply['shorts']} supply short(s)")
    print(f"fabric assembly: {'ok' if not findings else 'violations'} ({len(findings)} findings); {details}")
    if a.out_dir:
        os.makedirs(a.out_dir, exist_ok=True)
        inputs = {"fabric_csv": a.fabric_csv, "tile_csv": a.tile_csv}
        for t in fab.tiles:
            inputs[f"tile_{coord(*t)}_gds"] = tiles[t].gds
            inputs[f"tile_{coord(*t)}_verilog"] = tiles[t].verilog
        top = ly.cell(FABRIC_TOP)
        out = {
            "schema_version": 2,
            "tool": "layout/fabric-2x2/assemble.py",
            "klayout_version": klayout.__version__,
            "python_version": sys.version.split()[0],
            "mode": "check" if a.check else "assemble",
            "inputs": {k: {"path": p, "sha256": sha256_file(p)} for k, p in inputs.items()},
            "tiles": {coord(*t).upper(): {"cell": TILE_CELL, "record": tiles[t].record, "bbox_um": box_um(tiles[t].bbox, tiles.dbu),
                                          "geometry_sha256": tiles[t].digest, "geometry_items": tiles[t].items,
                                          "pin_labels": len(tiles[t].pins), "netlist_sha256": tiles[t].verilog_sha256}
                      for t in fab.tiles},
            "pitch_um": {"x": tiles.pitch[0] * tiles.dbu, "y": tiles.pitch[1] * tiles.dbu},
            "fabric": {"top": FABRIC_TOP, "gds": stream, "gds_sha256": gds,
                       "bbox_um": box_um(top.bbox(), ly.dbu) if top is not None else None,
                       "layers": sorted([ly.get_info(li).layer, ly.get_info(li).datatype] for li in ly.layer_indexes()),
                       "grid": grid, "logic_tiles": [coord(*t).upper() for t in coords],
                       "annotation_prefix": "every pin label and DEF net-name property of a copy is prefixed with its "
                                            "fabric coordinate (x1y1_); shapes, instances and instance properties are unchanged",
                       "supply_stitch": "TopMetal1/TopMetal2 extensions in fabric_2x2 from each tile's PDN straps to the "
                                        "facing straps of the neighbour across every shared edge (the tile PDN stops at "
                                        "the core edge: klayout-tools#9946)",
                       "supply_stitches": stitches,
                       "span_wires": [{"dir": d, "dx": dx, "dy": dy, "wires": n} for d, (dx, dy, n) in fab.wires.items()],
                       "internal_connections": [{"from": f"{coord(*s).upper()}.{d.upper()}1BEG{t}", "to": f"{coord(*e).upper()}.{d.upper()}1END{t}",
                                                 "verilog": f"{coord(*s)}_{d}_out[{t}] -> {coord(*e)}_{d}_in[{t}]"} for s, d, t, e in fab.internal]},
            "reference": reference,
            "check": {"tolerance_um": TOL_UM, "status": "ok" if not findings else "violations", "findings": findings,
                      "tiles": report["tiles"], "fabric_links": len(report["fabric_links"]), "fabric_links_joined": links_joined,
                      "joins": kinds, "shared_edges": sorted({tuple(j["between"]) for j in report["joins"]}),
                      "supply": supply,
                      "fabric_link_detail": report["fabric_links"], "join_detail": report["joins"]},
        }
        with open(os.path.join(a.out_dir, "check.json" if a.check else "assemble.json"), "w") as fh:
            json.dump(out, fh, indent=2)
            fh.write("\n")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
