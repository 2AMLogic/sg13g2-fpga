#!/usr/bin/env python3
"""The trial tile's timing constraints in one place (issue #249).

Builds the `klt sta` requests of the latch tile (logic_tile_cfg_latch) and of
the present tile (logic_tile_routed) under the same clk constraints, and reads
the limits back from their envelopes. The reasoning and the values are in
layout/tile-cfgmem/timing.md.

  --emit          write requests/sta.json and requests/sta-baseline.json
  --check         exit 3 if a committed request differs
  --probe NAME    print one of the latch tile's probe requests (PROBES)
  --report DIR    print the limits and the delay comparison from the envelopes
                  in a record directory; exit 4 if an expectation fails
"""
import argparse
import json
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
CORNERS = ["slow_1p08V_125C", "typ_1p20V_25C", "fast_1p32V_m40C"]
CLK_PERIOD_NS = 20.0      # layout/timing-period.md, unchanged
STROBE_WIDTH_NS = 10.0    # FrameStrobe high time
DATA_HOLD_NS = 5.0        # FrameData held this long after the strobe falls
FRAME_BITS, FRAMES, USED_FRAMES, LATCHES = 32, 20, 5, 158
TRACKS = [f"{s}_in[{i}]" for s in "nesw" for i in range(4)]
OUTPUTS = [f"{s}_out[{i}]" for s in "nesw" for i in range(4)]
DATA = [f"FrameData[{i}]" for i in range(FRAME_BITS)]
STROBES = [f"FrameStrobe[{i}]" for i in range(FRAMES)]

# Keyword arguments of latch_request for each run besides the nominal one.
# control: the data edge 1 ns before the strobe's fall (must violate hold).
# width:   a strobe far too short, to read the minimum pulse width.
# setup:   data settling at the strobe's fall, to read the setup time.
# minimum: the stated limits of timing.md (must be clean).
PROBES = {
    "control": {"hold_ns": -1.0},
    "width": {"width_ns": 0.01, "hold_ns": 0.0},
    "setup": {"setup_ns": 0.0, "hold_ns": 0.0},
    "minimum": {"width_ns": 0.16, "hold_ns": 0.0},
}


def base(top):
    return {
        "schema": "klt.sta.request/1",
        "def": "__ROUTED_DEF__",
        "hdl_toplevel": top,
        "pdk": {"cell_library": "sg13g2_stdcell", "corners": CORNERS},
        "spef": "__SPEF__",
        "geometry_source": "routed",
    }


def latch_request(width_ns=STROBE_WIDTH_NS, setup_ns=None, hold_ns=DATA_HOLD_NS):
    if setup_ns is None:
        setup_ns = width_ns  # settled when the strobe rises
    # Every strobe is a clock high from 0 to width_ns of a period of twice that
    # (klt 0.10.9 declares 50 % duty only).
    period = 2 * width_ns
    # FrameData changes no earlier than hold_ns after the previous fall and is
    # settled setup_ns before this one.
    window = {"clock": STROBES[0],
              "min_ns": round(width_ns + hold_ns - period, 6),
              "max_ns": round(width_ns - setup_ns, 6)}
    at_edge = {"min_ns": 0.0, "max_ns": 0.0}
    inputs = {p: window for p in DATA}
    inputs.update({p: at_edge for p in TRACKS})
    # Frames 5..19 reach no latch: their strobes are wires, not clocks.
    inputs.update({p: {"clock": STROBES[0], **at_edge}
                   for p in STROBES[USED_FRAMES:]})
    outputs = {p: at_edge for p in OUTPUTS}
    # The pass-throughs are wires to the next tile: a max bound only, so they
    # are constrained and no hold check is invented for them.
    passed = [f"FrameData_O[{i}]" for i in range(FRAME_BITS)]
    passed += [f"FrameStrobe_O[{i}]" for i in range(FRAMES)]
    outputs.update({p: {"clock": STROBES[0], "max_ns": 0.0} for p in passed})
    req = base("logic_tile_cfg_latch")
    req["constraints"] = {
        "clocks": [{"port": "clk", "period_ns": CLK_PERIOD_NS}]
        + [{"port": s, "period_ns": period} for s in STROBES[:USED_FRAMES]],
        # Static configuration during use: nothing is timed between a
        # strobe's domain and clk, so no configuration path reaches the logic.
        "clock_groups": [["clk"], STROBES[:USED_FRAMES]],
        "propagated_clock": True,
        "input_delays": inputs,
        "output_delays": outputs,
        "report_ports": DATA + TRACKS + OUTPUTS,
    }
    return req


def baseline_request():
    req = base("logic_tile_routed")
    req["constraints"] = {
        "clock_port": "clk",
        "clock_period_ns": CLK_PERIOD_NS,
        "propagated_clock": True,
        "input_delay_ns": 0.0,
        "output_delay_ns": 0.0,
        "false_path_from": [f"cfg[{i}]" for i in range(LATCHES)],
        "report_ports": TRACKS + OUTPUTS,
    }
    return req


def text(req):
    return json.dumps(req, indent=2) + "\n"


