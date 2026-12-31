#!/usr/bin/env python3
"""Workload power of the recorded 2x2 fabric from simulated activity (issue #262).

    run.py --out DIR      simulate, build the STA inputs, run `klt sta` twice
                          (measured activity and engine default), write DIR
    run.py --check DIR    tool-free: re-derive the activity, DEF, SPEF, requests
                          and summary from the committed inputs and check every
                          SHA-256. No PDK, simulator, klt or OpenROAD needed.

No place-and-route runs. The DEF holds connectivity only; all wire parasitics
come from the SPEF, built from the tiles' committed extractions by the fabric
timing runner's own functions.
"""
import argparse
import contextlib
import fcntl
import gzip
import importlib.util
import json
import os
import re
import shlex
import shutil
import subprocess
import tempfile
from collections import Counter, defaultdict
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]

_spec = importlib.util.spec_from_file_location("fabric_timing", HERE.parent / "timing" / "run.py")
timing = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(timing)
require, sha, read_json = timing.require, timing.sha, timing.read_json

NETLIST = timing.FAB / "fabric_2x2.lvs.v"
BENCH = Path("verification/gatelevel/tb_fabric_power.v")
G3_BIN = timing.CFG.with_suffix(".bin")
PDK_PIN = Path("flow/pdk.json")
TOOLCHAIN_PIN = Path("flow/toolchain.json")
COVERAGE = Path("measurements/20261228-fabric-2x2-timing/coverage.tsv")
CORNER = "typ_1p20V_25C"
PERIOD_NS = 20
VECTOR_NS = 5
VECTORS = 16
SCRATCH = Path("flow/build/fabric-power")  # emptied by every --out run
PERIOD_PORT = "power_period_ref"  # unconnected; carries the 20 ns clock definition
KLT_VERSION = "0.10.9"
KLT_DEFAULT = ("uvx --from klayout-tools@git+https://github.com/2AMLogic/klayout-tools@v0.10.9 "
               "--with klayout==0.30.12 klt")
OUTPUT_PINS = {"X", "Y", "Q", "Q_N", "L_HI", "L_LO"}
PDK_FILES = ("lef/sg13g2_tech.lef", "lef/sg13g2_stdcell.lef", f"lib/sg13g2_stdcell_{CORNER}.lib",
             "verilog/sg13g2_stdcell.v", "verilog/sg13g2_udp.v")
RUNS = ("workload", "control")
TERMS = ("internal", "switching", "leakage", "total")


def parse_netlist():
    """Ports {bit name: direction} and instances {name: (cell, {pin: net})}."""
    text = NETLIST.read_text()
    ports = {}
    for direction, msb, names in re.findall(r"^\s*(input|output)\s+(?:\[(\d+):0\]\s+)?(\w+);", text, re.MULTILINE):
        for bit in ([f"{names}[{i}]" for i in range(int(msb) + 1)] if msb else [names]):
            ports[bit] = direction
    instances = {}
    for cell, name, body in re.findall(r"^\s*(sg13g2_\w+) (\w+) \(\n(.*?)\);", text, re.MULTILINE | re.DOTALL):
        pins = dict(re.findall(r"\.(\w+)\((\w+(?:\[\d+\])?)\)", body))
        require(len(pins) == body.count(".") and name not in instances, f"unparsed instance {name}")
        instances[name] = (cell, pins)
    require(len(instances) == len(re.findall(r"^\s*sg13g2_", text, re.MULTILINE)), "unparsed instances")
    require("assign" not in text, "unexpected assign in netlist")
    return ports, instances


def connectivity(ports, instances, renames):
    """net -> [(pin, is_port, direction)] with the harness loopbacks joined."""
    nets = defaultdict(list)
    for name, direction in ports.items():
        # A looped-back receiver port stays, dangling, on its own net.
        nets[name].append((name, "1", direction))
    for inst, (_, pins) in instances.items():
        for pin, net in pins.items():
            direction = "output" if pin in OUTPUT_PINS else "input"
            nets[renames.get(net, net)].append((f"{inst}/{pin}", "0", direction))
    for net, terminals in nets.items():
        drivers = [t for t in terminals if (t[2] == "output") != (t[1] == "1")]
        require(len(drivers) <= 1, f"multiple drivers on {net}")
    return dict(nets)


