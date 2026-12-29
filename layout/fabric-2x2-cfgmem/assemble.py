#!/usr/bin/env python3
"""Assemble the experimental 2x2 fabric of latch-configured LOGIC4 tiles, check
it geometrically and derive its LVS reference (issue #248).

Four copies of the one routed `logic_tile_cfg_latch` tile
(layout/tile-cfgmem/records/<id>/) at X1Y1, X2Y1, X1Y2 and X2Y2, placed by
abutment under the top cell `fabric_2x2`. Nothing is routed or stitched at the
top. Placement, tile copying, label prefixing, the edge-contact scan and the
supply checks are those of the baseline assembler
(layout/fabric-2x2/assemble.py), imported; what differs is what may meet across
a shared edge:

  * the fabric's track links, output to input, as in the baseline;
  * east-west: FrameData_O[i] of the west tile with FrameData[i] of the east;
  * south-north: FrameStrobe_O[i] of the south tile with FrameStrobe[i] of the
    north;

and nothing else. Independently of the edge scan, the metal and via
connectivity of the whole flattened stream is extracted and every labelled
signal pin is grouped by the net under it: the grouping must equal the expected
one exactly, so an unused strobe lane is checked by the identity of its pins,
which LVS cannot do.

The reference `fabric_2x2.lvs.v` is flat, as the baseline's: the tile's
committed routed netlist inlined once per coordinate. Frame nets chain from
tile to tile (`x2y1` latches are fed from the wire `x1y1_FrameData_O`). The
`u_tile/` level of the tile's escaped names is dropped, so the tile logic's
nets and cells carry the baseline's names (x1y1_lut_in, x1y1_u_sm__207_) and
verification/gatelevel/fabric_2x2_harness.vh applies unchanged.

Clocks: each tile's `clk` is a fabric port `<pos>_clk`. The layout routes none
of them: the two X1 pins are on the fabric's west edge, the two X2 pins on the
internal X1|X2 seam.

Usage (under the pinned KLayout):
  assemble.py --record DIR --out-dir DIR              assemble and check
  assemble.py --record DIR --out-dir DIR --check-tiles   the standalone tile only
  assemble.py --record DIR --self-test                negative cases of the check
"""
import argparse
import copy
import importlib.util
import json
import os
import re
import sys

import klayout
import klayout.db as kdb

HERE = os.path.dirname(os.path.abspath(__file__))
_spec = importlib.util.spec_from_file_location(
    "baseline_assemble", os.path.join(HERE, os.pardir, "fabric-2x2", "assemble.py"))
base = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(base)

TILE_CELL = base.TILE_CELL = "logic_tile_cfg_latch"  # the imported helpers read it
TOP = base.FABRIC_TOP
FABRIC_CSV = "rtl/fabric-2x2/fabric.csv"
TILE_CSV = "rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv"
FRAME = {"FrameData": (32, "e"), "FrameStrobe": (20, "n")}  # width, the side <name>_O leaves by
OPPOSITE = {"e": "w", "n": "s"}
# (drawing layer number) of each cut and the two conductors it joins (klt decks/sg13g2.py)
VIAS = [(19, 8, 10), (29, 10, 30), (49, 30, 50), (66, 50, 67), (125, 67, 126), (133, 126, 134)]


class Tile(base.Tile):
    """The committed latch tile, the same record at every coordinate."""

    def __init__(self, tile, record):
        super().__init__(tile, record)
        with open(self.verilog) as fh:
            text = fh.read()
        # the only assigns are the frame pass-throughs, bit for bit
        assigns = re.findall(r"^\s*assign\s+(.+?)\s*=\s*(.+?)\s*;", text, re.M)
        want = {(f"{n}_O[{i}]", f"{n}[{i}]") for n, (w, _) in FRAME.items() for i in range(w)}
        if len(assigns) != len(want) or set(assigns) != want:
            raise SystemExit(f"{self.verilog}: assigns are not exactly the frame pass-throughs")
        self.body = base.parse_tile_body(text.replace("\\u_tile/", "\\"))
        for names in ([n for _, n in self.body[0]], [i for _, i, _ in self.body[1]]):
            if len(set(names)) != len(names):
                raise SystemExit(f"{self.verilog}: names collide once u_tile/ is dropped")


class Tiles(base.Tiles):
    def __init__(self, coords, record):
        self.by_tile = {t: Tile(t, record) for t in coords}
        first = self.by_tile[coords[0]]
        self.pitch = (first.bbox.width(), first.bbox.height())
        self.dbu = first.layout.dbu
        self.ports = first.ports