def report(rec):
    failed = []

    def expect(ok, what):
        if not ok:
            failed.append(what)

    def load(name):
        doc = json.loads((rec / f"{name}.json").read_text())
        return {c["corner"]: c for c in doc["corners"]}

    runs = {n: load(f"sta-{n}" if n != "sta" else n)
            for n in ["sta", *PROBES]}
    baseline = load("sta-baseline")
    print("run      corner            setup_wns  hold_wns  setup_viol  "
          "hold_viol  unclocked  completeness")
    for name, corners in runs.items():
        expect(sorted(corners) == sorted(CORNERS), f"{name}: corners")
        for corner in CORNERS:
            c = corners[corner]
            comp = c["constraint_completeness"]
            unclocked = comp["unclocked_registers"]["count"]
            print(f"{name:8} {corner:17} {c['worst_slack_ns']:9.5f} "
                  f"{c['worst_hold_slack_ns']:9.5f} "
                  f"{c['setup_violation_count']:11} "
                  f"{c['hold_violation_count']:10} {unclocked!s:>10}  "
                  f"{comp['status']}")
            expect(unclocked == 0 and comp["status"] == "complete",
                   f"{name} {corner}: incomplete constraints")
            expect(c["spef_annotation"]["annotation_complete"],
                   f"{name} {corner}: SPEF annotation")
    for corner in CORNERS:
        for name in ("sta", "minimum"):
            c = runs[name][corner]
            expect(c["setup_violation_count"] == 0
                   and c["hold_violation_count"] == 0
                   and c["electrical_checks"]["min_pulse_width"]
                   ["violation_count"] == 0, f"{name} {corner}: violations")
        expect(runs["control"][corner]["hold_violation_count"] == LATCHES,
               f"control {corner}: expected {LATCHES} hold violations")

    print("\nframe interface limits at the tile pins (ns)")
    print("corner            min_strobe_width  data_setup  data_hold")
    for corner in CORNERS:
        width = runs["width"][corner]["electrical_checks"]["min_pulse_width"]
        expect(width["violation_count"] == LATCHES, f"width {corner}: count")
        w = PROBES["width"]["width_ns"] - width["worst_slack_ns"]
        s = -runs["setup"][corner]["worst_slack_ns"]
        # hold need = the data edge's distance after the fall minus its slack
        h = {}
        for name, hold_ns in (("sta", DATA_HOLD_NS),
                              ("control", PROBES["control"]["hold_ns"])):
            ports = runs[name][corner]["port_paths"]
            h[name] = hold_ns - min(ports[p]["hold"]["slack_ns"] for p in DATA)
        expect(abs(h["sta"] - h["control"]) < 1e-4, f"hold {corner}: nonlinear")
        print(f"{corner:17} {w:16.5f}  {s:10.5f}  {h['sta']:9.5f}")
        m = PROBES["minimum"]
        expect(w <= m["width_ns"] and s <= m["width_ns"]
               and h["sta"] <= m["hold_ns"], f"{corner}: stated limits")

    print("\nlogic paths into each output, worst setup delay (ns)")
    print("output     corner            latch_tile  present_tile  difference"
          "  latch_startpoint / present_startpoint")
    worst = {}
    for corner in CORNERS:
        for port in OUTPUTS:
            a = runs["sta"][corner]["port_paths"][port]["setup"]
            b = baseline[corner]["port_paths"][port]["setup"]
            for side in (a, b):
                expect(side["status"] == "ok"
                       and not side["startpoint"].startswith(("Frame", "cfg")),
                       f"{port} {corner}: path {side['startpoint']}")
            da = CLK_PERIOD_NS - a["slack_ns"]
            db = CLK_PERIOD_NS - b["slack_ns"]
            worst.setdefault(corner, []).append((da, db))
            print(f"{port:10} {corner:17} {da:10.5f}  {db:12.5f}  "
                  f"{da - db:+10.5f}  {a['startpoint']} / {b['startpoint']}")
    print("\nsummary over the 16 outputs (ns)")
    print("corner            latch_max  present_max  latch_mean  present_mean")
    for corner, pairs in worst.items():
        a, b = zip(*pairs)
        print(f"{corner:17} {max(a):9.5f}  {max(b):11.5f}  "
              f"{sum(a) / len(a):10.5f}  {sum(b) / len(b):12.5f}")
    # Input-side paths end at an output or at a slice flip-flop's D (with its
    # setup time and the clock's arrival), whichever is tighter.
    print("\nworst setup path from each track input, period used (ns), "
          "maximum over the 16 inputs")
    print("corner            latch_tile  present_tile")
    for corner in CORNERS:
        ends = []
        for doc in (runs["sta"], baseline):
            ports = doc[corner]["port_paths"]
            expect(all(ports[p]["setup"]["status"] == "ok" for p in TRACKS),
                   f"{corner}: untimed track input")
            ends.append(max(CLK_PERIOD_NS - ports[p]["setup"]["slack_ns"]
                            for p in TRACKS))
        print(f"{corner:17} {ends[0]:10.5f}  {ends[1]:12.5f}")
    for what in failed:
        print(f"FAILED: {what}", file=sys.stderr)
    return 4 if failed else 0


def main():
    ap = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--emit", action="store_true")
    g.add_argument("--check", action="store_true")
    g.add_argument("--probe", choices=PROBES)
    g.add_argument("--report", type=Path, metavar="DIR")
    args = ap.parse_args()
    if args.probe:
        sys.stdout.write(text(latch_request(**PROBES[args.probe])))
        return 0
    if args.report:
        return report(args.report)
    rc = 0
    for name, req in (("sta.json", latch_request()),
                      ("sta-baseline.json", baseline_request())):
        path = HERE / "requests" / name
        if args.emit:
            path.write_text(text(req))
        elif not path.is_file() or path.read_text() != text(req):
            print(f"{path}: differs from sta-request.py", file=sys.stderr)
            rc = 3
    return rc


if __name__ == "__main__":
    sys.exit(main())
