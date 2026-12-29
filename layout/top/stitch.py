#!/usr/bin/env python3
"""Join the two macros' supplies in the routed top stream, and check the result.

`klt place-and-route` routes the signals on Metal2-Metal5 and merges the two
macro streams; it draws no supply at the top. Both macros bring VDD and VSS to
their die edges on vertical TopMetal1 straps. This adds, in the top cell only,
in the channel between the loader (below) and the fabric (above):

  * one horizontal TopMetal2 bar per supply,
  * a TopMetal1 stub from every strap end of either macro to its supply's bar,
  * at each stub/bar crossing, the TopVia2 array copied from the loader's own
    strap crossings,
  * a VDD and a VSS label on the bars,
  * a top-cell label on each loader pin whose port stays on the pad
    (netlist.AT_PAD).

It then checks that each macro in the output is the committed macro stream,
shape for shape, at its placement.

Usage: stitch.py <routed.gds> <loader.gds> <fabric.gds> <pnr-request.json>
                 <out.gds> [--report FILE] [--cut NET]
  --cut NET   negative control only: leave out the fabric-side stubs of NET
"""
import argparse
import json

import klayout.db as kdb

import netlist

TM1, TV2, TM2, TM2_LABEL = (126, 0), (133, 0), (134, 0), (134, 25)
STRAP_W = 2.2
#: Bar centre lines, um above the loader's top edge.
BAR = {"VSS": 13.0, "VDD": 27.0}


def region(cell, ly, layer):
    return kdb.Region(cell.begin_shapes_rec(ly.layer(*layer))).merged()


def straps(path):
    """(net -> strap x spans at the bottom and top die edge, via array, bbox)."""
    ly = kdb.Layout()
    ly.read(path)
    top = ly.top_cell()
    box = top.bbox()
    tm1, tm2, tv2 = (region(top, ly, layer) for layer in (TM1, TM2, TV2))
    labels = []
    it = top.begin_shapes_rec(ly.layer(*TM2_LABEL))
    while not it.at_end():
        if it.shape().is_text():
            t = it.shape().text.transformed(it.trans())
            name = t.string.split("_")[-1]
            if name in ("VDD", "VSS"):
                labels.append((name, kdb.Point(t.x, t.y)))
        it.next()
    nets = {}
    for name, at in labels:
        probe = kdb.Region(kdb.Box(at.x - 1, at.y - 1, at.x + 1, at.y + 1))
        group = tm2.interacting(probe)
        while True:  # flood the TopMetal1/TopMetal2 mesh through TopVia2
            vias = tv2.interacting(group)
            v1 = tm1.interacting(vias)
            grown = tm2.interacting(tv2.interacting(v1)) + group
            grown.merge()
            if grown.area() == group.area():
                break
            group = grown
        nets[name] = nets.get(name, kdb.Region()) + tm1.interacting(tv2.interacting(group))
    out = {}
    for name, reg in nets.items():
        reg.merge()
        out[name] = sorted({(p.bbox().left, p.bbox().right, p.bbox().bottom, p.bbox().top) for p in reg.each()})
    shared = [s for s in out.get("VDD", []) if s in out.get("VSS", [])]
    if set(out) != {"VDD", "VSS"} or shared:
        raise SystemExit(f"{path}: supplies not two separate strap sets ({sorted(out)}, shared {len(shared)})")
    # One crossing's via array, relative to the crossing centre.
    crossing = next(p for p in (tm1 & tm2).each() if tv2.interacting(kdb.Region(p)).count())
    centre = crossing.bbox().center()
    array = [p.moved(-centre.x, -centre.y) for p in (tv2 & kdb.Region(crossing.bbox())).each()]
    return out, array, box, ly.dbu


def shapes_by_layer(ly, cell):
    out = {}
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        geo = kdb.Region(cell.begin_shapes_rec(li)).merged()
        if not geo.is_empty():
            out[(info.layer, info.datatype)] = geo
    return out


def check_macro(out_ly, out_top, source, x, y):
    """Layers on which the placed macro differs from its committed stream."""
    src = kdb.Layout()
    src.read(source)
    name = src.top_cell().name
    insts = [i for i in out_top.each_inst() if i.cell.name == name]
    if len(insts) != 1:
        raise SystemExit(f"{name}: {len(insts)} instances in the top cell")
    trans = insts[0].trans
    want_at = (round(x / out_ly.dbu), round(y / out_ly.dbu))
    if trans.rot != 0 or trans.is_mirror() or (trans.disp.x, trans.disp.y) != want_at:
        raise SystemExit(f"{name}: placed at {trans}, request says R0 {want_at}")
    a, b = shapes_by_layer(src, src.top_cell()), shapes_by_layer(out_ly, insts[0].cell)
    empty = kdb.Region()
    return sorted(f"{l}/{d}" for l, d in set(a) | set(b) if not (a.get((l, d), empty) ^ b.get((l, d), empty)).is_empty())