def neighbour(fab, tile, side):
    dx, dy = base.NEIGHBOUR[side]
    other = (tile[0] + dx, tile[1] + dy)
    return other if other in fab.tiles else None


def frame_source(fab, tile, name):
    """The net feeding a tile's frame input: the upstream tile's output, else its own port."""
    up = neighbour(fab, tile, OPPOSITE[FRAME[name][1]])
    return f"{base.coord(*up)}_{name}_O" if up else f"{base.coord(*tile)}_{name}"


# ------------------------------------------------------------------ reference

def emit_reference(path, fab, tiles):
    ports, wires, assigns, inlined = [], [], [], []
    port_names = {n for n, _, _ in fab.ports}
    for tile in fab.tiles:
        c = base.coord(*tile)
        decls, insts = tiles[tile].body
        declared = {n for _, n in decls}
        for name, direction, width in fab.ports:
            track = re.fullmatch(r"([nesw])_(in|out)", name)
            frame = re.fullmatch(r"(FrameData|FrameStrobe)(_O)?", name)
            if track:
                d, io = track.groups()
                if not fab.internal_side(tile, d, io):
                    ports.append(("input" if io == "in" else "output", width, f"{c}_{name}"))
                elif io == "out":
                    wires.append((width, f"{c}_{name}"))
            elif frame:
                n, out = frame.groups()
                out_side = FRAME[n][1]
                if neighbour(fab, tile, out_side if out else OPPOSITE[out_side]) is None:
                    ports.append((direction, width, f"{c}_{name}"))
                elif out:
                    wires.append((width, f"{c}_{name}"))
            else:
                ports.append((direction, width, f"{c}_{name}"))
        for n, (width, _) in FRAME.items():
            src = frame_source(fab, tile, n)
            assigns += [f"    assign {c}_{n}_O[{i}] = {src}[{i}];" for i in range(width)]
        lines = [f"    wire {rng + ' ' if rng else ''}{c}_{net};" for rng, net in decls]
        for cell, inst, conns in insts:
            mapped = []
            for pin, net in conns:
                m = re.fullmatch(r"(\w+)(?:\[(\d+)\])?", net)
                stem, bit = m.group(1), None if m.group(2) is None else int(m.group(2))
                index = "" if bit is None else f"[{bit}]"
                if stem in FRAME:
                    net = frame_source(fab, tile, stem) + index
                elif stem in port_names:
                    net = base.fabric_net(fab, tile, stem, bit)
                elif stem in declared:
                    net = f"{c}_{net}"
                else:
                    raise SystemExit(f"{c}: instance {inst} connects undeclared net {net}")
                mapped.append(f"        .{pin}({net})")
            lines += [f"    {cell} {c}_{inst} (", ",\n".join(mapped), "    );"]
        inlined.append((tile, len(insts), lines))

    def rng(width):
        return f"[{width - 1}:0] " if width > 1 else ""

    L = [f"// {TOP}.lvs.v -- generated by layout/fabric-2x2-cfgmem/assemble.py (issue #248); do not edit.",
         "// Flat: the committed routed logic_tile_cfg_latch netlist inlined once per coordinate, cells and nets",
         "// prefixed with it (the u_tile/ level dropped). Tracks and frame nets are wired across the shared edges.",
         "", f"module {TOP} ({', '.join(n for _, _, n in ports)});"]
    L += [f"    {d} {rng(w)}{n};" for d, w, n in ports]
    L += [""] + [f"    wire {rng(w)}{n};" for w, n in wires]
    for tile, _, lines in inlined:
        L += ["", f"    // {base.coord(*tile).upper()} (tile netlist sha256 {tiles[tile].verilog_sha256})"] + lines
    L += [""] + assigns + ["", "endmodule", ""]
    with open(path, "w") as fh:
        fh.write("\n".join(L))
    return {"sha256": base.sha256_file(path), "cell_count": sum(n for _, n, _ in inlined), "port_count": len(ports),
            "tile_netlist_sha256": tiles[fab.tiles[0]].verilog_sha256}


# ------------------------------------------------------------------ check

def expected_links(fab):
    """{kind: [frozenset(pin, pin)]}: what must meet across the shared edges."""
    links = {"track": [], "frame_data": [], "frame_strobe": []}
    for s, d, t, e in fab.internal:
        links["track"].append(frozenset((f"{base.coord(*s)}_{d}_out[{t}]", f"{base.coord(*e)}_{d}_in[{t}]")))
    for name, (width, side) in FRAME.items():
        kind = "frame_data" if name == "FrameData" else "frame_strobe"
        for tile in fab.tiles:
            other = neighbour(fab, tile, side)
            if other:
                links[kind] += [frozenset((f"{base.coord(*tile)}_{name}_O[{i}]", f"{base.coord(*other)}_{name}[{i}]"))
                                for i in range(width)]
    return links