def write_def(path, ports, instances, nets):
    lines = ["VERSION 5.8 ;", 'DIVIDERCHAR "/" ;', 'BUSBITCHARS "[]" ;', "DESIGN fabric_2x2 ;",
             "UNITS DISTANCE MICRONS 1000 ;", "DIEAREA ( 0 0 ) ( 1000000 1000000 ) ;",
             f"COMPONENTS {len(instances)} ;"]
    lines += [f"- {name} {cell} ;" for name, (cell, _) in instances.items()]
    all_ports = {**ports, PERIOD_PORT: "input"}
    on_net = {pin: net for net, terminals in nets.items() for pin, is_port, _ in terminals if is_port == "1"}
    on_net[PERIOD_PORT] = PERIOD_PORT
    lines += ["END COMPONENTS", f"PINS {len(all_ports)} ;"]
    lines += [f"- {name} + NET {on_net[name]} + DIRECTION {direction.upper()} + USE SIGNAL ;"
              for name, direction in all_ports.items()]
    all_nets = {**nets, PERIOD_PORT: [(PERIOD_PORT, "1", "input")]}
    lines += ["END PINS", f"NETS {len(all_nets)} ;"]
    for net, terminals in sorted(all_nets.items()):
        refs = " ".join(f"( PIN {p} )" if is_port == "1" else "( {} {} )".format(*p.split("/"))
                        for p, is_port, _ in sorted(terminals))
        lines.append(f"- {net} {refs} + USE SIGNAL ;")
    lines += ["END NETS", "END DESIGN"]
    path.write_text("\n".join(lines) + "\n")


def read_def_nets(path):
    body = path.read_text().split("\nNETS ", 1)[1].split("\nEND NETS")[0].splitlines()[1:]
    nets = {}
    for line in body:
        name = line.split()[1]
        nets[name] = sorted(b if a == "PIN" else f"{a}/{b}" for a, b in re.findall(r"\( (\S+) (\S+) \)", line))
    return nets


def parse_vcd(text):
    """(net bit -> [(time_ps, value)], final time_ps), one settled value per timestep."""
    require("$timescale\n\t1ps" in text or "$timescale 1ps" in text, "expected 1 ps timescale")
    codes = defaultdict(list)
    header, body = text.split("$enddefinitions $end", 1)
    for width, code, name, rng in re.findall(r"\$var \w+ (\d+) (\S+) (\w+)(?: \[(\d+:?\d*)\])? \$end", header):
        width = int(width)
        if width == 1:
            names = [f"{name}[{rng}]" if rng else name]
        else:
            msb, lsb = map(int, rng.split(":"))
            require(lsb == 0 and msb == width - 1, f"unexpected range on {name}")
            names = [f"{name}[{i}]" for i in range(msb, -1, -1)]  # MSB first, as dumped
        codes[code].append(names)
    changes = defaultdict(dict)
    now = 0
    for token in re.finditer(r"#(\d+)|b([01xz]+) (\S+)|^([01xz])(\S+)", body, re.MULTILINE):
        stamp, vector, vcode, scalar, scode = token.groups()
        if stamp:
            now = int(stamp)
            continue
        value, code = (vector, vcode) if vector else (scalar, scode)
        for names in codes[code]:
            pad = "0" if value[0] == "1" else value[0]  # VCD left extension
            for name, bit in zip(names, value.rjust(len(names), pad), strict=True):
                changes[name][now] = bit
    return {name: sorted(values.items()) for name, values in changes.items()}, now


def window_bounds():
    length = VECTORS * VECTOR_NS * 1000
    return length, 2 * length  # ps: the second pass


def measure_activity(history, start, end):
    """(toggles, high_ps) over [start, end); any x or z there is an error."""
    before = "x"
    points = []
    for time, value in history:
        if time < start:
            before = value
        elif time < end:
            points.append((time, value))
    toggles, high, last, at = 0, 0, before, start
    for time, value in points:
        if last == "1":
            high += time - at
        require(value in ("0", "1") and last in ("0", "1"), "net is unknown inside the window")
        toggles += value != last
        last, at = value, time
    require(last in ("0", "1"), "net is unknown inside the window")
    if last == "1":
        high += end - at
    return toggles, high