def main():
    ap = argparse.ArgumentParser()
    for name in ("routed", "loader", "fabric", "request", "out"):
        ap.add_argument(name)
    ap.add_argument("--report")
    ap.add_argument("--cut", choices=("VDD", "VSS"))
    a = ap.parse_args()
    at = {m["instance"]: (m["x_um"], m["y_um"]) for m in json.load(open(a.request))["macros"]}
    ly = kdb.Layout()
    ly.read(a.routed)
    top = ly.cell("demo_2x2")
    u = lambda um: round(um / ly.dbu)  # noqa: E731

    changed = {"loader": check_macro(ly, top, a.loader, *at["u_loader"]),
               "fabric": check_macro(ly, top, a.fabric, *at["u_fabric"])}
    if any(changed.values()):
        raise SystemExit(f"a macro changed in the merged stream: {changed}")
    for layer in (TM1, TV2, TM2):
        if top.shapes(ly.layer(*layer)).size():
            raise SystemExit(f"the routed top already has shapes on {layer}; the stitch would not be alone there")

    loader, array, lbox, dbu = straps(a.loader)
    fabric, _, fbox, fdbu = straps(a.fabric)
    assert dbu == fdbu == ly.dbu
    lx, ly0 = (u(v) for v in at["u_loader"])
    fx, fy0 = (u(v) for v in at["u_fabric"])
    ltop, fbottom = ly0 + lbox.top, fy0 + fbox.bottom
    half = u(STRAP_W / 2)
    report = {"channel_um": [ltop * ly.dbu, fbottom * ly.dbu], "bars": {}, "cut": a.cut}
    for net, offset in BAR.items():
        y = ltop + u(offset)
        if y + half >= fbottom:
            raise SystemExit("the channel is too narrow for the supply bars")
        lower = [(lx + l, lx + r, ltop) for l, r, _, t in loader[net] if t == lbox.top]
        upper = [(fx + l, fx + r, fbottom) for l, r, b, _ in fabric[net] if b == fbox.bottom]
        if a.cut == net:
            upper = []
        ends = lower + upper
        x0, x1 = min(e[0] for e in ends), max(e[1] for e in ends)
        top.shapes(ly.layer(*TM2)).insert(kdb.Box(x0, y - half, x1, y + half))
        for l, r, edge in ends:
            top.shapes(ly.layer(*TM1)).insert(kdb.Box(l, min(edge, y - half), r, max(edge, y + half)))
            for via in array:
                top.shapes(ly.layer(*TV2)).insert(via.moved((l + r) // 2, y))
        top.shapes(ly.layer(*TM2_LABEL)).insert(kdb.Text(net, kdb.Trans(kdb.Vector(x0 + half, y))))
        report["bars"][net] = {"y_um": y * ly.dbu, "x_um": [x0 * ly.dbu, x1 * ly.dbu],
                               "loader_stubs": len(lower), "fabric_stubs": len(upper)}
        if not lower or (not upper and a.cut != net):
            raise SystemExit(f"{net}: {len(lower)} loader and {len(upper)} fabric strap ends")
    # Ports on the loader's pads: its own pin labels, repeated in the top cell.
    src = kdb.Layout()
    src.read(a.loader)
    pads = {}
    for li in src.layer_indexes():
        info = src.get_info(li)
        if info.datatype != 25:
            continue
        for s in src.top_cell().shapes(li).each():
            if s.is_text() and s.text.string.split("[")[0] in netlist.AT_PAD:
                pads[s.text.string] = (info.layer, info.datatype, s.text.trans.disp.x + lx, s.text.trans.disp.y + ly0)
    if len(pads) != 32:
        raise SystemExit(f"{len(pads)} pad ports found on the loader, expected 32")
    for name, (layer, datatype, x, y) in sorted(pads.items()):
        top.shapes(ly.layer(layer, datatype)).insert(kdb.Text(name, kdb.Trans(kdb.Vector(x, y))))
    report["pad_ports"] = {n: [x * ly.dbu, y * ly.dbu] for n, (_, _, x, y) in sorted(pads.items())}
    opt = kdb.SaveLayoutOptions()
    opt.gds2_write_timestamps = False
    ly.write(a.out, opt)
    report["macros_unchanged"] = True
    if a.report:
        with open(a.report, "w") as fh:
            json.dump(report, fh, indent=1)
            fh.write("\n")
    print(json.dumps({k: v for k, v in report.items() if k != "pad_ports"}))


main()
