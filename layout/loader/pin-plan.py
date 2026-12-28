#!/usr/bin/env python3
"""Pin plan of the configuration loader `cfg_loader` (issue #234): the one
place the plan is written, and the source of `requests/place-and-route.json`.

The loader holds the 632 configuration bits of the 2x2 LOGIC4 fabric and
drives them onto the tiles' raw `cfg` ports (ADR-0006). The fabric spreads
those ports over all four of its exterior edges: each corner tile carries
cfg[0..79] on its horizontal exterior edge and cfg[80..157] beside `clk` on
its vertical one, so the fabric has 160 on the north, 160 on the south, 156
on the west and 156 on the east. One macro beside the fabric cannot face all
four edges. The plan therefore gives the loader the fabric's own per-tile
shape, seen from beside it:

  * the loader sits south of the fabric, its north edge toward the fabric's
    south edge; each tile's two bus halves leave the loader on two adjacent
    edges, 80 bits on a horizontal edge and 78 on a vertical one, exactly as
    they enter the tile;
  * the loader's north edge carries the south-row tiles (x1y2, x2y2 cfg[0..79])
    straight into the fabric's south edge; its west and east edges carry the
    west and east columns' cfg[80..157] (x1*, x2*) for the run up the fabric's
    sides; its south edge, the one away from the fabric, carries the north-row
    tiles (x1y1, x2y1 cfg[0..79]) whose wires must pass the loader itself, and
    the stream port (`clk`, `rst_n`, `word_valid`, `word`, `loaded`, `error`),
    which the fabric does not need near it.

That is the fabric's distribution mirrored north-to-south: a wire bundle for
tile T never leaves the loader on an edge whose fabric-side neighbour is not
T's, and no tile's bus is split across non-adjacent loader edges. Within a
group the bits are ordered along the edge, so a bundle is monotone. What the
plan leaves to the joining step: the loader die is wider than the fabric
(about 1.3 to 2x), so only its north edge can lie along a fabric edge; the
west, east and south edges' wires route around on the upper metals, and the
south edge's pass the loader. Nothing here is joined: the loader is laid out
alone, and the plan only fixes where each bus leaves it.

Edge coordinates follow klt place-and-route: `range_um` is the offset along
the edge from its west (north/south) or south (west/east) end. The loader
die is not known until the floorplan, so the ranges are fractions of an
estimate from the mapped cell area (the #229 `synthesize.json`) and the
requested utilization, shrunk 6 % for the row and site snapping OpenROAD
does; a die that comes out larger only leaves the far corner of an edge free.
Slot pitch on this deck is about 0.96 um on north/south (Metal2) and 0.84 um
on west/east (Metal3); the ranges hold the groups with room to spare down to
the smallest die the sweep tries.

Usage: pin-plan.py --emit <util>   write requests/place-and-route.json for
                                   that utilization pct (refuses to overwrite
                                   a request that differs)
        pin-plan.py --check        exit 0 when the committed request is what
                                   this plan emits for its own utilization, 3
                                   when it drifted
        pin-plan.py --print <util> the request on stdout
"""
import json
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(os.path.dirname(HERE))

#: The four LOGIC4 tiles, each with the loader edge of its horizontal half
#: (cfg[0..79], the tile's own horizontal exterior edge) and of its vertical
#: half (cfg[80..157]). The loader is south of the fabric: see the module
#: docstring.
TILES = {
    "x1y1": ("south", "west"),
    "x2y1": ("south", "east"),
    "x1y2": ("north", "west"),
    "x2y2": ("north", "east"),
}
CFG_BITS = 158
CFG_ON_HORIZONTAL = 80
#: The stream port, on the south (far) edge, west end, in this order.
STREAM = ["clk", "rst_n", "word_valid"] + [f"word[{i}]" for i in range(32)] + ["loaded"] + [
    f"error[{i}]" for i in range(4)]