def activity_table(vcd_text, ports, instances, nets, loops):
    history, final = parse_vcd(vcd_text)
    start, end = window_bounds()
    # A dump cut short (size limit, full disk) would read as inactive nets.
    require(final >= end, f"VCD ends at {final} ps, before the window ends at {end} ps")
    for receiver, source in loops.items():
        require(history[receiver] == history[source], f"loopback {receiver} differs from {source}")
    table = {}
    for net in sorted(nets):
        if not any(is_port == "0" for _, is_port, _ in nets[net]):
            continue  # a port with no cell pin: nothing to annotate
        # A [0:0] bus is dumped as a scalar without its index.
        dumped = net if net in history else net.removesuffix("[0]")
        require(dumped in history, f"net {net} is missing from the VCD")
        toggles, high = measure_activity(history[dumped], start, end)
        # One stimulus vector is one 20 ns reference cycle.
        table[net] = (toggles, high, toggles / VECTORS, high / (end - start))
    return table


def write_activity(path, table, nets):
    head = "net toggles high_ps duty activity_per_20ns_cycle pins".split()
    rows = [[net, toggles, high, duty, activity,
             ",".join(sorted(p for p, is_port, _ in nets[net] if is_port == "0"))]
            for net, (toggles, high, activity, duty) in table.items()]
    path.write_text("".join("\t".join(map(str, r)) + "\n" for r in [head, *rows]))


def pin_entries(table, nets):
    groups = defaultdict(list)
    for net, (_, _, activity, duty) in table.items():
        groups[activity, duty].extend(p for p, is_port, _ in nets[net] if is_port == "0")
    return [{"pins": sorted(pins), "activity": activity, "duty": duty}
            for (activity, duty), pins in sorted(groups.items())]


def requests(table, nets):
    base = {
        "schema": "klt.sta.request/1",
        "def": "fabric_2x2.def",
        "hdl_toplevel": "fabric_2x2",
        "pdk": {"cell_library": "sg13g2_stdcell", "corner": CORNER},
        "constraints": {"clock_port": PERIOD_PORT, "clock_period_ns": PERIOD_NS},
        "spef": "fabric_2x2.spef",
        "geometry_source": "routed",
    }
    workload = json.loads(json.dumps(base))
    workload["constraints"]["power_activity_pins"] = pin_entries(table, nets)
    return {"workload": workload, "control": base}


def derive(out, vcd_text):
    """Everything derived from the committed inputs and the VCD, written to out."""
    joins, models, _, inputs = timing.read_inputs()
    loops, forces, _ = timing.harness()
    ports, instances = parse_netlist()
    nets = connectivity(ports, instances, loops)
    physical = connectivity(ports, instances, {})

    wires = timing.wire_model(timing.POSITIONS, models, joins, loops, archive=False)
    eligible = {n: t for n, t in nets.items() if len(t) >= 2}
    timing.write_spef(out / "fabric_2x2.spef", "fabric_2x2", eligible, wires, 0)
    write_def(out / "fabric_2x2.def", ports, instances, nets)

    # DEF connectivity, read back, is the netlist's with only the three joins.
    expected = {}
    for net, terminals in physical.items():
        expected.setdefault(net, [])
    for net, terminals in physical.items():
        for pin, is_port, _ in terminals:
            expected[loops.get(net, net) if is_port == "0" else net].append(pin)
    expected[PERIOD_PORT] = [PERIOD_PORT]
    require(read_def_nets(out / "fabric_2x2.def") == {n: sorted(p) for n, p in expected.items()},
            "DEF connectivity differs from the assembly netlist")

    table = activity_table(vcd_text, ports, instances, nets, loops)
    write_activity(out / "activity.tsv", table, nets)
    for name, request in requests(table, nets).items():
        (out / f"{name}.request.json").write_text(json.dumps(request, indent=1) + "\n")

    with (ROOT / COVERAGE).open() as f:
        joined = {int(r.split("\t")[5]) for r in f if r.startswith(f"{CORNER}\tjoined\tsymmetric\t0\t")}
    require(joined == {len(wires)}, "net count differs from the fabric timing record")
    assembly = read_json(timing.FAB / "assemble.json")
    correspondence = {
        "assembly_netlist": str(NETLIST),
        "assembly_gds_sha256": assembly["fabric"]["gds_sha256"],
        "instances": len(instances),
        "cells": dict(sorted(Counter(cell for cell, _ in instances.values()).items())),
        "cell_pin_connections": sum(len(p) for _, p in instances.values()),
        "ports": len(ports),
        "added_ports": [PERIOD_PORT],
        "seam_joins": len(joins),
        "harness_loopback_joins": loops,
        "forced_cell_outputs": forces,
        "extracted_wires": len(wires),
        "nets_with_cell_pins": len(table),
        "nets_without_extracted_wire": sorted(set(table) - set(wires)),
        "extracted_wires_without_net": sorted(set(wires) - set(table)),
        "unknown_nets": [],
        "toggling_nets": sum(row[0] > 0 for row in table.values()),
        "static_nets": sum(row[0] == 0 for row in table.values()),
    }
    (out / "correspondence.json").write_text(json.dumps(correspondence, indent=1) + "\n")
    return inputs, table