def expected_nets(fab, pins):
    """The expected partition of the fabric's signal pin labels into nets."""
    groups = {frozenset([n]) for n in pins if not base.SUPPLY_PIN.fullmatch(n)}
    pairs = [p for kind in expected_links(fab).values() for p in kind]
    # inside each tile a frame input is the same net as its pass-through output
    pairs += [frozenset((f"{base.coord(*t)}_{n}[{i}]", f"{base.coord(*t)}_{n}_O[{i}]"))
              for t in fab.tiles for n, (w, _) in FRAME.items() for i in range(w)]
    for pair in pairs:
        touching = [g for g in groups if g & pair]
        groups = (groups - set(touching)) | {pair.union(*touching)}
    return groups


def net_groups(ly, pins):
    """Partition the signal pin labels by the metal/via net of the flattened stream under each."""
    flat = ly.dup()
    top = flat.top_cell()
    top.flatten(True)
    l2n = kdb.LayoutToNetlist(kdb.RecursiveShapeIterator(flat, top, []))
    layers = {}
    for number in [m for m, _ in base.METALS] + [v for v, _, _ in VIAS]:
        li = flat.find_layer(number, 0)
        layers[number] = l2n.make_polygon_layer(li if li is not None else flat.layer(number, 0), f"l{number}")
        l2n.connect(layers[number])
    for via, lower, upper in VIAS:
        l2n.connect(layers[lower], layers[via])
        l2n.connect(layers[via], layers[upper])
    l2n.extract_netlist()
    groups, missing = {}, []
    for name, (number, box) in sorted(pins.items()):
        net = l2n.probe_net(layers[number], box.center())
        if net is None:
            missing.append(name)
        else:
            groups.setdefault(net.cluster_id, set()).add(name)
    return {frozenset(g) for g in groups.values()}, missing