#: Mapped cell area of cfg_loader (issue #229), read from the committed
#: envelope so the estimate follows the netlist, not a copied number.
AREA_ENVELOPE = os.path.join(REPO, "measurements", "20261228-fabric-2x2-loader", "synthesize.json")
MARGIN_UM = 4.0
#: OpenROAD snaps the core to rows and sites, which makes the die a little
#: smaller than area / utilization; the tile at 40 % came out at 41.9 %.
SNAP_SHRINK = 0.94

#: The stream-source and reset timing model (issue #237, layout/loader/README.md
#: "Timing"). `word`, `word_valid` and the deassertion of `rst_n` arrive at the
#: loader's pins no earlier than INPUT_EARLIEST_NS and no later than
#: INPUT_LATEST_NS after the rising edge of `clk` at its pin. `klt
#: place-and-route` takes one scalar input delay, so hold repair is given the
#: earliest arrival (the hold-limiting bound); requests/sta.json applies both.
INPUT_EARLIEST_NS = 0.0
INPUT_LATEST_NS = 10.0
OUTPUT_DELAY_NS = 0.0
#: Slack `repair_timing` leaves at the repair corner (typ, placement parasitics).
HOLD_MARGIN_NS = 0.1
#: Without a fanout limit `repair_design` leaves the port-driven `rst_n` net (866
#: RESET_B pins) as one net, and hold repair then drives all of it from a single
#: buffer, over its max-capacitance limit. The limit makes it a buffer tree.
MAX_FANOUT = 32

#: Everything else is the tile flow's request form (layout/pin-plan.py BASE):
#: the floorplan method, site, io layers, clock, seed and the PDN recipe with
#: `extend_to_boundary` on the top metals.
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
    "hdl_toplevel": "cfg_loader",
    "pdk": {"cell_library": "sg13g2_stdcell", "corner": "typ_1p20V_25C"},
    "floorplan": {
        "method": "utilization",
        "aspect_ratio": 1.0,
        "core_margin_um": MARGIN_UM,
        "site": "CoreSite",
    },
    "io": {"layer_h": "Metal3", "layer_v": "Metal2"},
    "constraints": {"clock_port": "clk", "clock_period_ns": 20.0,
                    "input_delay_ns": INPUT_EARLIEST_NS, "output_delay_ns": OUTPUT_DELAY_NS,
                    "hold_margin_ns": HOLD_MARGIN_NS, "max_fanout": MAX_FANOUT},
    "power": POWER,
    # requests/eco.json names instances of this seed's layout.
    "seed": 3,
    # One pass (the default) leaves a net over its antenna limit at this density.
    "max_antenna_repair_iterations": 5,
    "target_stage": "route",
}

REQUEST_PATH = os.path.join(HERE, "requests", "place-and-route.json")


def die_side_um(utilization_pct):
    """Estimated loader die side for a utilization target, shrunk for snapping."""
    with open(AREA_ENVELOPE) as fh:
        area = json.load(fh)["area_um2"]
    return (math.sqrt(area / (utilization_pct / 100.0)) + 2 * MARGIN_UM) * SNAP_SHRINK


def bus(prefix, lo, hi):
    return [f"{prefix}[{i}]" for i in range(lo, hi + 1)]


def ordered(pins, edge, span):
    return {"pins": pins, "edge": edge, "range_um": [round(v, 2) for v in span], "ordered": True}