def bound_inputs(timing_inputs):
    # The timing runner also lists files only its own analysis reads.
    sta_only = {HERE.parent / "timing" / "sta.tcl", timing.STA_REQUEST,
                *(timing.TILES / tile / "sta.json" for tile in timing.POSITIONS)}
    paths = [*(p for p in timing_inputs if p not in sta_only), G3_BIN, NETLIST, BENCH, timing.BENCH, PDK_PIN,
             COVERAGE, TOOLCHAIN_PIN, HERE / "run.py", HERE.parent / "timing" / "run.py"]
    return {str(p.resolve().relative_to(ROOT)): sha(ROOT / p) for p in paths}


def check_g3_binary():
    provenance = timing.CFG.with_name("PROVENANCE.txt").read_text().splitlines()
    require(f"{sha(G3_BIN)}  {G3_BIN.name}" in provenance, "G3 bitstream differs from its record")


def power(record, name):
    """Power terms in mW from the run's OpenROAD metrics, cross-checked."""
    metrics = read_json(record / f"{name}.metrics.json")
    values = {term: metrics[f"power__{term}__total" if term != "total" else "power__total"] * 1e3
              for term in TERMS}
    require(abs(values["total"] - sum(values[t] for t in TERMS[:-1])) <= 1e-5 * values["total"],
            f"{name}: total differs from the sum of its components")
    response = read_json(record / f"{name}.sta.json")
    require(abs(response["estimated_power_mw"] - values["total"]) <= 1e-3 * values["total"] + 1e-6,
            f"{name}: response and metrics disagree")
    return values


def check_annotation(name, annotation, record):
    """The engine's own SPEF annotation counts must match the generated design."""
    wires = read_json(record / "correspondence.json")["extracted_wires"]
    design_nets = len(read_def_nets(record / "fabric_2x2.def"))
    # The added clock port and the emptied loopback receivers have no wire.
    dangling = sorted([PERIOD_PORT, *timing.harness()[0]])
    expected = {
        "nets_annotated": wires, "nets_total": wires,
        "design_nets_annotated": wires, "design_nets_total": design_nets,
        "design_nets_missing_sample": dangling,
        "unannotated_driver_count": len(dangling), "unannotated_driver_sample": dangling,
        "partially_unannotated_driver_count": 0, "partially_unannotated_driver_sample": [],
        "floating_driver_count": 0, "reader_warning_count": 0,
    }
    for key, value in expected.items():
        found = annotation[key]
        if isinstance(value, list):
            found = sorted(found)
        require(found == value, f"{name}: SPEF annotation {key} is {found}, expected {value}")


def check_responses(record):
    for name in RUNS:
        response = read_json(record / f"{name}.sta.json")
        request = read_json(record / f"{name}.request.json")
        basis = response["power_basis"]
        source = "pins" if name == "workload" else "engine_default"
        require(response["status"] == "ok" and basis["activity_source"] == source
                and basis["parasitics"] == "spef_annotated", f"{name}: unexpected power basis")
        check_annotation(name, response["spef_annotation"], record)
        if name == "workload":
            pins = [p for e in request["constraints"]["power_activity_pins"] for p in e["pins"]]
            require(basis["pin_overrides"] == {"count": len(pins), "pins": pins}, "override list differs")
        require(response["provenance"]["input"]["content_hash"] == "sha256:" + sha(record / "fabric_2x2.def"),
                f"{name}: response is for another DEF")
        require(response["spef_content_hash"] == "sha256:" + sha(record / "fabric_2x2.spef"),
                f"{name}: response is for another SPEF")
        log = (record / f"{name}.openroad.log").read_text()
        require(not re.search(r"^Error|\[ERROR", log, re.MULTILINE), f"{name}: engine error")


