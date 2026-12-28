#!/usr/bin/env python3
"""Time the recorded 2x2 fabric and its isolated tile controls; no P&R."""
import argparse
import hashlib
import itertools
import json
import os
import re
import shutil
import subprocess
import tempfile
from collections import defaultdict
from functools import partial
from pathlib import Path

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[2]
FAB = Path("layout/fabric-2x2/records/20261224-d445c14")
TILES = Path("layout/records/20261224-83b43eb")
BENCH = Path("verification/gatelevel/fabric_2x2_harness.vh")
CFG = Path("verification/bitstream-2x2/cross_tile.cfg")
WIRING = CFG.with_suffix(".wiring")
STA_REQUEST = Path("layout/requests/sta.json")
POSITIONS = ("x1y1", "x2y1", "x1y2", "x2y2")
CORNERS = ("slow_1p08V_125C", "typ_1p20V_25C", "fast_1p32V_m40C")
LOAD_NET = "x2y1_w_out[0]"
LOAD_FF = 200


def require(condition, message):
    if not condition:
        raise ValueError(message)


def sha(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def read_json(path):
    return json.loads(path.read_text())


def harness():
    text = BENCH.read_text()
    loops = dict(re.findall(r"assign (x\w+\[\d+\]) = (x\w+\[\d+\]);", text))
    forces = {f"{cell}/{pin}": ("0" if value == "1'b0" else "stimulus" + value[1:])
              for cell, pin, value in re.findall(r"force dut\.(\w+)\.(\w+) = (s[0-3]|1'b0);", text)}
    chain = re.search(r"wire \[5:0\] chain = \{([^}]+)\}", text)[1]
    stages = {f"u{i}": net for i, net in enumerate(reversed(re.findall(r"dut\.(\w+\[\d+\])", chain)))}
    require(len(loops) == 3 and len(forces) == 19 and len(stages) == 6, "unrecognized gate-level harness")
    return loops, forces, stages


def tcl_pairs(mapping):
    # Only design identifiers, bus bits, and our scalar stimulus names.
    words = [word for pair in mapping.items() for word in pair]
    require(all(re.fullmatch(r"[\w/\[\]]+", w) for w in words), "unexpected harness identifier")
    return "{" + " ".join(words) + "}"


def read_inputs():
    assembly = read_json(FAB / "assemble.json")
    check = assembly["check"]
    require(check["status"] == "ok" and check["fabric_links_joined"] == 32, "assembly check failed")
    require(sha(FAB / "fabric_2x2.gds") == assembly["fabric"]["gds_sha256"], "fabric stream mismatch")
    require(sha(FAB / "fabric_2x2.lvs.v") == assembly["reference"]["sha256"], "fabric netlist mismatch")
    joins = {p["to"]: p["from"] for p in check["fabric_link_detail"] if p["joined"]}
    require(len(joins) == 32, "expected 32 distinct abutted links")
    models, controls = {}, {}
    paths = [HERE / "sta.tcl", Path(__file__).resolve(), FAB / "assemble.json", FAB / "fabric_2x2.gds",
             FAB / "fabric_2x2.lvs.v", BENCH, CFG, WIRING, STA_REQUEST]
    provenance = CFG.with_name("PROVENANCE.txt")
    paths.append(provenance)
    for fixture in (CFG, WIRING):
        require(f"{sha(fixture)}  {fixture.name}" in provenance.read_text().splitlines(),
                f"{fixture} differs from its G3 record")
    for tile in POSITIONS:
        rec = TILES / tile
        stream, verilog = rec / "logic_tile_routed.gds", rec / "logic_tile_routed.routed.v"
        extract = read_json(rec / "extract-parasitics.json")
        digest = sha(stream)
        require(extract["provenance"]["input"]["content_hash"] == "sha256:" + digest
                and assembly["inputs"][f"tile_{tile}_gds"]["sha256"] == digest, f"{tile} GDS mismatch")
        require(sha(verilog) == assembly["inputs"][f"tile_{tile}_verilog"]["sha256"], f"{tile} netlist mismatch")
        models[tile] = extract["parasitics"]["nets"]
        controls[tile] = {c["corner"]: c for c in read_json(rec / "sta.json")["corners"]}
        paths.extend([stream, verilog, rec / "extract-parasitics.json", rec / "sta.json"])
    return joins, models, controls, paths


def local_name(name):
    # Same escaped-identifier flattening as assemble.py. Unescaped bus bits
    # (e.g. cfg[0]) remain bus bits.
    return re.sub(r"\W", "_", name) if "/" in name else name


def wire_model(tiles, models, joins, loops, archive):
    wires = defaultdict(list)
    for tile in tiles:
        prefix = tile + "_" if len(tiles) > 1 else ""

        names = {}
        for wire in models[tile]:
            raw = wire["net"]
            name = prefix + local_name(raw)
            name = joins.get(name, name)
            names[raw] = loops.get(name, name)
        # klt's historical SPEF writer emits each coupling pair in the first
        # net's block. Its STA reader grounds the endpoint in that block.
        seen = set()
        for wire in models[tile]:
            seen.add(wire["net"])
            if wire["net"] in ("VDD", "VSS"):
                continue
            require(wire["rc_model"] == "lumped" and not wire["terminals"]
                    and wire["hub_net"] != wire["net"], "expected a tile gamma-shunt RC")
            name = names[wire["net"]]
            # Ground-equivalent overlap C at unity coupling factor (quiet
            # neighbours). Omit coupling to the same conductor after joining.
            cap = wire["capacitance_ff"] + sum(c["capacitance_ff"] for c in wire["coupled"]
                                                if names[c["net"]] != name
                                                and (not archive or c["net"] not in seen))
            wires[name].append((wire["resistance_ohm"], cap))
    return wires


def write_spef(path, top, pins, wires, extra_ff):
    # Use live linked terminals. The common node is the zero-ohm abutment
    # (or ideal harness jumper); each physical half retains its own R and C.
    eligible = {n for n, terminals in pins.items() if len(terminals) >= 2}
    require(eligible == wires.keys(), f"RC/netlist mismatch: {sorted(eligible ^ wires.keys())}")
    with path.open("w") as f:
        f.write(f'*SPEF "IEEE 1481-1998"\n*DESIGN "{top}"\n*DATE "recorded geometry"\n'
                '*VENDOR "SG13G2 FPGA"\n*PROGRAM "timing/run.py"\n*VERSION "1"\n'
                '*DESIGN_FLOW "PIN_CAP NONE"\n*DIVIDER /\n*DELIMITER :\n*BUS_DELIMITER [ ]\n'
                '*T_UNIT 1 NS\n*C_UNIT 1 FF\n*R_UNIT 1 OHM\n*L_UNIT 1 HENRY\n*PORTS\n')
        for name in sorted(wires):
            for pin, is_port, direction in pins[name]:
                if is_port == "1":
                    f.write(f"{pin} {direction[0].upper()}\n")
        for name, branches in sorted(wires.items()):
            root = f"{name}:1"
            load = extra_ff if name == LOAD_NET else 0
            f.write(f"*D_NET {name} {sum(c for _, c in branches) + load:.6f}\n*CONN\n")
            nodes = []
            for pin, is_port, direction in sorted(pins[name]):
                node = pin.replace("/", ":")
                kind = "*P" if is_port == "1" else "*I"
                f.write(f"{kind} {node} {direction[0].upper()}\n")
                nodes.append(node)
            f.write("*CAP\n")
            for i, (_, c) in enumerate(branches, 1):
                f.write(f"{i} {name}:{i+1} {c:.6f}\n")
            if load:
                f.write(f"{len(branches)+1} {root} {load}\n")
            f.write("*RES\n")
            for i, (r, _) in enumerate(branches, 1):
                f.write(f"{i} {root} {name}:{i+1} {r:.6f}\n")
            for i, node in enumerate(nodes, len(branches)+1):
                f.write(f"{i} {root} {node} 0\n")
            f.write("*END\n")
    return len(eligible)


def specialize_cell(original, cell, variant, inactive):
    removed = set()

    def keep(group):
        pin = re.search(r'\brelated_pin\s*:\s*"(\w+)";', group[0])[1]
        if pin in inactive:
            removed.add(pin)
            return ""
        return group[0]

    body = re.sub(r"^      timing \(\) \{.*?^      \}", keep, original, flags=re.MULTILINE | re.DOTALL)
    require(removed == inactive, f"unmatched timing groups for {variant}")
    return body.replace(f"cell ({cell})", f"cell ({variant})", 1)


def timing_views(lib, masks, work):
    """Copy a cell's characterized tables verbatim except case-inactive groups.

    Match the indentation of the pinned SG13G2 Liberty. Check every requested
    input against the timing groups actually removed. Only the one-output
    combinational switch cells inspected in sta.tcl are eligible.
    """
    original = lib.read_text()
    cells = {m[1]: m[0] for m in re.finditer(r"^  cell \((\w+)\) \{.*?^  \}", original, re.MULTILINE | re.DOTALL)}
    clones, replace = {}, []
    for inst, cell, cut in masks:
        inactive = set(cut.split(","))
        variant = cell + "_fixed_" + "_".join(sorted(inactive))
        if variant not in clones:
            clones[variant] = specialize_cell(cells[cell], cell, variant, inactive)
        replace.append(f'if {{![replace_cell {inst} {lib.stem}/{variant}]}} {{error "replace {inst}"}}')
    require(masks and original.rstrip().endswith("}"), "missing case masks or incomplete Liberty")
    view = work / "fixed.lib"
    view.write_text(original.rstrip()[:-1] + "\n" + "\n".join(clones.values()) + "\n}\n")
    tcl = work / "views.tcl"
    tcl.write_text("\n".join(replace) + "\n")
    return view


def engine(sta, phase, env, work):
    proc = subprocess.run([sta, "-no_init", "-exit", HERE / "sta.tcl"], cwd=work, text=True, check=False,
                          env={**os.environ, **{k: str(v) for k, v in env.items()}, "PHASE": phase},
                          stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if proc.returncode or "TIMING RUN COMPLETE" not in proc.stdout or re.search(r"^Error", proc.stdout, re.MULTILINE):
        raise RuntimeError(proc.stdout[-5000:])
    return proc.stdout.splitlines()


def rows(lines, tag):
    return [line.split("\t")[1:] for line in lines if line.startswith(tag + "\t")]


def path_result(row, tile, links):
    source, target, side, slack, *points = row
    path = [(pin, edge, float(t)) for pin, edge, t in (point.split(",") for point in points)]
    sequence, crossed = [], []
    for pin, _, _ in path:
        pos = tile or ("x2y1" if pin.startswith("stimulus") else pin[:4])
        require(pos in POSITIONS, f"unknown position of {pin}")
        if not sequence or sequence[-1] != pos:
            sequence.append(pos)
    for a, b in itertools.pairwise(sequence):
        dx, dy = int(b[1]) - int(a[1]), int(b[3]) - int(a[3])
        crossed.append({(1, 0): "east", (-1, 0): "west", (0, 1): "south", (0, -1): "north"}[dx, dy])
    # Link names captured below come from actual pins on each side, not just
    # the endpoint coordinates (the S/N excursion returns to its own tile).
    boundary = []
    for (pin1, _, _), (pin2, _, _) in itertools.pairwise(path):
        if pin1[:4] in POSITIONS and pin2[:4] in POSITIONS and pin1[:4] != pin2[:4]:
            require(pin1 in links and links[pin1] == links.get(pin2), f"unexpected crossing {pin1} -> {pin2}")
            boundary.append(links[pin1])
    require(len(crossed) == len(boundary), "tile trace disagrees with boundary pins")
    return {"source": source, "target": target, "side": side, "slack": float(slack), "path": path,
            "sequence": sequence, "boundary": boundary, "kind": "+".join(crossed) or "internal"}


def measure(lib, mode, tiles, *, sta, work, models, joins, loopbacks, forces, stages, active_links,
            extra_ff=0, archive=False):
    tile = tiles[0] if mode == "tile" else None
    if tile:
        top = "logic_tile_routed"
        # Match assemble.py's spelling of escaped scalar names, without
        # changing connectivity or bus indices, for the isolated control.
        source = (TILES / tile / f"{top}.routed.v").read_text()
        verilog = work / "tile.v"
        verilog.write_text(re.sub(r"\\(\S+)(?=\s)", lambda m: re.sub(r"\W", "_", m[1]), source))
    else:
        top = "fabric_2x2"
        verilog = (FAB / "fabric_2x2.lvs.v").resolve()
    harness_tcl = work / "harness.tcl"
    period = read_json(STA_REQUEST)["constraints"]["clock_period_ns"]
    harness_tcl.write_text(f"set period {period}\nset mode {mode}\n"
                           f"set loops {tcl_pairs(loopbacks)}\nset forces {tcl_pairs(forces)}\n"
                           f"set stages {tcl_pairs(stages)}\n")
    env = {"TOP": top, "LIBERTY": lib, "NETLIST": verilog, "CFG_FILE": CFG.resolve()}
    inspection = engine(sta, "inspect", env, work)
    pins, links = defaultdict(list), {}
    for name, pin, is_port, direction in rows(inspection, "PIN"):
        pins[name].append((pin, is_port, direction))
        if name in active_links:
            links[pin] = name
    wires = wire_model(tiles, models, joins, loopbacks if mode == "joined" else {}, archive)
    spef = work / "design.spef"
    eligible = write_spef(spef, top, pins, wires, extra_ff)
    masks = rows(inspection, "CUT")
    if not tile:
        env["LIBERTY"] = timing_views(lib, masks, work)
    lines = engine(sta, "measure", env, work)
    paths = [path_result(row, tile, links) for row in rows(lines, "PATH")]
    diagnostics = [line for line in lines[lines.index("ANNOTATION") + 1:] if not line.startswith("PATH\t") and line != "TIMING RUN COMPLETE"]
    # read_spef issues warnings for unresolved nets/pins; do not turn such a
    # run or an automatically cut feedback path into a published measurement.
    allowed = ("unclocked register/latch pins.", "unconstrained endpoints.")
    for line in inspection + lines:
        if line.startswith("Warning") and not line.endswith(allowed):
            raise ValueError(line)
    require("Found 0 partially unannotated drivers." in diagnostics, "partial RC annotation")
    unannotated = {line.strip() for line in diagnostics[:diagnostics.index("Found 0 partially unannotated drivers.")]
                   if line.startswith(" ")}
    permitted = set() if tile else {pin for pin, value in forces.items() if value != "0"}
    if mode == "joined":
        permitted.update(loopbacks)
    require(f"Found {len(permitted)} unannotated drivers." in diagnostics, "driver count mismatch")
    require(unannotated == permitted, f"unexpected unannotated drivers {unannotated ^ permitted}")
    require(paths, f"{mode} produced no timing paths")
    counts = [len(wires), eligible, len(unannotated), 0]
    return paths, [*counts, sha(spef)], diagnostics, masks


def signature(p):
    return hashlib.sha256("\n".join(f"{pin} {edge}" for pin, edge, _ in p["path"]).encode()).hexdigest()


def tsv(path, headings, data):
    path.write_text("\t".join(headings.split()) + "\n" +
                    "".join("\t".join(map(str, row)) + "\n" for row in data))


def path_row(mode, load, p):
    return [mode, load, p["source"], p["target"], "setup" if p["side"] == "max" else "hold",
            p["kind"], ">".join(p["sequence"]), ",".join(p["boundary"]) or "-",
            p["path"][0][0], p["path"][-1][0], f'{p["slack"]:.6f}', signature(p)]


def check_route(paths, mode, active_links):
    used = set(itertools.chain.from_iterable(p["boundary"] for p in paths))
    require(used == active_links, f"{mode}: wrong active links {used ^ active_links}")
    if mode == "joined":
        for side in ("max", "min"):
            endpoints = {p["target"]: p for p in paths if p["side"] == side}
            require(endpoints.keys() == {f"u{i}" for i in range(6)}, "incomplete six-stage chain")
            final = endpoints["u5"]["path"]
            stage_pins = [endpoints[f"u{i}"]["path"][-1][0] for i in range(6)]
            require([pin for pin, _, _ in final if pin in stage_pins] == stage_pins, "stage order mismatch")
    else:
        for side in ("max", "min"):
            classes = {p["kind"] for p in paths if p["side"] == side}
            require({"internal", "south", "north", "west"} <= classes, f"incomplete {side} path classes")
    for p in paths:
        for (a, _, ta), (b, _, tb) in itertools.pairwise(p["path"]):
            if "/" in a and a.split("/")[0] == b.split("/")[0]:
                require(tb > ta, f"missing characterized cell delay {a} -> {b}")


def compare_load(mode, baseline, loaded, record):
    matches = []
    details = []
    for p in baseline:
        if p["side"] != "max":
            continue
        q = next(q for q in loaded if (q["source"], q["target"], q["side"]) ==
                 (p["source"], p["target"], p["side"]))
        # The core control isolates one westbound hop. The complete joined
        # chain also supplies independent and shared-prefix comparisons.
        if mode == "core" and (p["source"], p["target"]) != ("u2", "u3"):
            continue
        require(signature(p) == signature(q), "load control changed path pins or transitions")
        delta = q["slack"] - p["slack"]
        through_load = LOAD_NET in p["boundary"]
        require(delta < -0.1 if through_load else abs(delta) < 0.000001,
                f"unexpected load response for {p['source']} -> {p['target']}: {delta}")
        matches.append([mode, p["source"], p["target"], through_load, f'{p["slack"]:.6f}',
                        f'{q["slack"]:.6f}', f"{delta:.6f}", signature(p)])
        if mode == "core" or p["target"] in ("u0", "u5"):
            for (pin, edge, before), (_, _, after) in zip(p["path"], q["path"], strict=True):
                details.append([mode, p["source"], p["target"], pin, edge, f"{before:.6f}", f"{after:.6f}"])
    require(any(row[3] for row in matches), "no active load control")
    tsv(record / f"load-{mode}.tsv", "mode launch capture through_load baseline_ns loaded_ns delta_ns pin_edge_sha256", matches)
    tsv(record / f"load-{mode}-trace.tsv", "mode launch capture pin transition baseline_arrival_ns loaded_arrival_ns", details)


def characterize(sta, lib_dir, record, work):
    joins, models, controls, inputs = read_inputs()
    loops, forces, stages = harness()
    request = read_json(STA_REQUEST)
    require(tuple(request["pdk"]["corners"]) == CORNERS and
            request["constraints"] == {"clock_port": "clk", "clock_period_ns": 20, "input_delay_ns": 0,
                                       "output_delay_ns": 0, "propagated_clock": True}, "tile recipe changed")
    active = {f"{tile.lower()}_{direction.lower()}_out[{track}]" for tile, direction, track in
              re.findall(r"^LINK (X\dY\d) ([NESW])1BEG(\d+) ", WIRING.read_text(), re.MULTILINE)}
    require(active <= set(joins.values()) and LOAD_NET in active, "routing manifest/assembly mismatch")
    hashes = {str(path.resolve().relative_to(ROOT)): sha(path) for path in inputs}
    coverage, comparisons, masks_record, diagnostics = [], [], {}, {}
    run_case = partial(measure, sta=sta, work=work, models=models, joins=joins, loopbacks=loops,
                       forces=forces, stages=stages, active_links=active)
    for corner in CORNERS:
        lib = lib_dir / f"sg13g2_stdcell_{corner}.lib"
        digest = sha(lib)
        require(all(c[corner]["deck"]["content_hash"] == "sha256:" + digest for c in controls.values()),
                f"wrong Liberty for {corner}")
        hashes[f"LIB_DIR/{lib.name}"] = digest
        all_paths = []
        for tile in POSITIONS:
            for archive in (False, True):
                paths, annotation, _, _ = run_case(lib, "tile", [tile], archive=archive)
                accounting = "archive" if archive else "symmetric"
                coverage.append([corner, tile, accounting, 0, *annotation])
                for p in paths:
                    side = "setup" if p["side"] == "max" else "hold"
                    ref = controls[tile][corner][f"worst_{side}_path"]
                    start, end = p["path"][0][0], p["path"][-1][0]
                    delta = p["slack"] - ref["slack_ns"]
                    comparisons.append([corner, tile, accounting, side, start, end, f'{p["slack"]:.6f}',
                                        ref["startpoint"], ref["endpoint"], ref["slack_ns"], f"{delta:.6f}"])
                    if archive:
                        require(abs(delta) <= 0.000006 and (start, end) == (ref["startpoint"], ref["endpoint"]),
                                f"historical replay disagrees at {tile} {corner} {side}")

        for mode in ("core", "joined"):
            baseline = None
            for load in ([0, LOAD_FF] if corner == CORNERS[1] else [0]):
                paths, annotation, diag, masks = run_case(lib, mode, POSITIONS, extra_ff=load)
                check_route(paths, mode, active)
                require(masks_record.setdefault(mode, masks) == masks, "corner-dependent routing cuts")
                require(diagnostics.setdefault(mode, diag) == diag, "corner-dependent diagnostics")
                coverage.append([corner, mode, "symmetric", load, *annotation])
                all_paths.extend(path_row(mode, load, p) for p in paths)
                if load:
                    compare_load(mode, baseline, paths, record)
                else:
                    baseline = paths
        tsv(record / f"{corner}.tsv", "mode extra_fF launch capture check class tiles links startpoint endpoint slack_ns pin_edge_sha256",
            all_paths)

    tsv(record / "coverage.tsv", "corner design coupling extra_fF annotated_nets eligible_nets unannotated_drivers partial_drivers spef_sha256", coverage)
    tsv(record / "tile-comparison.tsv", "corner tile coupling check startpoint endpoint measured_ns archive_start archive_end archive_ns delta_ns", comparisons)
    require(masks_record["core"] == masks_record["joined"], "harness changes the inactive switch inputs")
    tsv(record / "case-cuts.tsv", "instance original_cell case_disabled_inputs", masks_record["core"])
    for mode, lines in diagnostics.items():
        (record / f"{mode}-diagnostics.txt").write_text("\n".join(lines) + "\n")
    (record / "inputs.sha256").write_text("".join(f"{h}  {p}\n" for p, h in sorted(hashes.items())))
    (record / "run.txt").write_text(
        f"Base commit {subprocess.check_output(['git', 'rev-parse', 'HEAD'], text=True).strip()}\n"
        f"OpenSTA {subprocess.check_output([sta, '-version'], text=True).strip()}\n"
        f"STA executable sha256 {sha(Path(sta))}\n"
        "python3 layout/fabric-2x2/timing/run.py --sta \"$STA\" --lib-dir \"$LIB_DIR\" --out \"$RECORD\"\n"
        "For each corner and topology, sta -no_init -exit layout/fabric-2x2/timing/sta.tcl runs twice.\n"
        "PHASE=inspect reads original Liberty and linked netlist terminals. PHASE=measure reads SPEF.\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sta", default="sta", help="standalone OpenSTA executable")
    parser.add_argument("--lib-dir", type=Path, required=True, help="sg13g2_stdcell/lib from the recorded PDK")
    parser.add_argument("--out", type=Path, required=True, help="new, append-only record directory")
    args = parser.parse_args()
    sta = shutil.which(args.sta)
    if not sta:
        parser.error(f"cannot find {args.sta}")
    sta = str(Path(sta).resolve())
    out, lib_dir = args.out.resolve(), args.lib_dir.resolve()
    if out.exists():
        parser.error(f"record exists: {out}")
    os.chdir(ROOT)
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=out.parent, prefix=".fabric-timing-") as tmp:
        work = Path(tmp)
        record = work / "record"
        record.mkdir()
        characterize(sta, lib_dir, record, work)
        # Claim the destination only after verification. The sibling rename
        # publishes a complete record atomically over our own empty directory.
        out.mkdir()
        record.rename(out)
    print(out)


if __name__ == "__main__":
    main()