def check(ly, fab, tiles):
    """Geometric check of an assembled stream: (findings, report)."""
    findings, placed = [], {}
    pitch, dbu = tiles.pitch, ly.dbu
    top = ly.top_cell()
    if top.name != TOP or dbu != tiles.dbu:
        return [f"top {top.name} / dbu {dbu}: expected {TOP} / {tiles.dbu}"], {}
    if any(not s.is_text() for li in ly.layer_indexes() for s in top.shapes(li).each()):
        findings.append(f"{TOP}: geometry at the fabric top")
    insts = list(top.each_inst())
    if len(insts) != len(fab.tiles):
        findings.append(f"{len(insts)} tile instances, expected {len(fab.tiles)}")
    for inst in insts:
        cell = ly.cell(inst.cell_index)
        m = re.fullmatch(rf"{TILE_CELL}_x(\d+)y(\d+)", cell.name)
        tile = (int(m.group(1)), int(m.group(2))) if m else None
        if tile not in fab.tiles:
            findings.append(f"unexpected cell {cell.name}")
            continue
        origin, tr = fab.origin(tile, *pitch), inst.trans
        problems = base.placement_findings(inst, origin, pitch, dbu)
        if problems:
            findings.extend(problems)
            continue
        if not base.matches_committed_tile(cell, tiles[tile]):
            findings.append(f"{cell.name}: cell hierarchy differs from the committed tile")
        placed[tile] = {"cell": cell, "trans": tr, "pins": base.pin_shapes(ly, cell), "size": pitch,
                        "origin": origin, "prefix": tiles[tile].prefix}
    if set(placed) != set(fab.tiles):
        return findings + ["not every tile is placed"], {}

    # 1. edge contacts: exactly the expected links, square to each other
    links = expected_links(fab)
    kind_of = {pair: kind for kind, pairs in links.items() for pair in pairs}
    joins = []
    for tile, side, other in fab.shared_edges():
        p, q = placed[tile], placed[other]
        axis = "x" if side == "e" else "y"
        at = p["origin"][0] + pitch[0] if axis == "x" else p["origin"][1] + pitch[1]
        for c in base.contacts(ly, p, q, axis, at, round(base.STRIP_UM / dbu)):
            if len(c["a"]) != 1 or len(c["b"]) != 1 or None in c["a"] + c["b"]:
                findings.append(f"unintended contact on {c['layer']} at {c['bbox_um']}: {c['a']} / {c['b']}")
                continue
            a, b = c["a"][0], c["b"][0]
            ba = p["pins"][a][0][1].transformed(p["trans"])
            bb = q["pins"][b][0][1].transformed(q["trans"])
            cross = ("bottom", "top") if axis == "x" else ("left", "right")
            offset = max(abs(getattr(ba, k) - getattr(bb, k)) for k in cross) * dbu
            kind = kind_of.get(frozenset((a, b)), "unintended")
            if kind == "unintended":
                findings.append(f"unintended contact: {a} meets {b}")
            elif offset > base.TOL_UM:
                findings.append(f"{a} joins {b} {offset} um off square")
            joins.append({"pins": [a, b], "kind": kind, "layer": c["layer"], "cross_offset_um": offset})
    joined = [frozenset(j["pins"]) for j in joins]
    for kind, pairs in links.items():
        for pair in pairs:
            if joined.count(pair) != 1:
                findings.append(f"{kind} {' - '.join(sorted(pair))}: {joined.count(pair)} contacts, expected 1")

    # 2. whole-stream connectivity: every signal pin on the net it should be on
    pins = {}
    for p in placed.values():
        for name, shapes in p["pins"].items():
            if not base.SUPPLY_PIN.fullmatch(name):
                layer, box = shapes[0]
                pins[name] = (layer, box.transformed(p["trans"]))
    got, missing = net_groups(ly, pins)
    want = expected_nets(fab, pins)
    findings += [f"{n}: no metal under its label" for n in missing]
    findings += [f"net over pins {sorted(g)} is not one the fabric asks for" for g in sorted(got - want, key=sorted)]
    findings += [f"no net carries exactly {sorted(g)}" for g in sorted(want - got, key=sorted)]

    supply = base.check_supplies(ly, top, fab, placed, pitch, findings)

    # 3. where the four clk pins sit
    box = top.bbox()
    clocks = {}
    for tile, p in sorted(placed.items()):
        name = p["prefix"] + "clk"
        layer, b = p["pins"][name][0]
        b = b.transformed(p["trans"])
        clocks[name] = {"layer": f"{layer}/0", "x_um": round(b.center().x * dbu, 3), "y_um": round(b.center().y * dbu, 3),
                        "on_fabric_edge": b.left == box.left,
                        "on_seam": neighbour(fab, tile, "w") is not None,
                        "routed_in_layout": False}
    report = {
        "links": {k: {"expected": len(v), "joined": sum(1 for p in v if p in joined)} for k, v in links.items()},
        "nets": {"signal_pins": len(pins), "expected": len(want), "found": len(got), "exact": got == want and not missing},
        "unused_strobe_lanes": {f"x{x}": {"bits": "5..19", "nets_with_exact_pins": sum(
            1 for i in range(5, 20)
            if frozenset(f"x{x}y{y}_FrameStrobe{s}[{i}]" for y in (1, 2) for s in ("", "_O")) in got)}
            for x in sorted({t[0] for t in fab.tiles})},
        "clocks": clocks,
        "joins": joins,
        "supply": supply,
    }
    return findings, report


# ------------------------------------------------------------------ main