def summary(record):
    values = {name: power(record, name) for name in RUNS}
    lines = ["run\t" + "\t".join(f"{t}_mW" for t in TERMS)]
    lines += [f"{name}\t" + "\t".join(f"{values[name][t]:.6f}" for t in TERMS) for name in RUNS]
    return "\n".join(lines) + "\n"


def manifest(record):
    return "".join(f"{sha(p)}  {p.name}\n" for p in sorted(record.iterdir())
                   if p.name not in ("outputs.sha256", "README.md"))


def pdk_hashes(library):
    return {name: sha(library / name) for name in PDK_FILES}


def check(record, pdk_root):
    record = record.resolve()
    require((record / "outputs.sha256").read_text() == manifest(record), "record files differ from outputs.sha256")
    recorded = dict(line.split("  ")[::-1] for line in (record / "inputs.sha256").read_text().splitlines())
    check_g3_binary()
    with tempfile.TemporaryDirectory() as tmp:
        out = Path(tmp)
        vcd = gzip.decompress((record / "window.vcd.gz").read_bytes()).decode()
        inputs, _ = derive(out, vcd)
        for path in out.iterdir():
            require(path.read_bytes() == (record / path.name).read_bytes(),
                    f"regenerated {path.name} differs from the record")
    current = bound_inputs(inputs)
    pdk = {k.removeprefix("PDK/"): v for k, v in recorded.items() if k.startswith("PDK/")}
    repo = {k: v for k, v in recorded.items() if not k.startswith("PDK/")}
    changed = sorted(k for k in current.keys() | repo.keys() if current.get(k) != repo.get(k))
    require(not changed, f"bound inputs changed: {changed}")
    require(sorted(pdk) == sorted(PDK_FILES), "PDK bindings missing")
    if pdk_root:
        require(pdk_hashes(pdk_root / "ihp-sg13g2/libs.ref/sg13g2_stdcell") == pdk, "PDK files differ")
    check_responses(record)
    require(summary(record) == (record / "summary.tsv").read_text(), "summary differs from the metrics")
    print(f"PASS: {len(recorded)} inputs and {len(manifest(record).splitlines())} record files match; "
          + ("PDK files verified" if pdk_root else "PDK files not present, their recorded hashes not re-verified"))


def command(args, **kwargs):
    proc = subprocess.run(args, text=True, capture_output=True, check=False, **kwargs)
    require(proc.returncode == 0, f"{args[0]} failed ({proc.returncode}):\n{proc.stdout[-3000:]}\n{proc.stderr[-3000:]}")
    return proc.stdout


@contextlib.contextmanager
def scratch_lock(path):
    """Hold path for the block, or fail at once if another run holds it."""
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("a") as lock:
        try:
            fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError:
            raise ValueError(f"another run in this worktree holds {path}; not touching its scratch files")
        yield


def publish(record, destination):
    """Copy record beside destination, then rename it into place.

    The destination is complete or absent. Like verification/record-guard.sh,
    the rename replaces only an absent or empty directory.
    """
    destination.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(prefix=f".{destination.name}.staging.", dir=destination.parent) as tmp:
        stage = Path(tmp) / "record"
        shutil.copytree(record, stage)
        stage.rename(destination)


def run(destination):
    # A record published inside the scratch directory would be deleted by the next run.
    require(not destination.resolve().is_relative_to(SCRATCH.resolve()),
            f"{destination} is inside the scratch directory {SCRATCH}; choose another --out")
    # One fixed scratch directory per worktree; the lock lies outside it.
    with scratch_lock(Path("flow/build/fabric-power.lock")):
        produce(destination)


