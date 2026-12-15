#!/usr/bin/env python3
"""Assemble the 2x2 LOGIC4 fabric layout from the committed routed tile, derive
its LVS reference netlist, and check the abutment geometry (issue #189).

Four abutted copies of the committed routed tile GDS on the tile pitch (its
own bounding box), placed where rtl/fabric-2x2/fabric.csv puts its LOGIC4
tiles, under one new top cell `fabric_2x2`. The CAP_* ring is harness-only
(spec/target-spec.md row 4) and is not laid out: a track that leaves the LOGIC4
core becomes a top-level port of the fabric.

The reference is `fabric_2x2.lvs.v`, flat: the committed gate-level tile
(logic_tile_routed.routed.v) inlined once per LOGIC4 coordinate with its cells
and internal nets prefixed by the coordinate, wired across the shared edges
the way the FABulous fabric does -- a wire `DIR,BEG,dx,dy,END,n` in LOGIC4.csv
has BEG at (x,y) drive END at (x+dx,y+dy), and the tile RTL maps
<dir>_out[t] to <dir>1BEG<t> and <dir>_in[t] to <dir>1END<t>
(rtl/common/rtl/logic_tile_routed.v). It is flat because `klt lvs`'s
`options.flatten_reference` flattens the library-cell stubs of a
gate-level-verilog reference along with the design hierarchy, leaving no cell
instances to match the layout's abstracted cells.

Only names are rewritten on the copies: every pin label and DEF net-name
property is prefixed with the fabric coordinate (`x1y1_cfg[0]`,
`x1y1_u_sm/_061_`) so the four copies do not collide as flat-extraction net
names. No shape, instance or instance property is touched, and the check
re-proves that by geometry digest against the committed tile.

The check exercises the placed instances of the written stream: every copy
sits at its FABulous-grid origin on the pitch square, its geometry digests to
the committed tile, and every track pin on a shared edge joins exactly one
facing pin, square to it. It also lists what joins across each shared edge, pin
by pin, and sorts each join into a `fabric_link` (a connection the fabric
description asks for), a `track` join the description does not ask for, or
`other` (a configuration or clock port meeting a neighbour). Those counts are a
finding about the tile, not an assembly error: `klt lvs` grades them.

Run under the pinned KLayout engine (flow/toolchain.json), klayout and the
standard library only:
  uvx --from klayout==0.30.12 python layout/fabric-2x2/assemble.py ...

Usage: assemble.py --tile-gds G --tile-verilog V --fabric-csv F --tile-csv T --out-dir DIR
           write DIR/fabric_2x2.gds, DIR/fabric_2x2.lvs.v, DIR/assemble.json;
           check the stream actually written; exit 1 on a finding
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

import klayout.db as kdb

TILE_CELL = "logic_tile_routed"
FABRIC_TOP = "fabric_2x2"
LOGIC_TILE = "LOGIC4"
TOL_UM = 0.005  # same tolerance as layout/check-pin-abutment.py
DEF_NET_PROP = 1  # DEF net name the LEF/DEF -> GDS merge stamps on routed shapes
DIRS = {"NORTH": "n", "EAST": "e", "SOUTH": "s", "WEST": "w"}
NEIGHBOUR = {"n": (0, -1), "s": (0, 1), "e": (1, 0), "w": (-1, 0)}  # FABulous offsets: y grows southward
TRACK_PIN = re.compile(r"[nesw]_(in|out)\[\d+\]$")
# sg13g2 conductor drawing layers, bottom-up (klt decks/sg13g2.py, EXTRACTION_DECK.metals)
METALS = [(8, 0), (10, 0), (30, 0), (50, 0), (67, 0), (126, 0), (134, 0)]
STRIP_UM = 1.0  # how far either side of a shared edge the contact scan looks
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


def emit_reference(path, fab, tile_body, tile_verilog):
    """Write the flat LVS reference: the fabric top with every tile's gate-level cells inlined.

    Returns (ports, [(width, wire, comment)], [(tile, cells)])."""
    decls, insts = tile_body
    port_names = {name for name, _, _ in fab.ports}
    declared = {net for _, net in decls}
    ports, wires, inlined = [], {}, []
    for tile in fab.tiles:
        c = coord(*tile)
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
                    raise SystemExit(f"tile netlist: instance {inst} connects undeclared net {net}")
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
        f"// LVS reference for `klt lvs` (reference.top = {FABRIC_TOP}). Flat: the committed gate-level tile",
        f"// ({tile_verilog}, sha256 {sha256_file(tile_verilog)}) is inlined once per coordinate below, its cells",
        "// and internal nets prefixed with the coordinate; the tile's track ports that face a neighbour are wired",
        "// to that neighbour, the rest are the fabric's ports.",
        "",
        f"module {FABRIC_TOP} ({', '.join(n for _, _, n in ports)});",
    ]
    for direction, width, name in ports:
        L.append(f"    {direction} {f'[{width - 1}:0] ' if width > 1 else ''}{name};")
    L.append("")
    for net, (width, comment) in wires.items():
        L.append(f"    wire [{width - 1}:0] {net};   // {comment}")
    for tile, _, lines in inlined:
        L += ["", f"    // {TILE_CELL} {coord(*tile).upper()}: the committed gate-level tile, inlined"] + lines
    L += ["", "endmodule", ""]
    with open(path, "w") as fh:
        fh.write("\n".join(L))
    return ports, [(w, n, c) for n, (w, c) in wires.items()], [(t, n) for t, n, _ in inlined]


# ------------------------------------------------------------------ assembly

def shape_geo(s):
    if s.is_box():
        return "box " + s.box.to_s()
    if s.is_path():
        return "path " + s.path.to_s()
    if s.is_polygon():
        return "poly " + s.polygon.to_s()
    raise SystemExit(f"unsupported shape {s.to_s()}")


def geometry_digest(ly, cell):
    """sha256 over the cell's own non-text shapes and child instances, local frame."""
    items = []
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        items += [f"{info.layer}/{info.datatype} {shape_geo(s)}" for s in cell.shapes(li).each() if not s.is_text()]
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


