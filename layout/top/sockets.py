#!/usr/bin/env python3
"""Socket descriptors of the two macros, for `klt lef-abstract`.

Every signal port of the macro's netlist becomes one pin at its stream label
(Metal2 or Metal3); VDD and VSS become pins at their TopMetal labels. Nothing
is placed by hand: names come from the netlist, positions from the stream.

Usage: sockets.py <macro.gds> <netlist.v> <top> <out.socket.json>
"""
import json
import re
import sys

import klayout.db as kdb


def ports(path, top):
    text = open(path).read()
    body = re.search(rf"^module {top}\b.*?^endmodule", text, re.M | re.S)[0]
    out = {}
    for direction, hi, lo, names in re.findall(
            r"^\s*(input|output)\s+(?:\[(\d+):(\d+)\]\s*)?([\w\s,]+?);", body, re.M):
        for name in (n.strip() for n in names.split(",")):
            bits = [f"{name}[{i}]" for i in range(int(lo), int(hi) + 1)] if hi else [name]
            out.update((b, direction.upper()) for b in bits)
    return out


def main(gds, netlist, top, out):
    ly = kdb.Layout()
    ly.read(gds)
    cell = ly.cell(top)
    want = ports(netlist, top)
    found = {}
    supplies = {}
    for li in ly.layer_indexes():
        info = ly.get_info(li)
        if info.datatype != 25:
            continue
        it = cell.begin_shapes_rec(li)
        while not it.at_end():
            shape = it.shape()
            if shape.is_text():
                t = shape.text.transformed(it.trans())
                name, at = t.string, (t.x * ly.dbu, t.y * ly.dbu)
                if name in want and info.layer in (10, 30):
                    found.setdefault(name, []).append((info.layer, at))
                base = re.sub(r"^x\dy\d_", "", name)
                if base in ("VDD", "VSS") and info.layer in (126, 134):
                    supplies.setdefault(base, (info.layer, at))
            it.next()
    missing = sorted(set(want) - set(found))
    many = sorted(n for n, v in found.items() if len(set(v)) > 1)
    if missing or many or set(supplies) != {"VDD", "VSS"}:
        raise SystemExit(f"{top}: missing {missing[:5]}, repeated {many[:5]}, supplies {sorted(supplies)}")
    pins = [{"name": n, "layer": [v[0][0], 25], "metal_layer": [v[0][0], 0], "x": v[0][1][0],
             "y": v[0][1][1], "direction": want[n], "use": "SIGNAL"} for n, v in sorted(found.items())]
    pins += [{"name": n, "layer": [l, 25], "metal_layer": [l, 0], "x": x, "y": y, "direction": "INOUT",
              "use": "POWER" if n == "VDD" else "GROUND"} for n, (l, (x, y)) in sorted(supplies.items())]
    box = cell.bbox().to_dtype(ly.dbu)
    with open(out, "w") as fh:
        json.dump({"schema": "klt.socket/1", "name": top,
                   "outline": {"x0": box.left, "y0": box.bottom, "x1": box.right, "y1": box.top},
                   "pins": pins}, fh, indent=1)
        fh.write("\n")
    print(f"{top}: {len(want)} signal pins, outline {box.width()} x {box.height()}")


main(*sys.argv[1:])
