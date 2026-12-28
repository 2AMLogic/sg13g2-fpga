#!/usr/bin/env python3
"""Check each routed LOGIC4 top-cell bounding box against ADR-0007."""

import argparse
from math import isclose
from pathlib import Path

import klayout.db as kdb


SIDE_UM = 102.315


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("record", type=Path, help="directory containing the four position records")
    args = parser.parse_args()
    passed = True
    for position in ("x1y1", "x1y2", "x2y1", "x2y2"):
        gds = args.record / position / "logic_tile_routed.gds"
        layout = kdb.Layout()
        try:
            layout.read(str(gds))
        except RuntimeError as error:
            print(f"{position} FAIL: {error}")
            passed = False
            continue

        tops = layout.top_cells()
        if len(tops) != 1 or tops[0].name != "logic_tile_routed":
            print(f"{position} FAIL: expected one logic_tile_routed top cell, got {[t.name for t in tops]}")
            passed = False
            continue

        box = tops[0].bbox()
        width = box.width() * layout.dbu
        height = box.height() * layout.dbu
        # Allow only floating-point roundoff in the conversion to micrometres.
        matches = all(isclose(side, SIDE_UM, rel_tol=1e-15) for side in (width, height))
        result = "PASS" if matches else f"FAIL (expected {SIDE_UM} × {SIDE_UM} µm)"
        print(f"{position} {width:.15g} × {height:.15g} µm  {result}")
        if not matches:
            passed = False
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
