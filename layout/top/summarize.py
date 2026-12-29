#!/usr/bin/env python3
"""Reduce a layout/top record to summary.json (issue #250).

Usage: summarize.py <record>
"""
import json
import re
import sys
from pathlib import Path

rec = Path(sys.argv[1])
load = lambda n: json.loads((rec / n).read_text())  # noqa: E731
req, pnr, lvs, drc, erc = (load(n) for n in (
    "place-and-route.request.json", "place-and-route.json", "lvs.json", "drc.json", "erc.json"))
links = [l["net"] for l in load("links.json")["links"]]

# Routed wirelength per net and layer, and each net's pins, from the DEF.
text = (rec / "demo_2x2.def").read_text()
units = float(re.search(r"UNITS DISTANCE MICRONS (\d+)", text)[1])
body = text[re.search(r"^NETS \d+ ;", text, re.M).end():text.index("END NETS")]
nets = {}
for chunk in body.split(";"):
    m = re.match(r"\s*- (\S+)", chunk)
    if not m:
        continue
    name = m[1].replace("\\", "")
    head = chunk.split("+ ")[0]
    lengths = {}
    for layer, points in re.findall(r"(?:ROUTED|NEW) (\w+) ((?:(?:TAPER )?(?:\w+ )?\( [^)]*\) ?)+)", chunk):
        last = None
        for x, y in re.findall(r"\( (\S+) (\S+)(?: \d+)? \)", points):
            here = (last[0] if x == "*" else int(x) / units, last[1] if y == "*" else int(y) / units)
            if last:
                lengths[layer] = lengths.get(layer, 0) + abs(here[0] - last[0]) + abs(here[1] - last[1])
            last = here
    pins = re.findall(r"\( (\S+) (\S+) \)", head[m.end():])
    nets[name] = ({(i, p.replace("\\", "")) for i, p in pins}, lengths)

routed = [n for n in links if n in nets and nets[n][1]
          and {("u_loader", n), ("u_fabric", n)} <= nets[n][0]]
cfg_len = {}
for n in links:
    for layer, length in nets.get(n, (set(), {}))[1].items():
        cfg_len[layer] = cfg_len.get(layer, 0) + length
cfg_um = sum(cfg_len.values())
all_um = sum(sum(l.values()) for _, l in nets.values())

die = req["floorplan"]["die_area_um"]
top_um2 = (die[2] - die[0]) * (die[3] - die[1])
sizes = {}
for inst, lef in (("u_loader", "cfg_loader.lef"), ("u_fabric", "fabric_2x2.lef")):
    w, h = (float(v) for v in re.search(r"SIZE (\S+) BY (\S+) ;", (rec / lef).read_text()).groups())
    sizes[inst] = w * h
outside = top_um2 - sum(sizes.values())
# Track pitch of each routing layer (sg13g2_tech.lef), for the track footprint.
PITCH = {"Metal2": 0.48, "Metal3": 0.42, "Metal4": 0.48, "Metal5": 0.42}
footprint = sum(l * PITCH[layer] for layer, l in cfg_len.items())

gates = erc["gates"]
labels = lambda g: g.get("net") if isinstance(g.get("net"), list) else (g.get("net") or "").split(",")  # noqa: E731
by_label = {}
for g in gates:
    for n in labels(g):
        by_label.setdefault(n, []).append(g["antenna_verdict"])
verdicts = {}
for g in gates:
    verdicts[g["antenna_verdict"]] = verdicts.get(g["antenna_verdict"], 0) + 1

pinned = load("erc-pinned.json")
def counts(block):
    """A coverage block with each list reduced to its length."""
    return {k: len(v) if isinstance(v, list) else v for k, v in block.items()}


status = lambda n: load(n)["status"] if (rec / n).exists() else None  # noqa: E731
summary = {
    "record": rec.name, "issue": 250, "top": "demo_2x2",
    "connections": {"required": len(links), "routed": len(routed),
                    "unrouted": sorted(set(links) - set(routed))[:20]},
    "route_drc_violations": pnr["route_drc_violation_count"],
    "router_antenna_violations": pnr["antenna_violation_count"],
    "drc": drc["status"],
    "drc_coverage": {k: v for k, v in counts(drc["coverage"]).items() if k in (
        "rules_checked", "rules_skipped", "unchecked_rules", "unmodeled_rules", "checked", "skipped", "inapplicable")},
    "lvs": {"status": lvs["status"], "power_connectivity": lvs["power_connectivity"]["status"]},
    "erc": {"erc_status": erc["erc_status"], "status": erc["status"], "gate_count": erc["gate_count"],
            "antenna_verdicts": verdicts, "finding_count": erc["erc_finding_count"],
            "antenna_tables_omitted": erc.get("antenna_tables_omitted"),
            "connectivity_coverage": counts(erc["erc_coverage"]),
            "antenna_coverage": counts(erc["coverage"]),
            "antenna_rules_not_evaluated": [r["rule"] for r in erc["antenna_rules_not_evaluated"]],
            "gates_with_credit_eligible_diffusion": sum(
                bool(g.get("antenna_diode", {}).get("credit_eligible")) for g in gates),
            "klt": erc["provenance"].get("klt_version"),
            "pinned_release_without_diode_credit": {
                "klt": pinned["provenance"].get("klt_version"), "status": pinned["status"],
                "erc_status": pinned["erc_status"],
                "gates_over_limit": sum(g["antenna_verdict"] == "violate" for g in pinned["gates"])},
            "supply_islands": {n["name"]: n["matched_islands"] for n in erc["nets"]},
            "cfg_links_with_only_graded_gates": sum(
                1 for n in links if by_label.get(n) and set(by_label[n]) <= {"pass", "violate"})},
    "controls": {"open_wire_lvs": status("control/open-lvs.json"),
                 "swapped_reference_lvs": status("control/swap-lvs.json"),
                 "cut_supply_erc": load("control/cut-erc.json")["erc_status"],
                 "cut_supply_findings": [{k: f.get(k) for k in ("rule", "net", "other_net")}
                                         for f in load("control/cut-erc.json")["erc_findings"]]},
    "frame_stream_test_rc": int((rec / "bench.rc").read_text()),
    "area": {
        "method": "top = die of place-and-route.request.json; macros = their LEF SIZE; "
                  "outside_macros = top - loader - fabric. The share for the 632 wires is outside_macros "
                  "times their fraction of the top's routed wirelength. track_footprint is their "
                  "length on each layer times that layer's track pitch (wires also cross the macros).",
        "top_um2": round(top_um2, 1), "loader_um2": round(sizes["u_loader"], 1),
        "fabric_um2": round(sizes["u_fabric"], 1), "outside_macros_um2": round(outside, 1),
        "cfg_wires_um2": round(outside * cfg_um / all_um, 1),
        "cfg_wires_share_of_top": round(outside * cfg_um / all_um / top_um2, 4),
        "cfg_track_footprint_um2": round(footprint, 1),
    },
    "wirelength_um": {"cfg_632": round(cfg_um, 1), "all_top_nets": round(all_um, 1),
                      "cfg_by_layer": {k: round(v, 1) for k, v in sorted(cfg_len.items())}},
    "timing": load("timing.json")["corners"] if (rec / "timing.json").exists() else None,
}
(rec / "summary.json").write_text(json.dumps(summary, indent=1) + "\n")
print(json.dumps({k: summary[k] for k in ("connections", "drc", "lvs", "controls", "area", "wirelength_um")}))
