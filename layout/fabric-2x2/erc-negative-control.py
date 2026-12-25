#!/usr/bin/env python3
"""Negative control for the fabric ERC (issue #220): write a scratch copy of the
assembled fabric with TopMetal2 VDD strap crossings of the X1|X2 seam removed.

Cutting both crossings splits VDD into a west and an east island, which
`klt erc` with requests/erc-spec.json must report. Cutting one leaves VDD
joined through the other three shared edges. The output is scratch: never
commit it as the fabric.

  python erc-negative-control.py IN.gds OUT.gds [--crossings 1|2]
"""
import argparse

import klayout.db as kdb

SEAM_UM = 102.315
# y extent of the VDD strap on each row of tiles (south row first), um
VDD_Y_UM = ((26.26, 28.46), (128.575, 130.775))
CUT_HALF_UM = 0.5

ap = argparse.ArgumentParser()
ap.add_argument("gds_in")
ap.add_argument("gds_out")
ap.add_argument("--crossings", type=int, choices=(1, 2), default=2)
a = ap.parse_args()

ly = kdb.Layout()
ly.read(a.gds_in)
top = ly.cell("fabric_2x2")
top.flatten(True)
li = ly.find_layer(134, 0)
texts = [s.text for s in top.shapes(li).each() if s.is_text()]
metal = kdb.Region(top.shapes(li))
for y0, y1 in VDD_Y_UM[: a.crossings]:
    cut = kdb.DBox(SEAM_UM - CUT_HALF_UM, y0 - 0.1, SEAM_UM + CUT_HALF_UM, y1 + 0.1).to_itype(ly.dbu)
    if (metal & kdb.Region(cut)).is_empty():
        raise SystemExit(f"no TopMetal2 at the seam for y {y0}..{y1} um: nothing to cut")
    metal -= kdb.Region(cut)
top.shapes(li).clear()
top.shapes(li).insert(metal)
for t in texts:
    top.shapes(li).insert(t)
ly.write(a.gds_out)