def build(tile_gds, fab, displacements=None, rotated=()):
    """Read the committed tile and place one prefixed copy per LOGIC4 coordinate."""
    displacements = displacements or {}
    ly = kdb.Layout()
    ly.read(tile_gds)
    srcs = ly.top_cells()
    if len(srcs) != 1 or srcs[0].name != TILE_CELL:
        raise SystemExit(f"{tile_gds}: expected one top cell named {TILE_CELL}, got {[c.name for c in srcs]}")
    src, top = srcs[0], ly.create_cell(FABRIC_TOP)
    bb = src.bbox()
    pitch = (bb.width(), bb.height())
    for tile in fab.tiles:
        c = src.dup()
        c.name = f"{TILE_CELL}_{coord(*tile)}"
        prefix_annotations(c, coord(*tile) + "_")
        ox, oy = fab.origin(tile, *pitch)
        dx, dy = displacements.get(tile, (0, 0))
        top.insert(kdb.CellInstArray(c.cell_index(), kdb.Trans(
            kdb.Trans.R90 if tile in rotated else kdb.Trans.R0, kdb.Vector(ox - bb.left + dx, oy - bb.bottom + dy))))
    ly.delete_cell(src.cell_index())
    return ly, pitch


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


def check(ly, fab, tile_digest, tile_pins):
    """Geometric check of an assembled stream: (findings, report)."""
    findings, placed = [], {}
    dbu, pitch = ly.dbu, tile_digest["pitch"]
    tops = ly.top_cells()
    if [c.name for c in tops] != [FABRIC_TOP]:
        return [f"top cells are {[c.name for c in tops]}, expected [{FABRIC_TOP}]"], {}
    insts = list(tops[0].each_inst())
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
                            f"expected ({origin[0] * dbu}, {origin[1] * dbu}) um")
        if inst.bbox() != kdb.Box(origin[0], origin[1], origin[0] + pitch[0], origin[1] + pitch[1]):
            findings.append(f"{cell.name}: placed box {box_um(inst.bbox(), dbu)} um is not the pitch square at its origin")
        digest, n = geometry_digest(ly, cell)
        if digest != tile_digest["sha256"]:
            findings.append(f"{cell.name}: geometry digest {digest[:12]} differs from the committed tile {tile_digest['sha256'][:12]}")
        pins = pin_shapes(ly, cell)
        if pins != {coord(*tile) + "_" + k: v for k, v in tile_pins.items()}:
            findings.append(f"{cell.name}: pin labels are not the committed tile's prefixed with {coord(*tile)}_")
        placed[tile] = {"cell": cell, "trans": tr, "pins": pins, "digest": digest, "items": n, "size": pitch, "origin": origin}
    # what joins across every shared edge, pin by pin (each pair of neighbours once: its east and its north)
    joins = []
    for tile, p in sorted(placed.items()):
        for side, axis in (("e", "x"), ("n", "y")):
            dx, dy = NEIGHBOUR[side]
            other = (tile[0] + dx, tile[1] + dy)
            if other not in placed:
                continue
            q = placed[other]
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
    # every track pin on a shared edge joins exactly one facing pin, square to it
    for tile, p in sorted(placed.items()):
        for name, (_, b) in sorted(p["pins"].items()):
            if not TRACK_PIN.search(name):
                continue
            dx, dy = NEIGHBOUR.get(side_of(b, kdb.Box(0, 0, pitch[0], pitch[1])), (0, 0))
            if (tile[0] + dx, tile[1] + dy) not in placed:
                continue
            mine = [j for j in joins if name in j["pins"]]
            if len(mine) != 1:
                findings.append(f"{name}: on a shared edge but joins {len(mine)} facing pin(s)")
            elif mine[0]["cross_offset_um"] is None or mine[0]["cross_offset_um"] > TOL_UM:
                findings.append(f"{name}: joins {mine[0]['pins'][1 - mine[0]['pins'].index(name)]} "
                                f"{mine[0]['cross_offset_um']} um off square")
    report = {
        "tiles": [{"tile": coord(*tile).upper(), "cell": p["cell"].name,
                   "origin_um": {"x": p["origin"][0] * dbu, "y": p["origin"][1] * dbu}, "geometry_sha256": p["digest"],
                   "geometry_items": p["items"], "pin_labels": len(p["pins"])} for tile, p in sorted(placed.items())],
        "fabric_links": [{"from": f"{coord(*s)}_{d}_out[{t}]", "to": f"{coord(*e)}_{d}_in[{t}]",
                          "joined": frozenset((f"{coord(*s)}_{d}_out[{t}]", f"{coord(*e)}_{d}_in[{t}]")) in joined}
                         for s, d, t, e in fabric.values()],
        "joins": joins,
    }
    return findings, report


