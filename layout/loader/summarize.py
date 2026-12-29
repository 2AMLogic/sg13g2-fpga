#!/usr/bin/env python3
"""Reduce a layout/loader record (issue #234) to summary.json: the verdicts
and figures the measurement record cites, each read from an envelope of the
record and named by the file it came from. Never judges: a missing envelope
is `null`, a failing one its failing status.

Usage: summarize.py <record dir>   (writes <record dir>/summary.json, or
                                    prints it with --print)
"""
import json
import os
import re
import sys

FABRIC_UM2 = 204.63 ** 2  # the 2x2 fabric: four 102.315 um tiles


def load(path):
    try:
        with open(path) as fh:
            return json.load(fh)
    except (OSError, ValueError):
        return None


def rc(rec, step):
    p = os.path.join(rec, step + ".rc")
    try:
        with open(p) as fh:
            return int(fh.read().split()[0])
    except (OSError, ValueError, IndexError):
        return None


def grep(path, pattern):
    """The lines matching pattern in the file, or in every *.sim.log under the directory; None if absent."""
    try:
        files = sorted(f for f in os.listdir(path) if f.endswith(".sim.log")) if os.path.isdir(path) else [""]
        out = []
        for f in files:
            with open(os.path.join(path, f), errors="replace") as fh:
                out += [f"{f}: {line.rstrip()}" for line in fh if re.search(pattern, line)]
        return out
    except OSError:
        return None


def sha256(path):
    import hashlib
    try:
        with open(path, "rb") as fh:
            return hashlib.sha256(fh.read()).hexdigest()
    except OSError:
        return None


def eco_summary(eco):
    """The post-route ECO, or None for a record without one. The `layout`
    block above it is place-and-route's report, taken before the ECO."""
    if not eco:
        return None
    block = eco.get("eco") or {}
    routing = block.get("routing") or {}
    return {
        "status": eco.get("status"),
        "klt": (eco.get("provenance") or {}).get("klt_version"),
        "inserted_buffers": (block.get("edits") or {}).get("inserted_buffers"),
        "route_drc_violation_count": routing.get("route_drc_violation_count"),
        "unrouted_net_count": routing.get("unrouted_net_count"),
    }


