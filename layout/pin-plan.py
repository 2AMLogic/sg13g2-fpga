#!/usr/bin/env python3
"""Pin plan of the logic tile for abutment in the 2x2 LOGIC4 fabric (issue #190,
ADR-0006): the one place the plan is written, and the source of the four
`layout/requests/positions/<pos>/place-and-route.json` requests.

The plan is the fabric description seen from one tile (rtl/fabric-2x2/fabric.csv,
rtl/common/fabulous/Tile/LOGIC4/LOGIC4.csv; the stamped RTL maps <dir>_out[t] to
<dir>1BEG<t> and <dir>_in[t] to <dir>1END<t>): a tile's <dir>_out[t] drives the
<dir>_in[t] of its <dir> neighbour, so the two must sit on facing edges at the
same coordinate -- the same-letter pairs n_out/n_in, s_out/s_in, e_out/e_in and
w_out/w_in. Every tile therefore carries on each edge one `_out` group of that
edge's letter and one `_in` group of the opposite letter, at the same positions
in every position variant, so any two abutting tiles meet track to track.

`clk` and the 158 `cfg` bits are raw top-level ports of the tile (the routed
tile logic and its exposed cfg interface are kept as stamped), and two
identical copies would short them across every shared edge. They are therefore
placed only on the two edges of each corner position that face out of the
fabric, which makes the tile position-specific: four physical variants, one
per LOGIC4 coordinate of the 2x2 grid.

The PDN is the same in all four positions and is part of the plan because the
abutment depends on it: the TopMetal1 and TopMetal2 straps of VDD and VSS run
to the die bounds, so across a shared edge a strap meets the facing strap of
the same net in the neighbour, at the same coordinate and on the same layer.

Slot grids of OpenROAD's place_pins on this die (102.315 um square at 40 %
utilization): Metal2 pins on the north/south edges sit on every other Metal2
track, x = 0.48 * (2k + 1) um; Metal3 pins on the east/west edges on every
other Metal3 track, y = 0.42 * (2k + 1) um, both from 2.4 and 2.1 um in. A
`range_um` holds a group exactly when it spans the group's slots and no more
(top and left intervals exclude their lower bound, bottom and right their
upper), which is how the track groups below are pinned; the cfg/clk ranges are
left with more slots than pins (94 slots for 80 pins, 109 for 79).

Usage: pin-plan.py --emit     write the four requests (refuses to overwrite
                              a request that differs: edit the plan, not a file)
        pin-plan.py --check   exit 0 when the committed requests are the ones
                              this plan emits, 3 when they drifted
        pin-plan.py --print <pos>   the request on stdout
"""
import json
import os
import sys

#: The LOGIC4 coordinates of the 2x2 core and, for each, its two exterior
#: edges: a corner tile faces out of the fabric on the two edges no neighbour
#: shares (FABulous y grows southward: X1Y1 is the north-west corner).
POSITIONS = {
    "x1y1": ("north", "west"),
    "x2y1": ("north", "east"),
    "x1y2": ("south", "west"),
    "x2y2": ("south", "east"),
}
TRACKS = 4
CFG_BITS = 158
#: The horizontal exterior edge (north or south) carries cfg[0..CFG_ON_HORIZONTAL),
#: the vertical one the rest and clk.
CFG_ON_HORIZONTAL = 80

#: (group, edge of its `_out` half): pins, range. Both halves of a group share
#: one range so they land on the same slots.
TRACK_GROUPS = [
    ("n", "north", "x", [1.0, 5.5]),
    ("s", "south", "x", [5.5, 9.5]),
    ("e", "east", "y", [1.0, 5.0]),
    ("w", "west", "y", [5.0, 8.5]),
]
OPPOSITE = {"north": "south", "south": "north", "east": "west", "west": "east"}