def produce(destination):
    require(not destination.exists(), f"{destination} exists; records are append-only")
    check_g3_binary()
    klt = shlex.split(os.environ.get("KLT", KLT_DEFAULT))
    version = command([*klt, "--version"]).strip()
    require(version == f"klt {KLT_VERSION}", f"expected klt {KLT_VERSION}, got {version}")
    toolchain = read_json(TOOLCHAIN_PIN)
    openroad = command(["openroad", "-version"]).strip()
    require(openroad.split()[0] == toolchain["openroad"]["version"], f"unpinned openroad {openroad}")
    icarus = subprocess.run(["iverilog", "-V"], text=True, capture_output=True, check=False).stdout.splitlines()[0]
    require(f"version {toolchain['icarus-verilog']['version']} " in icarus, f"unpinned {icarus}")
    pdk = json.loads(command([*klt, "pdk", "find", "--pdk", "ihp-sg13g2", "--format", "json"]))
    require(pdk["install"]["sha256"] == read_json(PDK_PIN)["local_bundle"]["bundle_sha256"], "unpinned PDK bundle")
    library = Path(pdk["root"]) / "ihp-sg13g2/libs.ref/sg13g2_stdcell"

    # The dockerized openroad wrapper mounts $PDK_ROOT into its container.
    os.environ["PDK_ROOT"] = pdk["root"]

    # Fixed, git-visible scratch so klt records repo-relative paths.
    shutil.rmtree(SCRATCH, ignore_errors=True)
    record = SCRATCH / "record"
    record.mkdir(parents=True)

    command(["iverilog", "-g2012", "-s", "tb_fabric_power", "-I", str(BENCH.parent), "-o", str(SCRATCH / "tb.vvp"),
             str(NETLIST), str(library / "verilog/sg13g2_stdcell.v"), str(library / "verilog/sg13g2_udp.v"),
             str(BENCH)])
    log = command(["vvp", str(SCRATCH / "tb.vvp"), f"+cfg={timing.CFG}", f"+vcd={SCRATCH / 'window.vcd'}"], timeout=600)
    start, end = window_bounds()
    for line in (f"window_ns: {start // 1000} {end // 1000}", "unknown values: 0",
                 "PASS: tb_fabric_power (96 checks, 0 failures)"):
        require(line in log.splitlines(), f"simulation log lacks '{line}':\n{log}")
    (record / "sim.log").write_text(log)
    vcd = (SCRATCH / "window.vcd").read_text()
    (record / "window.vcd.gz").write_bytes(gzip.compress(vcd.encode(), mtime=0))

    inputs, _ = derive(record, vcd)
    hashes = bound_inputs(inputs) | {f"PDK/{k}": v for k, v in pdk_hashes(library).items()}
    (record / "inputs.sha256").write_text("".join(f"{v}  {k}\n" for k, v in sorted(hashes.items())))

    for name in RUNS:
        # klt writes its scratch next to the request, so run a copy outside the record.
        work = SCRATCH / name
        work.mkdir()
        for file in (f"{name}.request.json", "fabric_2x2.def", "fabric_2x2.spef"):
            shutil.copyfile(record / file, work / file)
        stdout = command([*klt, "sta", "--pdk", "ihp-sg13g2", "--format", "json", str(work / f"{name}.request.json")])
        response = json.loads(stdout)
        (record / f"{name}.sta.json").write_text(stdout)
        engine_log = response["engine_log"]
        shutil.copyfile(engine_log["metrics_path"]["path"], record / f"{name}.metrics.json")
        shutil.copyfile(engine_log["script_path"]["path"], record / f"{name}.sta.tcl")
        logs = "".join(Path(engine_log[k]["path"]).read_text() for k in ("stdout_path", "stderr_path"))
        (record / f"{name}.openroad.log").write_text(logs)
    (record / "env.txt").write_text(
        f"klt: {version}\nopenroad: {openroad}\niverilog: {icarus}\n"
        f"pdk: {pdk['variant']} {pdk['version']} bundle {pdk['install']['sha256']}\n"
        f"commit at run: {command(['git', 'rev-parse', 'HEAD']).strip()}\n")
    check_responses(record)
    (record / "summary.tsv").write_text(summary(record))
    (record / "outputs.sha256").write_text(manifest(record))
    publish(record, destination)
    print((destination / "summary.tsv").read_text(), end="")


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--out", type=Path, help="new record directory")
    mode.add_argument("--check", type=Path, help="existing record directory to verify, tool-free")
    parser.add_argument("--pdk-root", type=Path, help="with --check, also verify the PDK file hashes")
    args = parser.parse_args()
    paths = {k: v.resolve() if v else None for k, v in vars(args).items()}
    os.chdir(ROOT)
    try:
        if paths["out"]:
            run(paths["out"])
        else:
            check(paths["check"], paths["pdk_root"])
    except (ValueError, KeyError, OSError) as error:
        raise SystemExit(f"error: {error}")


if __name__ == "__main__":
    main()
