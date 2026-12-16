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
LETTER_EDGE = {"n": "north", "s": "south", "e": "east", "w": "west"}
OPPOSITE = {"north": "south", "south": "north", "east": "west", "west": "east"}
SUPPLIES = ("VDD", "VSS")  # the PDN pins klt place-and-route reports beside the ports
# (facing pins, coordinate that must match): same-letter pairs
PAIRS = [("n_out", "n_in", "x_um"), ("s_out", "s_in", "x_um"), ("e_out", "e_in", "y_um"), ("w_out", "w_in", "y_um")]


def check(env, position=None):
    pins = {p["name"]: p for p in env.get("pins") or []}
    errs = []
    for d, edge in LETTER_EDGE.items():
        for io in ("out", "in"):
            for t in range(TRACKS):
                n = f"{d}_{io}[{t}]"
                want = edge if io == "out" else OPPOSITE[edge]
                if n not in pins:
                    errs.append(f"{n}: missing from pins[]")
                elif pins[n]["edge"] != want:
                    errs.append(f"{n}: on {pins[n]['edge']} edge, expected {want}")
    for a, b, c in PAIRS:
        for t in range(TRACKS):
            pa, pb = pins.get(f"{a}[{t}]"), pins.get(f"{b}[{t}]")
            if pa and pb and abs(pa[c] - pb[c]) > TOL:
                errs.append(f"{a}[{t}] {c}={pa[c]} != {b}[{t}] {c}={pb[c]}")
    if position is not None:
        plan = {name: (c["edge"], c.get("range_um")) for c in pin_plan.constraints(position) for name in c["pins"]}
        for name, (edge, span) in sorted(plan.items()):
            p = pins.get(name)
            if p is None:
                errs.append(f"{name}: missing from pins[]")
                continue
            if p["edge"] != edge:
                errs.append(f"{name}: on {p['edge']} edge, the plan puts it on {edge}")
            elif span is not None:
                lo, hi = span
                v = p["x_um"] if edge in ("north", "south") else p["y_um"]
                if not lo <= v <= hi:
                    errs.append(f"{name}: at {v} um, outside the plan's {lo}-{hi} um on the {edge} edge")
        for name, p in sorted(pins.items()):
            if name not in plan and name not in SUPPLIES:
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
    env = json.load(open(argv[-1]))
    errs = check(env, position)
    if self_test:
        # Negative cases, each of which must be rejected: every pin on one edge, one
        # shifted facing pin, and -- with a position -- a configuration bit moved
        # onto a shared edge and an input group on its own-letter edge (the plan
        # issue #190 retires). The real envelope must pass.
        bad = copy.deepcopy(env)
        for p in bad["pins"]:
            p["edge"], p["x_um"] = "east", 101.955
        shifted = copy.deepcopy(env)
        for p in shifted["pins"]:
            if p["name"] == "n_out[2]":
                p["x_um"] += 1.0
        cases = [("real envelope", env, position), ("all-east", bad, position), ("shifted n_out[2]", shifted, position)]
        if position is not None:
            shared = copy.deepcopy(env)
            shared_edge = OPPOSITE[pin_plan.POSITIONS[position][0]]
            for p in shared["pins"]:
                if p["name"] == "cfg[0]":
                    p["edge"] = shared_edge
            crossed = copy.deepcopy(env)
            for p in crossed["pins"]:
                if p["name"].startswith("n_in"):
                    p["edge"] = "north"
            cases += [("cfg[0] on a shared edge", shared, position), ("n_in on its own-letter edge", crossed, position)]
        ok = True
        for name, e, pos in cases:
            res = check(e, pos)
            want_bad = name != "real envelope"
            print(f"{name}: {'FAIL' if res else 'ok'} ({len(res)} findings)")
            if bool(res) != want_bad:
                ok = False
        print("self-test passed" if ok else "self-test failed")
        return 0 if ok else 1
    for e in errs:
        print(e)
    what = f" for {position.upper()}" if position else ""
    print(f"abutment{what}: " + ("NOT satisfied" if errs else "satisfied"))
    return 1 if errs else 0


sys.exit(main(sys.argv[1:]))