# ------------------------------------------------------------------ main

def self_test(a, fab, tile_digest, tile_pins):
    """Negative cases: a displaced or rotated copy, each of which the check must reject."""
    ly, _ = build(a.tile_gds, fab)
    real, _ = check(ly, fab, tile_digest, tile_pins)
    t = fab.tiles  # sorted by FABulous coordinate: x1y1, x1y2, x2y1, x2y2
    cases = [("real assembly", {}, ()),
             (f"{coord(*t[1])} displaced +1.0 um in x", {t[1]: (round(1.0 / ly.dbu), 0)}, ()),
             (f"{coord(*t[2])} displaced 1 dbu in y", {t[2]: (0, 1)}, ()),
             (f"{coord(*t[3])} rotated 90 degrees", {}, (t[3],))]
    ok = True
    for name, displacements, rotated in cases:
        found = real
        if displacements or rotated:
            bad, _ = build(a.tile_gds, fab, displacements=displacements, rotated=rotated)
            found, _ = check(bad, fab, tile_digest, tile_pins)
        want_bad = name != "real assembly"
        print(f"{name}: {'FAIL' if found else 'ok'} ({len(found)} findings)")
        if bool(found) != want_bad:
            ok = False
    print("self-test passed" if ok else "self-test failed")
    return 0 if ok else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    keys = ("tile-gds", "tile-verilog", "fabric-csv", "tile-csv")
    for k in keys:
        ap.add_argument(f"--{k}", required=True)
    ap.add_argument("--out-dir")
    ap.add_argument("--check", metavar="GDS")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args(argv)
    inputs = {k.replace("-", "_"): getattr(a, k.replace("-", "_")) for k in keys}

    import klayout
    grid, tiles = parse_fabric_grid(a.fabric_csv)
    with open(a.tile_verilog) as fh:
        tile_text = fh.read()
    fab = Fabric(grid, tiles, parse_tile_wires(a.tile_csv), parse_tile_ports(tile_text))
    tile_body = parse_tile_body(tile_text)
    src = kdb.Layout()
    src.read(a.tile_gds)
    src_top = src.top_cell()
    src_digest, src_items = geometry_digest(src, src_top)
    tile_digest = {"sha256": src_digest, "pitch": (src_top.bbox().width(), src_top.bbox().height())}
    tile_pins = pin_shapes(src, src_top)
    dbu = src.dbu

    if a.self_test:
        return self_test(a, fab, tile_digest, tile_pins)
    if not a.check and not a.out_dir:
        ap.error("one of --out-dir, --check, --self-test")

    reference = None
    if a.check:
        ly = kdb.Layout()
        ly.read(a.check)
        stream, gds = a.check, sha256_file(a.check)
    else:
        built, _ = build(a.tile_gds, fab)
        os.makedirs(a.out_dir, exist_ok=True)
        stream = os.path.join(a.out_dir, FABRIC_TOP + ".gds")
        built.write(stream, _DETERMINISTIC)  # no timestamps: a re-assembly reproduces the stream byte for byte
        ly = kdb.Layout()
        ly.read(stream)  # check the stream that was actually written
        gds = sha256_file(stream)
        ref = os.path.join(a.out_dir, FABRIC_TOP + ".lvs.v")
        ports, wires, inlined = emit_reference(ref, fab, tile_body, a.tile_verilog)
        reference = {"path": ref, "sha256": sha256_file(ref), "top": FABRIC_TOP, "tile_module": TILE_CELL,
                     "form": "flat: the committed gate-level tile inlined once per coordinate, cells and internal "
                             "nets prefixed with the coordinate",
                     "cells_per_tile": {coord(*t).upper(): n for t, n in inlined}, "cell_count": sum(n for _, n in inlined),
                     "port_count": len(ports), "ports": [{"name": n, "direction": d, "width": w} for d, w, n in ports],
                     "internal_wires": [n for _, n, _ in wires]}
    findings, report = check(ly, fab, tile_digest, tile_pins)
    kinds = {k: sum(1 for j in report["joins"] if j["kind"] == k) for k in ("fabric_link", "track", "other")}
    links_joined = sum(1 for l in report["fabric_links"] if l["joined"])
    for f in findings:
        print(f)
    print(f"fabric assembly: {'ok' if not findings else 'violations'} ({len(findings)} findings); "
          f"{links_joined} of {len(report['fabric_links'])} fabric links joined by the abutment, "
          f"{kinds['track']} track join(s) the fabric does not ask for, {kinds['other']} other join(s)")
    if a.out_dir:
        os.makedirs(a.out_dir, exist_ok=True)
        out = {
            "schema_version": 1,
            "tool": "layout/fabric-2x2/assemble.py",
            "klayout_version": klayout.__version__,
            "python_version": sys.version.split()[0],
            "mode": "check" if a.check else "assemble",
            "inputs": {k: {"path": p, "sha256": sha256_file(p)} for k, p in inputs.items()},
            "tile": {"cell": TILE_CELL, "top_cells": [c.name for c in src.top_cells()], "bbox_um": box_um(src_top.bbox(), dbu),
                     "pitch_um": {"x": tile_digest["pitch"][0] * dbu, "y": tile_digest["pitch"][1] * dbu},
                     "geometry_sha256": src_digest, "geometry_items": src_items, "pin_labels": len(tile_pins)},
            "fabric": {"top": FABRIC_TOP, "gds": stream, "gds_sha256": gds, "bbox_um": box_um(ly.top_cell().bbox(), dbu),
                       "layers": sorted([ly.get_info(li).layer, ly.get_info(li).datatype] for li in ly.layer_indexes()),
                       "grid": grid, "logic_tiles": [coord(*t).upper() for t in tiles],
                       "annotation_prefix": "every pin label and DEF net-name property of a copy is prefixed with its "
                                            "fabric coordinate (x1y1_); shapes, instances and instance properties are unchanged",
                       "span_wires": [{"dir": d, "dx": dx, "dy": dy, "wires": n} for d, (dx, dy, n) in fab.wires.items()],
                       "internal_connections": [{"from": f"{coord(*s).upper()}.{d.upper()}1BEG{t}", "to": f"{coord(*e).upper()}.{d.upper()}1END{t}",
                                                 "verilog": f"{coord(*s)}_{d}_out[{t}] -> {coord(*e)}_{d}_in[{t}]"} for s, d, t, e in fab.internal]},
            "reference": reference,
            "check": {"tolerance_um": TOL_UM, "status": "ok" if not findings else "violations", "findings": findings,
                      "tiles": report["tiles"], "fabric_links": len(report["fabric_links"]), "fabric_links_joined": links_joined,
                      "joins": kinds, "shared_edges": sorted({tuple(j["between"]) for j in report["joins"]}),
                      "fabric_link_detail": report["fabric_links"], "join_detail": report["joins"]},
        }
        with open(os.path.join(a.out_dir, "check.json" if a.check else "assemble.json"), "w") as fh:
            json.dump(out, fh, indent=2)
            fh.write("\n")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
