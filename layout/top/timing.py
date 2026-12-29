#!/usr/bin/env python3
"""Loader-to-fabric timing of the joined top (issue #250).

Path definition:
  start   the clock pin of a loader configuration flip-flop, launched by the
          rising edge of `clk` at the top port (propagated clock, so the
          loader's clock tree is included)
  end     every standard-cell input of the fabric on one of the 632 cfg nets
  checks  setup: latest arrival against one 20 ns period after that edge;
          hold: earliest arrival against that edge itself
  cfg     static while the fabric runs; no fabric clock is created and no
          fabric register captures it

Wires: each net's RC is composed from extractions already made, in series from
driver to load: the loader record's (inside the loader), the top extraction's
(the routing added here), the four tile records' (inside the fabric, as
layout/fabric-2x2/timing/run.py does). One nominal RC at all three corners.

Usage: timing.py <record> <loader record> <top-extract-parasitics.json>
       (reads <record>/demo_2x2.lvs.v and links.json; writes <record>/timing.json,
       timing-nets.tsv and the composed SPEF's sha256. PDK_ROOT must be set.)
"""
import hashlib
import importlib.util
import json
import os
import re
import subprocess
import sys
import tempfile
from collections import defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(HERE))
import netlist  # noqa: E402

spec = importlib.util.spec_from_file_location("fabric_timing", ROOT / "layout/fabric-2x2/timing/run.py")
fabric_timing = importlib.util.module_from_spec(spec)
spec.loader.exec_module(fabric_timing)

CORNERS = fabric_timing.CORNERS
PERIOD = 20.0


def require(condition, message):
    if not condition:
        raise SystemExit(message)