def summarize(rec):
    pnr = load(os.path.join(rec, "place-and-route.json")) or {}
    eco = load(os.path.join(rec, "eco.json"))
    sta = load(os.path.join(rec, "sta.json")) or {}
    drc = load(os.path.join(rec, "drc.json")) or {}
    lvs = load(os.path.join(rec, "lvs.json")) or {}
    erc = load(os.path.join(rec, "erc.json")) or {}
    synth = load(os.path.join(rec, "synthesize.json")) or {}
    sweep = load(os.path.join(rec, "sweep", "sweep.json"))
    control = load(os.path.join(rec, "control", "control.json"))
    bench_dir = os.path.join(rec, "bench")

    die = pnr.get("die_area_um2")
    # The pins as placed, per die edge, in order along the edge, each group
    # run-compressed to its tile (or `stream`): the pin plan's check.
    edges = {}
    for pin in pnr.get("pins") or []:
        edges.setdefault(pin.get("edge"), []).append(pin)
    pins = {}
    for edge, ps in edges.items():
        key = (lambda q: q["x_um"]) if edge in ("north", "south") else (lambda q: q["y_um"])
        runs = []
        for q in sorted(ps, key=key):
            g = q["name"].split("_cfg")[0] if "_cfg" in q["name"] else q["name"]
            g = "stream" if g in ("clk", "rst_n", "word_valid", "loaded") or g.startswith(("word[", "error[")) else g
            if runs and runs[-1][0] == g:
                runs[-1][1] += 1
            else:
                runs.append([g, 1])
        coords = [key(q) for q in ps]
        pins[edge] = {"count": len(ps), "from_um": min(coords), "to_um": max(coords),
                      "groups_in_order": [f"{g} x{n}" for g, n in runs]}
    out = {
        "record": os.path.basename(os.path.normpath(rec)),
        "top": pnr.get("hdl_toplevel"),
        "tools": {
            "klt": (pnr.get("provenance") or {}).get("klt_version"),
            "klt_git_commit": (pnr.get("provenance") or {}).get("klt_git_commit"),
            "klayout": (pnr.get("provenance") or {}).get("klayout_version"),
            "openroad": pnr.get("engine_version"),
            "yosys": synth.get("engine_version"),
            "pdk": ((pnr.get("provenance") or {}).get("pdk") or {}).get("version"),
            "deck": ((synth.get("provenance") or {}).get("deck") or {}).get("name"),
        },
        "exit_codes": {s: rc(rec, s) for s in ("synthesize", "place-and-route", "eco", "from-def", "drc", "extract", "lvs", "erc",
                                                 "extract-parasitics", "sta")},
        "mapped_cells": {"count": synth.get("instance_count"), "area_um2": synth.get("area_um2")},
        "layout": {
            "status": pnr.get("status"),
            "stage_reached": pnr.get("stage_reached"),
            "utilization_pct_target": ((load(os.path.join(rec, "place-and-route.request.json")) or {})
                                       .get("floorplan") or {}).get("utilization_pct"),
            "utilization_pct_floorplan": ((pnr.get("stages") or [{}])[0] or {}).get("utilization_pct"),
            "die_area_um2": die,
            "core_area_um2": pnr.get("core_area_um2"),
            "utilization_pct_as_built": pnr.get("utilization_pct"),
            "ratio_to_fabric_die": round(die / FABRIC_UM2, 3) if die else None,
            "fabric_die_um2": round(FABRIC_UM2, 1),
            "wirelength_um": pnr.get("wirelength_um"),
            "route_drc_violation_count": pnr.get("route_drc_violation_count"),
            "antenna_violation_count": pnr.get("antenna_violation_count"),
            "global_route_overflow": ((pnr.get("congestion") or {}).get("global_route") or {}).get("total_overflow"),
            "pins_by_edge": pins,
            "gds_sha256": sha256(os.path.join(rec, "cfg_loader.gds")),
            "routed_netlist_sha256": sha256(os.path.join(rec, "cfg_loader.routed.v")),
        },
        "eco": eco_summary(eco),
        "drc": {"status": drc.get("status"), "violations": drc.get("violation_count"),
                "rules_skipped": drc.get("coverage", {}).get("rules_skipped")
                if isinstance(drc.get("coverage"), dict) else drc.get("rules_skipped")},
        "lvs": {"status": lvs.get("status"), "power_connectivity": (lvs.get("power_connectivity") or {}).get("status"),
                "mismatch_count": lvs.get("mismatch_count")},
        "erc": {"status": erc.get("status"), "erc_status": erc.get("erc_status"),
                "finding_count": erc.get("erc_finding_count"),
                "gates": erc.get("gate_count"),
                "nets": {n.get("name"): {"matched_islands": n.get("matched_islands")}
                         for n in (erc.get("nets") or []) if isinstance(n, dict)},
                "findings": [f.get("code") or f.get("check") or f.get("type") for f in (erc.get("erc_findings") or [])]
                if isinstance(erc.get("erc_findings"), list) else erc.get("erc_findings")},
        "sta": {
            "period_ns": ((sta.get("clock_targets") or {}).get("clocks") or [{}])[0].get("period_ns"),
            "clock_mode": sta.get("clock_mode"),
            "spef_annotation": ((sta.get("corners") or [{}])[0] or {}).get("spef_annotation", {}).get("annotation_complete")
            if sta.get("corners") else None,
            "corners": [
                {k: c.get(k) for k in ("corner", "worst_slack_ns", "worst_hold_slack_ns", "setup_violation_count",
                                        "hold_violation_count", "timing_status", "clock_skew_ns")}
                | {"worst_setup_path": {k: (c.get("worst_setup_path") or {}).get(k)
                                        for k in ("check_type", "startpoint", "endpoint", "slack_ns")},
                   "worst_hold_path": {k: (c.get("worst_hold_path") or {}).get(k)
                                       for k in ("check_type", "startpoint", "endpoint", "slack_ns")},
                   "clock_propagation": {k: (c.get("clock_propagation") or {}).get(k)
                                         for k in ("clock_sinks", "max_network_latency_ns")},
                   "max_transition_violations": ((c.get("electrical_checks") or {}).get("max_transition") or {}).get("violation_count"),
                   "max_capacitance_violations": ((c.get("electrical_checks") or {}).get("max_capacitance") or {}).get("violation_count")}
                for c in (sta.get("corners") or [])
            ],
        },
        "sta_classes": {
            corner: {name: {k: row.get(k) for k in ("endpoints_reachable", "endpoints_timed", "endpoints_uncovered",
                                                    "violations", "worst")}
                     for name, row in classes.items()}
            for corner, classes in (load(os.path.join(rec, "sta-classes.json")) or {}).items()
        } or None,
        "sweep": sweep,
        "control": control,
        "bench": {
            "routed_netlist_sha256": sha256(os.path.join(bench_dir, "cfg_loader_routed.v")),
            "verdicts": grep(os.path.join(bench_dir, "logs"), r"^(PASS|FAIL|REJECT): |^loader: |^config: ") if os.path.isdir(bench_dir) else None,
        },
    }
    if eco:
        provenance = eco.get("provenance") or {}
        out["tools"]["klt_eco"] = provenance.get("klt_version")
        out["tools"]["klt_eco_git_commit"] = provenance.get("klt_git_commit")
    if out["drc"]["rules_skipped"] is None:
        out["drc"]["rules_skipped"] = drc.get("rules_skipped")
    return out


def main(argv):
    if len(argv) != (2 if argv[:1] == ["--print"] else 1):
        print(__doc__)
        return 2
    rec = argv[-1]
    out = summarize(rec)
    text = json.dumps(out, indent=2) + "\n"
    if argv[0] == "--print":
        sys.stdout.write(text)
        return 0
    path = os.path.join(rec, "summary.json")
    if os.path.exists(path):
        raise SystemExit(f"{path} exists; records are append-only")
    with open(path, "w") as fh:
        fh.write(text)
    print(path)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
