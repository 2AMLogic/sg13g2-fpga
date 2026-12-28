#!/usr/bin/env python3
"""Pin plan of the experimental tile with in-tile configuration storage for an
interior position of a 3x3 or 4x4 fabric (issue #239), and the source of
`requests/place-and-route.json`.

The trial tile is `rtl/experimental/logic_tile_cfg_latch.v`: the stamped
`logic_tile_routed` with its 158 configuration bits held in frame latches
inside the tile, so no `cfg[*]` port exists and no edge has to face out of the
fabric. What the tile exposes instead is the FABulous frame interface of its
generated tile (FrameData from the west, FrameStrobe from the south, both
passed on to the east and the north for the next tile of the row and the
column), one `clk`, and the tracks.

The track groups are those of the 2x2 pin plan (`layout/pin-plan.py`,
ADR-0006 decision 1), imported from that file: on each edge one `_out` group
of the edge's letter and one `_in` group of the opposite letter, in the same
slots as every position variant of the baseline tile, so the trial tile meets
the baseline's track plan edge for edge. The frame groups take the edge
lengths the baseline gave `cfg[*]`: the vertical edges beyond 8.82 um, the
horizontal ones beyond 10.08 um. The baseline's corner tile put 79 pins there
on the vertical exterior edge and 80 on the horizontal one; the trial puts
32 (FrameData) and clk on the west, 32 (FrameData_O) on the east, 20
(FrameStrobe) on the south and 20 (FrameStrobe_O) on the north. Every edge
carries tracks, so the plan is one for every position, interior or not.

The floorplan, the io layers, the clock, the PDN and the seed are the
baseline's (`layout/pin-plan.py` BASE): the die follows the mapped cell area at
the same 40 % utilization target, core margin and site, so the trial die is
comparable with the baseline's and larger by exactly what the storage adds.

Usage: pin-plan.py --emit     write requests/place-and-route.json (refuses to
                              overwrite a request that differs: edit the plan,
                              not a file)
        pin-plan.py --check   exit 0 when the committed request is the one this
                              plan emits, 3 when it drifted
        pin-plan.py --print   the request on stdout
"""
import importlib.util
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def load_tile_pin_plan():
    spec = importlib.util.spec_from_file_location(
        "tile_pin_plan", os.path.join(HERE, os.pardir, "pin-plan.py"))
    mod = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(mod)
    return mod


tile = load_tile_pin_plan()

TOP = "logic_tile_cfg_latch"
FRAME_BITS = 32
FRAMES = 20

#: (pins, edge, range): the frame interface of the FABulous generated tile,
#: seen from one tile. FrameData enters from the west and FrameStrobe from the
#: south; the ranges are the baseline's cfg ranges (layout/pin-plan.py). Each
#: frame signal enters on one edge and leaves on the opposite one in the same
#: range and the same order, so two abutting copies of this one tile meet
#: FrameData_O[i] with FrameData[i] and FrameStrobe_O[i] with FrameStrobe[i]
#: at one coordinate, as the baseline's track pairs meet, and the frame chain
#: is continuous over a fabric without a wire between tiles.
#:
#: Each range holds exactly its group's slots and no more, which is how the
#: baseline pins its track groups: on the vertical edges the slot grid is
#: y = 0.42 * (2k + 1) um (0.84 um apart) and the 8 track pins take the slots
#: up to 7.98, so FrameData takes 8.82 .. 34.86 and clk 35.7; on the
#: horizontal edges x = 0.48 * (2k + 1) um (0.96 um apart), the tracks take
#: up to 9.12 and FrameStrobe 10.08 .. 28.32. A range bound sits between two
#: slots, so whichever end OpenROAD's range excludes, the same slots fall in.
FRAME_GROUPS = [
    (tile.bus("FrameData", 0, FRAME_BITS - 1), "west", [8.4, 35.28]),
    (tile.bus("FrameData_O", 0, FRAME_BITS - 1), "east", [8.4, 35.28]),
    (tile.bus("FrameStrobe", 0, FRAMES - 1), "south", [9.6, 28.8]),
    (tile.bus("FrameStrobe_O", 0, FRAMES - 1), "north", [9.6, 28.8]),
]
#: clk alone, above the frame group of the west edge (the baseline put clk on
#: the same edge as its vertical cfg group); a range of its own so the frame
#: groups keep one count and one slot sequence on both facing edges.
CLK_GROUP = (["clk"], "west", [35.28, 36.12])


def constraints():
    cons = tile.track_constraints()
    for pins, edge, span in FRAME_GROUPS + [CLK_GROUP]:
        cons.append(tile.group(pins, edge, span))
    return cons


def request():
    req = json.loads(json.dumps(tile.BASE))
    req["hdl_toplevel"] = TOP
    req["io"]["pin_constraints"] = constraints()
    return req


def render(req):
    return json.dumps(req, indent=2) + "\n"


def request_path():
    return os.path.join(HERE, "requests", "place-and-route.json")


def read_text(path):
    with open(path) as fh:
        return fh.read()


def emit():
    path = request_path()
    want = render(request())
    if os.path.exists(path) and read_text(path) != want:
        raise SystemExit(f"{path} differs from the plan; edit the plan, then remove the "
                         "stale request before --emit writes it again")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    if not os.path.exists(path):
        with open(path, "w") as fh:
            fh.write(want)
        print(f"wrote {path}")


def check():
    ok = os.path.exists(request_path()) and read_text(request_path()) == render(request())
    if not ok:
        print(f"{request_path()} is not what layout/tile-cfgmem/pin-plan.py emits")
    print("pin plan: " + ("drifted" if not ok else "request matches the plan"))
    return 0 if ok else 3


def main(argv):
    if argv[:1] == ["--emit"]:
        emit()
        return 0
    if argv[:1] == ["--check"]:
        return check()
    if argv[:1] == ["--print"]:
        sys.stdout.write(render(request()))
        return 0
    print(__doc__)
    return 2


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