def constraints(utilization_pct):
    """io.pin_constraints of the loader at a utilization target."""
    d = die_side_um(utilization_pct)
    lo, mid, hi = MARGIN_UM, d / 2, d - MARGIN_UM
    cons = []
    # Stream port at the west end of the south edge (39 pins, 0.96 um slots).
    stream_end = lo + 46.0
    cons.append(ordered(STREAM, "south", [lo, stream_end]))
    # Horizontal halves: the south-row tiles face the fabric from the loader's
    # north edge, the north-row tiles share the south edge after the stream.
    # The split of the south edge sits east of center so both 80-bit groups fit
    # on the smallest die tried.
    for edge, tiles, split in (("north", ("x1y2", "x2y2"), mid), ("south", ("x1y1", "x2y1"), None)):
        if split is None:
            first_lo, first_hi = stream_end + 2.0, lo + 0.62 * (hi - lo)
        else:
            first_lo, first_hi = lo, split - 1.0
        cons.append(ordered(bus(f"{tiles[0]}_cfg", 0, CFG_ON_HORIZONTAL - 1), edge, [first_lo, first_hi]))
        cons.append(ordered(bus(f"{tiles[1]}_cfg", 0, CFG_ON_HORIZONTAL - 1), edge, [first_hi + 2.0, hi]))
    # Vertical halves: on the west and east edges the north tile is at the
    # north end, as on the fabric's own west and east edges.
    for edge, tiles in (("west", ("x1y1", "x1y2")), ("east", ("x2y1", "x2y2"))):
        cons.append(ordered(bus(f"{tiles[0]}_cfg", CFG_ON_HORIZONTAL, CFG_BITS - 1), edge, [mid + 1.0, hi]))
        cons.append(ordered(bus(f"{tiles[1]}_cfg", CFG_ON_HORIZONTAL, CFG_BITS - 1), edge, [lo, mid - 1.0]))
    return cons


def request(utilization_pct):
    req = json.loads(json.dumps(BASE))
    req["floorplan"]["utilization_pct"] = utilization_pct
    req["io"]["pin_constraints"] = constraints(utilization_pct)
    return req


def render(req):
    return json.dumps(req, indent=2) + "\n"


def read_text(path):
    with open(path) as fh:
        return fh.read()


def emit(utilization_pct):
    want = render(request(utilization_pct))
    if os.path.exists(REQUEST_PATH) and read_text(REQUEST_PATH) != want:
        raise SystemExit(f"{REQUEST_PATH} differs from the plan at {utilization_pct} %; remove the stale "
                         "request before --emit writes it again")
    if not os.path.exists(REQUEST_PATH):
        with open(REQUEST_PATH, "w") as fh:
            fh.write(want)
        print(f"wrote {REQUEST_PATH}")


def sta_problems():
    """requests/sta.json must apply the timing model declared above."""
    with open(os.path.join(HERE, "requests", "sta.json")) as fh:
        cons = json.load(fh)["constraints"]
    ports = ["rst_n", "word_valid"] + bus("word", 0, 31)
    want = {p: {"min_ns": INPUT_EARLIEST_NS, "max_ns": INPUT_LATEST_NS} for p in ports}
    problems = []
    if cons.get("input_delays") != want:
        problems.append("requests/sta.json input_delays differ from the timing model")
    if "input_delay_ns" in cons or cons.get("output_delay_ns") != OUTPUT_DELAY_NS:
        problems.append("requests/sta.json scalar I/O delays differ from the timing model")
    return problems


def check():
    if not os.path.exists(REQUEST_PATH):
        print(f"{REQUEST_PATH} is missing")
        return 3
    util = json.loads(read_text(REQUEST_PATH))["floorplan"]["utilization_pct"]
    if read_text(REQUEST_PATH) != render(request(util)):
        print(f"{REQUEST_PATH} is not what layout/loader/pin-plan.py emits for {util} %")
        return 3
    for problem in sta_problems():
        print(problem)
        return 3
    print(f"pin plan: requests match the plan ({util} % utilization)")
    return 0


def utilization(value):
    try:
        pct = float(value)
    except ValueError:
        raise SystemExit(f"not a utilization: {value}")
    if not 0 < pct < 100:
        raise SystemExit(f"utilization out of range: {value}")
    return int(pct) if pct.is_integer() else pct


def main(argv):
    if argv[:1] == ["--emit"] and len(argv) == 2:
        emit(utilization(argv[1]))
        return 0
    if argv == ["--check"]:
        return check()
    if argv[:1] == ["--print"] and len(argv) == 2:
        sys.stdout.write(render(request(utilization(argv[1]))))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
