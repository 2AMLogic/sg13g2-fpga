#!/usr/bin/env python3
"""Planted faults for the latch fabric's DRC, LVS, supply and frame-lane checks (issue
#248). Every output is scratch: never a layout or netlist of record.

  controls.py drc    IN.gds OUT.gds          a 0.05 um wide Metal3 sliver beside the fabric
  controls.py supply IN.gds OUT.gds ASM.json cut every VDD TopMetal2 crossing of the X1|X2 seam,
                                             which splits VDD into a west and an east island
  controls.py lanes  IN.gds OUT.gds          exchange both ends and routed net names of FrameData lanes 0 and 1
  controls.py lvs    IN.lvs.v OUT.lvs.v      exchange the D nets of two latches of X2Y1
"""
import json
import re
import sys

mode, src, dst = sys.argv[1:4]

if mode == "lvs":
    text = open(src).read()
    cells = [re.search(rf"x2y1_u_store__{n}_ \(\n\s*\.D\(([^()]+)\)", text) for n in ("000", "001")]
    a, b = (m.span(1) for m in cells)
    if not a[1] < b[0] or cells[0][1] == cells[1][1]:
        raise SystemExit("lvs control: expected two latches in order on two different nets")
    open(dst, "w").write(text[:a[0]] + cells[1][1] + text[a[1]:b[0]] + cells[0][1] + text[b[1]:])
    print(f"exchanged D of x2y1_u_store__000_ ({cells[0][1]}) and __001_ ({cells[1][1]})")
    raise SystemExit(0)

import klayout.db as kdb  # noqa: E402  (the lvs mode needs no KLayout)

ly = kdb.Layout()
ly.read(src)
top = ly.cell("fabric_2x2")
if mode == "drc":
    top.shapes(ly.layer(30, 0)).insert(kdb.DBox(-5.0, 10.0, -4.95, 12.0))
    print("planted a 0.05 x 2.0 um Metal3 box at (-5.0, 10.0) um")
elif mode == "lanes":
    # Permute both ends in every tile. The external pin groups still match,
    # but the physical D pins now see the opposite row-data lane.
    for inst in top.each_inst():
        tile = inst.cell
        coord = tile.name.rsplit("_", 1)[1]
        swap = {f"{coord}_FrameData{end}[{i}]": f"{coord}_FrameData{end}[{1 - i}]"
                for end in ("", "_O") for i in (0, 1)}
        for layer in ly.layer_indexes():
            for shape in list(tile.shapes(layer).each()):
                if shape.is_text() and shape.text_string in swap:
                    shape.text_string = swap[shape.text_string]
                net = shape.property(1)  # DEF net name on routed shapes
                if net in swap:
                    shape.set_property(1, swap[net])
    print("exchanged FrameData[0] and [1] pin labels and DEF net names on all four tiles")
elif mode == "supply":
    asm = json.load(open(sys.argv[4]))
    cuts = [(e["at_um"], c["span_um"]) for e in asm["check"]["supply"]["shared_edges"] if e["axis"] == "x"
            for c in e["contacts"] if c["net"] == "VDD" and c["layer"] == "134/0"]
    if not cuts:
        raise SystemExit("supply control: no VDD TopMetal2 crossing to cut")
    top.flatten(True)
    li = ly.find_layer(134, 0)
    texts = [s.text for s in top.shapes(li).each() if s.is_text()]
    metal = kdb.Region(top.shapes(li))
    for at, (y0, y1) in cuts:
        cut = kdb.Region(kdb.DBox(at - 0.5, y0 - 0.1, at + 0.5, y1 + 0.1).to_itype(ly.dbu))
        if (metal & cut).is_empty():
            raise SystemExit(f"supply control: nothing to cut at x={at}, y={y0}..{y1}")
        metal -= cut
        print(f"cut TopMetal2 VDD at x={at} um, y={y0}..{y1} um")
    top.shapes(li).clear()
    top.shapes(li).insert(metal)
    for t in texts:
        top.shapes(li).insert(t)
else:
    raise SystemExit(__doc__)
ly.write(dst)
