#!/usr/bin/env python3
"""LVS negative control: a copy of the joined stream with one cfg wire opened.

Takes the longest routed segment of the net from the routed DEF and removes a
short piece of it from the top cell's own shapes (the macros are untouched).

Usage: open-wire.py <in.gds> <routed.def> <net> <out.gds>
"""
import re
import sys

import klayout.db as kdb

LAYERS = {"Metal2": (10, 0), "Metal3": (30, 0), "Metal4": (50, 0), "Metal5": (67, 0)}
CUT_UM = 1.0

gds, def_path, net, out = sys.argv[1:]
text = open(def_path).read()
units = float(re.search(r"UNITS DISTANCE MICRONS (\d+)", text)[1])
nets = text[re.search(r"^NETS \d+ ;", text, re.M).end():text.index("END NETS")]
name = re.escape(net.replace("[", "\\[").replace("]", "\\]"))
body = re.search(rf"^\s*- {name}\s(.*?);", nets, re.M | re.S)[1]
segments = []
for layer, points in re.findall(r"(?:ROUTED|NEW) (\w+) ((?:\( [^)]*\) ?)+)", body):
    last = None
    for x, y in re.findall(r"\( (\S+) (\S+)(?: \d+)? \)", points):
        here = (last[0] if x == "*" else int(x) / units, last[1] if y == "*" else int(y) / units)
        if last and layer in LAYERS:
            segments.append((abs(here[0] - last[0]) + abs(here[1] - last[1]), layer, last, here))
        last = here
length, layer, a, b = max(segments)
x, y = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
half, wide = CUT_UM / 2, 0.15
if a[1] == b[1]:
    box = kdb.DBox(x - half, y - wide, x + half, y + wide)
else:
    box = kdb.DBox(x - wide, y - half, x + wide, y + half)

ly = kdb.Layout()
ly.read(gds)
top = ly.cell("demo_2x2")
shapes = top.shapes(ly.layer(*LAYERS[layer]))
cut = kdb.Region(box.to_itype(ly.dbu))
hit = [s for s in shapes.each() if not s.is_text() and not (kdb.Region(s.polygon) & cut).is_empty()]
if not hit:
    raise SystemExit(f"{net}: no top-cell shape at ({x}, {y}) on {layer}")
for s in hit:
    rest = kdb.Region(s.polygon) - cut
    shapes.erase(s)
    shapes.insert(rest)
ly.write(out)
print(f"{net}: opened on {layer} at ({x:.3f}, {y:.3f}), segment {length:.3f} um, {len(hit)} shape(s)")