def openroad(env, work):
    # The pinned openroad is a docker wrapper that passes no environment: the
    # variables go into the script itself.
    (work / "run.tcl").write_text("".join(f"set ::env({k}) {{{v}}}\n" for k, v in env.items()) + "source sta.tcl\n")
    proc = subprocess.run(["openroad", "-no_init", "-exit", "run.tcl"], cwd=work, text=True, check=False,
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode or "TIMING RUN COMPLETE" not in proc.stdout or re.search(r"^Error", proc.stdout, re.M):
        raise SystemExit(proc.stdout[-4000:])
    return proc.stdout.splitlines()


def portions(record, loader_record, top_json):
    """flat net name -> {"loader"|"top"|"fabric": (R ohm, C fF)}"""
    loader_v = loader_record / "cfg_loader.routed.v"
    fabric_dir = ROOT / fabric_timing.FAB
    ports = {}
    for path, name in ((loader_v, "cfg_loader"), (fabric_dir / "fabric_2x2.lvs.v", "fabric_2x2")):
        for port, (_, rng) in netlist.module(path, name)[0].items():
            for bit in netlist.bits(port, rng):
                ports.setdefault(name, set()).add(bit)
    out = defaultdict(dict)

    def add(name, where, branches):
        r = sum(r for r, _ in branches)
        c = sum(c for _, c in branches)
        old = out[name].get(where, (0.0, 0.0))
        out[name][where] = (old[0] + r, old[1] + c)

    def lumped(path):
        for wire in json.loads(path.read_text())["parasitics"]["nets"]:
            if wire["net"] not in ("VDD", "VSS"):
                cap = wire["capacitance_ff"] + sum(c["capacitance_ff"] for c in wire["coupled"]
                                                    if c["net"] != wire["net"])
                yield wire["net"], wire["resistance_ohm"], cap

    # A bit of a declared bus keeps its index; any other escaped name is
    # flattened the way netlist.py flattens it.
    buses = {w for hi, _, w in netlist.module(loader_v, "cfg_loader")[1] if hi is not None}
    for raw, r, c in lumped(loader_record / "extract-parasitics.json"):
        bit = re.fullmatch(r"(\w+)\[\d+\]", raw)
        if raw in ports["cfg_loader"]:
            name = raw
        elif bit and bit[1] in buses:
            name = "ldr_" + raw
        else:
            name = "ldr_" + re.sub(r"\W", "_", raw)
        add(name, "loader", [(r, c)])
    joins, models, _, _ = fabric_timing.read_inputs()
    for name, branches in fabric_timing.wire_model(fabric_timing.POSITIONS, models, joins, {}, False).items():
        add(name if name in ports["fabric_2x2"] else "fab_" + name, "fabric", branches)
    for raw, r, c in lumped(top_json):
        add(raw, "top", [(r, c)])
    return out


def spef(path, pins, wires, links):
    """Write the composed SPEF; return (net count, nets with pins but no RC)."""
    bare = []
    with path.open("w") as f:
        f.write('*SPEF "IEEE 1481-1998"\n*DESIGN "demo_2x2"\n*DATE "recorded geometry"\n'
                '*VENDOR "SG13G2 FPGA"\n*PROGRAM "layout/top/timing.py"\n*VERSION "1"\n'
                '*DESIGN_FLOW "PIN_CAP NONE"\n*DIVIDER /\n*DELIMITER :\n*BUS_DELIMITER [ ]\n'
                '*T_UNIT 1 NS\n*C_UNIT 1 FF\n*R_UNIT 1 OHM\n*L_UNIT 1 HENRY\n*PORTS\n')
        for terminals in pins.values():
            for pin, is_port, direction in terminals:
                if is_port == "1":
                    f.write(f"{pin} {direction[0].upper()}\n")
        count = 0
        for name, terminals in sorted(pins.items()):
            if len(terminals) < 2:
                continue
            parts = wires.get(name)
            if not parts:
                bare.append(name)
                continue
            count += 1
            driver = [p for p, port, d in terminals if (d == "output") != (port == "1")]
            require(len(driver) == 1, f"{name}: {len(driver)} drivers")
            driver = driver[0]
            if driver.startswith("ldr_"):
                order = [w for w in ("loader", "top", "fabric") if w in parts]
            elif driver.startswith("fab_"):
                order = [w for w in ("fabric", "top", "loader") if w in parts]
            else:  # a top input
                order = [w for w in ("top", "loader", "fabric") if w in parts]
            where = {"ldr_": "loader", "fab_": "fabric"}
            f.write(f"*D_NET {name} {sum(parts[w][1] for w in order):.6f}\n*CONN\n")
            attach = []
            for pin, is_port, direction in sorted(terminals):
                node = pin.replace("/", ":")
                f.write(f"{'*P' if is_port == '1' else '*I'} {node} {direction[0].upper()}\n")
                if len(order) == 1:
                    at = 0  # one lumped net, as klt writes it: every terminal at the root
                elif pin == driver:
                    at = 0
                else:
                    home = where.get(pin[:4], "top")
                    at = order.index(home) + 1 if home in order else len(order)
                attach.append((node, at))
            f.write("*CAP\n")
            for i, w in enumerate(order, 1):
                f.write(f"{i} {name}:{i} {parts[w][1]:.6f}\n")
            f.write("*RES\n")
            # series chain: root -R(part 1)- node 1 -R(part 2)- node 2 ...
            node = lambda i: f"{name}:{i}" if i else f"{name}:{len(order) + 1}"  # noqa: E731
            n = 1
            for i, w in enumerate(order, 1):
                f.write(f"{n} {node(i - 1)} {node(i)} {parts[w][0]:.6f}\n")
                n += 1
            for pin_node, at in attach:
                f.write(f"{n} {node(at)} {pin_node} 0\n")
                n += 1
            f.write("*END\n")
    return count, bare


def main():
    record, loader_record, top_json = (Path(a).resolve() for a in sys.argv[1:4])
    pdk = Path(os.environ["PDK_ROOT"]) / "ihp-sg13g2/libs.ref/sg13g2_stdcell"
    links = json.loads((record / "links.json").read_text())["links"]
    with tempfile.TemporaryDirectory(dir=ROOT / "flow/build") as tmp:
        work = Path(tmp)
        (work / "sta.tcl").write_text((HERE / "sta.tcl").read_text())
        (work / "design.v").write_text((record / "demo_2x2.lvs.v").read_text())
        env = {"NETLIST": "design.v", "TECH_LEF": str(pdk / "lef/sg13g2_tech.lef"),
               "CELL_LEF": str(pdk / "lef/sg13g2_stdcell.lef"), "PERIOD": str(PERIOD)}
        lib = lambda c: str(pdk / f"lib/sg13g2_stdcell_{c}.lib")  # noqa: E731
        lines = openroad({**env, "PHASE": "inspect", "LIBERTY": lib(CORNERS[1])}, work)
        pins = defaultdict(list)
        for row in fabric_timing.rows(lines, "PIN"):
            pins[row[0]].append(tuple(row[1:]))
        wires = portions(record, loader_record, top_json)
        # `assign error[i] = error_q[i]` leaves one net under either name.
        for i in range(4):
            a, b = f"error[{i}]", f"ldr_error_q[{i}]"
            keep = a if a in pins else b
            for other in (a, b):
                if other != keep and other in wires:
                    wires[keep].update(wires.pop(other))
        nets, bare = spef(work / "design.spef", pins, wires, links)
        ends, loads = [], {}
        for link in links:
            found = [p for p, port, d in pins[link["net"]] if d == "input" and p.startswith("fab_")]
            loads[link["net"]] = found
            ends += [f"{link['net']}\t{p}" for p in found]
        (work / "ends.tsv").write_text("\n".join(ends) + "\n")
        corners, table = {}, []
        for corner in CORNERS:
            out = openroad({**env, "PHASE": "measure", "LIBERTY": lib(corner), "SPEF": "design.spef",
                            "ENDS": "ends.tsv"}, work)
            diag = out[out.index("ANNOTATION") + 1:]
            diag = diag[:diag.index("EXAMPLE_PATH_BEGIN")]
            rows = fabric_timing.rows(out, "PATH")
            got = {(r[0], r[2]) for r in rows if r[3] != "none"}
            # OpenSTA warns (STA-1551) that each fabric cell input is not a natural
            # endpoint; set_max_delay makes it one, and the example path shows it.
            summary = {"annotation": [l.strip() for l in diag if l.strip() and not l.startswith("[WARNING STA-1551]")],
                       "internal_endpoint_warnings": sum(l.startswith("[WARNING STA-1551]") for l in diag)}
            for side, check in (("max", "setup"), ("min", "hold")):
                timed = [r for r in rows if r[2] == side and r[3] != "none"]
                worst = min(timed, key=lambda r: float(r[4]))
                arrivals = [float(r[3]) for r in timed]
                nets_timed = {r[0] for r in timed}
                summary[check] = {
                    "nets_timed": len(nets_timed), "nets_unconstrained": len(links) - len(nets_timed),
                    "end_pins_timed": len(timed), "end_pins_unconstrained": len(ends) - len(timed),
                    "violating_end_pins": sum(float(r[4]) < 0 for r in timed),
                    "worst_slack_ns": round(float(worst[4]), 6),
                    "arrival_ns": [round(min(arrivals), 6), round(max(arrivals), 6)],
                    "worst_path": {"net": worst[0], "start": worst[5], "end": worst[1]},
                }
                table += [[corner, check, r[0], r[1], r[5], f"{float(r[3]):.6f}", f"{float(r[4]):.6f}"]
                          for r in timed]
            require(got, f"{corner}: nothing timed")
            corners[corner] = summary
            example = out[out.index("EXAMPLE_PATH_BEGIN") + 1:out.index("EXAMPLE_PATH_END")]
            (record / f"timing-example-{corner}.txt").write_text("\n".join(example) + "\n")
        digest = hashlib.sha256((work / "design.spef").read_bytes()).hexdigest()
    (record / "timing-nets.tsv").write_text(
        "corner\tcheck\tnet\tend_pin\tstart_pin\tarrival_ns\tslack_ns\n" +
        "".join("\t".join(r) + "\n" for r in table))
    result = {"definition": __doc__.split("Usage:")[0].strip(), "period_ns": PERIOD, "links": len(links),
              "end_pins": len(ends), "links_without_fabric_load": sorted(n for n, p in loads.items() if not p),
              "nets_annotated": nets, "nets_without_rc": bare, "spef_sha256": digest, "corners": corners}
    (record / "timing.json").write_text(json.dumps(result, indent=1) + "\n")
    print(json.dumps({c: {k: v[k]["worst_slack_ns"] for k in ("setup", "hold")} for c, v in corners.items()}))


main()