#: Everything of the request that does not depend on the position: the
#: floorplan, the io layers, the clock, the PDN and the seed of the original
#: constrained-pin run (measurements/20261024-tile-pin-placement.md).
#: The PDN is the documented sg13g2 recipe written as explicit straps (a
#: preset takes no straps), with `extend_to_boundary` on the two top metals:
#: its TopMetal1 and TopMetal2 straps are drawn to the die bounds, so two
#: abutting tiles meet strap to strap on every shared edge and each supply is
#: one connected net with no stitch at the fabric level (klayout-tools#9946).
POWER = {
    "power_net": "VDD",
    "ground_net": "VSS",
    "straps": [
        {"layer": "Metal1", "width_um": 0.44, "pitch_um": 7.56, "offset_um": 0, "followpins": True},
        {"layer": "TopMetal1", "width_um": 2.2, "pitch_um": 75.6, "offset_um": 13.6, "spacing_um": 4.0,
         "extend_to_boundary": True},
        {"layer": "TopMetal2", "width_um": 2.2, "pitch_um": 75.6, "offset_um": 13.6, "spacing_um": 4.0,
         "extend_to_boundary": True},
    ],
}
BASE = {
    "engine": "openroad",
    "netlist": "__SYNTH_NETLIST__",
    "hdl_toplevel": "logic_tile_routed",
    "pdk": {"cell_library": "sg13g2_stdcell", "corner": "typ_1p20V_25C"},
    "floorplan": {
        "method": "utilization",
        "utilization_pct": 40,
        "aspect_ratio": 1.0,
        "core_margin_um": 4.0,
        "site": "CoreSite",
    },
    "io": {"layer_h": "Metal3", "layer_v": "Metal2"},
    "constraints": {"clock_port": "clk", "clock_period_ns": 20.0},
    "power": POWER,
    "seed": 1,
    "target_stage": "route",
}

REQUEST_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "requests", "positions")


def bus(prefix, lo, hi):
    return [f"{prefix}[{i}]" for i in range(lo, hi + 1)]


def group(pins, edge, span):
    return {"pins": pins, "edge": edge, "range_um": span, "ordered": True}


def spread(pins, edge, span):
    return {"pins": pins, "edge": edge, "range_um": span}


def track_constraints():
    """Track pin groups common to every tile position."""
    cons = []
    for d, out_edge, _, span in TRACK_GROUPS:
        cons.append(group(bus(f"{d}_out", 0, TRACKS - 1), out_edge, span))
        cons.append(group(bus(f"{d}_in", 0, TRACKS - 1), OPPOSITE[out_edge], span))
    return cons


def constraints(pos):
    """io.pin_constraints of the tile laid out at LOGIC4 coordinate `pos`."""
    horizontal, vertical = POSITIONS[pos]
    cons = track_constraints()
    cfg = bus("cfg", 0, CFG_BITS - 1)
    cons.append(spread(cfg[:CFG_ON_HORIZONTAL], horizontal, [10.08, 99.36]))
    cons.append(spread(cfg[CFG_ON_HORIZONTAL:] + ["clk"], vertical, [8.82, 100.38]))
    return cons


def request(pos):
    """The complete place-and-route request of position `pos`."""
    req = json.loads(json.dumps(BASE))
    req["io"]["pin_constraints"] = constraints(pos)
    return req


def render(req):
    return json.dumps(req, indent=2) + "\n"


def request_path(pos):
    return os.path.join(REQUEST_DIR, pos, "place-and-route.json")


def read_text(path):
    with open(path) as fh:
        return fh.read()


def emit_request(path, req, context=""):
    """Write `req` to a missing `path`; refuse a file that differs. `context`
    qualifies the plan in the refusal. Shared with the tile-cfgmem and loader
    plans. Exclusive creation keeps a concurrently created file intact."""
    want = render(req)
    try:
        with open(path, "x") as fh:
            fh.write(want)
    except FileExistsError:
        if read_text(path) != want:
            raise SystemExit(f"{path} differs from the plan{context}; edit the plan, then remove the "
                             "stale request before --emit writes it again") from None
        return
    print(f"wrote {path}")


def emit():
    for pos in sorted(POSITIONS):
        path = request_path(pos)
        os.makedirs(os.path.dirname(path), exist_ok=True)
        emit_request(path, request(pos))


def check():
    stale = [pos for pos in sorted(POSITIONS)
             if not os.path.exists(request_path(pos)) or read_text(request_path(pos)) != render(request(pos))]
    for pos in stale:
        print(f"{request_path(pos)} is not what layout/pin-plan.py emits")
    print("pin plan: " + ("drifted" if stale else "requests match the plan"))
    return 3 if stale else 0


def main(argv):
    if argv[:1] == ["--emit"]:
        emit()
        return 0
    if argv[:1] == ["--check"]:
        return check()
    if argv[:1] == ["--print"] and len(argv) == 2 and argv[1] in POSITIONS:
        sys.stdout.write(render(request(argv[1])))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
