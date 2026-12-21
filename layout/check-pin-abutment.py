#!/usr/bin/env python3
"""Check a tile's pin placement against the abutment interface of ADR-0006
(issue #190) from a klt place-and-route envelope's pins[].

The tile abuts its neighbours in the LOGIC4 fabric, so a tile's <dir>_out[t]
must sit on the <dir> edge, across the shared edge from the <dir>_in[t] of the
neighbour it drives (the fabric description wires <dir>1BEG to <dir>1END): the
facing pairs are the same-letter pairs
  x(n_out[t]) == x(n_in[t]),  x(s_out[t]) == x(s_in[t])
  y(e_out[t]) == y(e_in[t]),  y(w_out[t]) == y(w_in[t])
and every <dir>_in[t] sits on the edge opposite its letter. With --position the
envelope is also checked against layout/pin-plan.py for that LOGIC4 coordinate
of the 2x2 fabric: every pin on the edge the plan gives it, inside the plan's
range; in particular clk and cfg[*] only on the two edges that face out of the
fabric from that corner, never on a shared edge.

Usage: check-pin-abutment.py [--position x1y1|x1y2|x2y1|x2y2] <place-and-route.json>
         exit 0 ok, 1 violation
       check-pin-abutment.py --self-test [--position ...] <place-and-route.json>
"""
import copy
import importlib.util
import json
import os
import sys

# layout/pin-plan.py: the plan itself, loaded from its hyphenated file name
_spec = importlib.util.spec_from_file_location("pin_plan", os.path.join(os.path.dirname(os.path.abspath(__file__)), "pin-plan.py"))
pin_plan = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(pin_plan)

TRACKS = pin_plan.TRACKS
TOL = 0.005  # um
SUPPLIES = {"VDD", "VSS"}  # the PDN pins klt place-and-route reports beside the ports


def check(env, position=None):
    pins = {p["name"]: p for p in env.get("pins") or []}
    groups = (
        pin_plan.track_constraints()
        if position is None
        else pin_plan.constraints(position)
    )
    plan = {name: group for group in groups for name in group["pins"]}
    errs = []
    for name, group in plan.items():
        p = pins.get(name)
        edge = group["edge"]
        if p is None:
            errs.append(f"{name}: missing from pins[]")
        elif p["edge"] != edge:
            errs.append(f"{name}: on {p['edge']} edge, expected {edge}")
        elif position is not None and group.get("range_um") is not None:
            lo, hi = group["range_um"]
            v = p["x_um"] if edge in ("north", "south") else p["y_um"]
            if not lo <= v <= hi:
                errs.append(
                    f"{name}: at {v} um, outside the plan's {lo}-{hi} um on the {edge} edge"
                )

    for direction, _, axis, _ in pin_plan.TRACK_GROUPS:
        coord = f"{axis}_um"
        for t in range(TRACKS):
            a, b = f"{direction}_out[{t}]", f"{direction}_in[{t}]"
            pa, pb = pins.get(a), pins.get(b)
            if pa and pb and abs(pa[coord] - pb[coord]) > TOL:
                errs.append(f"{a} {coord}={pa[coord]} != {b} {coord}={pb[coord]}")

    if position is not None:
        for name in sorted(pins.keys() - plan.keys() - SUPPLIES):
            errs.append(f"{name}: not in the pin plan")
    return errs


def main(argv):
    self_test = "--self-test" in argv
    position = None
    if "--position" in argv:
        position = argv[argv.index("--position") + 1]
        if position not in pin_plan.POSITIONS:
            print(f"unknown position '{position}' (one of: {' '.join(sorted(pin_plan.POSITIONS))})")
            return 2
    with open(argv[-1]) as fh:
        env = json.load(fh)
    if self_test:
        bad = copy.deepcopy(env)
        for p in bad["pins"]:
            p["edge"], p["x_um"] = "east", 101.955
        shifted = copy.deepcopy(env)
        for p in shifted["pins"]:
            if p["name"] == "n_out[2]":
                p["x_um"] += 1.0
        missing = dict(env, pins=[p for p in env["pins"] if p["name"] != "n_in[0]"])
        # None means any positive finding count is acceptable.
        cases = [
            ("real envelope", env, 0),
            ("all-east", bad, None),
            ("shifted n_out[2]", shifted, None),
            ("missing n_in[0]", missing, 1),
        ]
        if position is not None:
            shared = copy.deepcopy(env)
            shared_edge = pin_plan.OPPOSITE[pin_plan.POSITIONS[position][0]]
            for p in shared["pins"]:
                if p["name"] == "cfg[0]":
                    p["edge"] = shared_edge
            crossed = copy.deepcopy(env)
            for p in crossed["pins"]:
                if p["name"].startswith("n_in"):
                    p["edge"] = "north"
            cases += [
                ("cfg[0] on a shared edge", shared, 1),
                ("n_in on its own-letter edge", crossed, TRACKS),
            ]
        ok = True
        for name, e, expected_count in cases:
            res = check(e, position)
            print(f"{name}: {'FAIL' if res else 'ok'} ({len(res)} findings)")
            matches = (
                bool(res) if expected_count is None else len(res) == expected_count
            )
            if not matches:
                ok = False
        print("self-test passed" if ok else "self-test failed")
        return 0 if ok else 1
    errs = check(env, position)
    for e in errs:
        print(e)
    what = f" for {position.upper()}" if position else ""
    print(f"abutment{what}: " + ("NOT satisfied" if errs else "satisfied"))
    return 1 if errs else 0


sys.exit(main(sys.argv[1:]))