def self_test(fab, tiles):
    """Each corrupted assembly must be rejected with the named finding."""
    def swap_labels(a, b):
        def corrupt(tile):
            bad = copy.copy(tile)
            bad.layout = tile.layout.dup()
            bad.top = bad.layout.top_cell()
            for li in bad.layout.layer_indexes():
                for s in list(bad.top.shapes(li).each()):
                    if s.is_text() and s.text_string in (a, b):
                        s.text_string = b if s.text_string == a else a
            bad.digest, bad.items = base.geometry_digest(bad.layout, bad.top)
            bad.pins = base.pin_shapes(bad.layout, bad.top)
            return bad
        return corrupt

    ok = True

    def expect(name, findings, needle):
        nonlocal ok
        good = not findings if needle is None else any(needle in f for f in findings)
        print(f"{name}: {'ok' if good else 'UNEXPECTED'} ({len(findings)} findings)")
        ok = ok and good

    clean = base.build(tiles, fab)
    expect("real assembly", check(clean, fab, tiles)[0], None)
    expect("x1y2 displaced 1 dbu in x", check(base.build(tiles, fab, displacements={(1, 2): (1, 0)}), fab, tiles)[0],
           ": origin")
    array = clean.dup()
    target = next(i for i in array.top_cell().each_inst() if i.cell.name.endswith("_x2y2"))
    target.cell_inst = kdb.CellInstArray(target.cell_index, target.trans, kdb.Vector(3 * tiles.pitch[0], 0),
                                         kdb.Vector(0, 0), 2, 1)
    reread = kdb.Layout()
    reread.read_bytes(array.write_bytes(base._DETERMINISTIC))
    expect("two placements in the x2y2 array", check(reread, fab, tiles)[0], "expected a single tile")
    bad = copy.copy(tiles)
    bad.by_tile = dict(tiles.by_tile)
    bad.by_tile[(1, 2)] = swap_labels("FrameStrobe_O[5]", "FrameStrobe_O[6]")(tiles[(1, 2)])
    expect("unused strobe lanes 5 and 6 swapped by pin identity (x1y2)", check(base.build(bad, fab), fab, bad)[0],
           "unintended contact")
    # a Metal2 bar at the fabric top across two strobe pins of x1y2's south edge
    pins = tiles[(1, 2)].pins
    a, b = (pins[f"FrameStrobe[{i}]"][0][1] for i in (7, 8))
    clean.top_cell().shapes(clean.layer(10, 0)).insert(a + b)
    expect("strobe lanes 7 and 8 bridged", check(clean, fab, tiles)[0], "is not one the fabric asks for")
    print("self-test passed" if ok else "self-test failed")
    return 0 if ok else 1


def main(argv):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--record", required=True, help="a layout/tile-cfgmem/records/<id>/ directory")
    ap.add_argument("--out-dir")
    ap.add_argument("--check-tiles", action="store_true")
    ap.add_argument("--self-test", action="store_true")
    a = ap.parse_args(argv)
    grid, coords = base.parse_fabric_grid(FABRIC_CSV)
    tiles = Tiles(coords, a.record)
    fab = base.Fabric(grid, coords, base.parse_tile_wires(TILE_CSV), tiles.ports)
    if a.self_test:
        return self_test(fab, tiles)
    if not a.out_dir:
        ap.error("--out-dir is required")
    os.makedirs(a.out_dir, exist_ok=True)
    if a.check_tiles:
        findings, _ = base.check_tiles(tiles, fab)
        for f in findings:
            print(f)
        print(f"standalone tiles: {'ok' if not findings else 'violations'} ({len(findings)} findings)")
        return 1 if findings else 0

    stream = os.path.join(a.out_dir, TOP + ".gds")
    base.build(tiles, fab).write(stream, base._DETERMINISTIC)
    ly = kdb.Layout()
    ly.read(stream)  # check the stream that was written
    reference = emit_reference(os.path.join(a.out_dir, TOP + ".lvs.v"), fab, tiles)
    findings, report = check(ly, fab, tiles)
    for f in findings:
        print(f)
    print(f"fabric assembly: {'ok' if not findings else 'violations'} ({len(findings)} findings)")
    if report:
        print("links joined: " + ", ".join(f"{k} {v['joined']}/{v['expected']}" for k, v in report["links"].items())
              + f"; nets exact: {report['nets']['exact']}")
    t = tiles[coords[0]]
    box = ly.top_cell().bbox() if not findings else None
    out = {
        "schema_version": 1,
        "tool": "layout/fabric-2x2-cfgmem/assemble.py",
        "klayout_version": klayout.__version__,
        "python_version": sys.version.split()[0],
        "tile": {"record": a.record, "gds_sha256": t.gds_sha256, "netlist_sha256": t.verilog_sha256,
                 "area_um2": round(t.bbox.area() * t.layout.dbu ** 2, 4)},
        "fabric": {"top": TOP, "gds_sha256": base.sha256_file(stream),
                   "bbox_um": base.box_um(box, ly.dbu) if box is not None else None,
                   "area_um2": round(box.area() * ly.dbu ** 2, 4) if box is not None else None,
                   "logic_tiles": [base.coord(*c).upper() for c in coords]},
        "reference": reference,
        "check": {"status": "ok" if not findings else "violations", "findings": findings,
                  # the shape layout/fabric-2x2/erc-links.jq reads
                  "fabric_link_detail": [{"from": f"{base.coord(*s)}_{d}_out[{n}]", "to": f"{base.coord(*e)}_{d}_in[{n}]"}
                                         for s, d, n, e in fab.internal],
                  **report},
    }
    with open(os.path.join(a.out_dir, "assemble.json"), "w") as fh:
        json.dump(out, fh, indent=1)
        fh.write("\n")
    return 1 if findings else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
