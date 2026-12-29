#!/usr/bin/env python3
"""The joined top `demo_2x2`: its connection list and its two netlists.

The connection list is by name, and is all this file decides: the loader's
`<tile>_cfg[i]` drives the fabric's `<tile>_cfg[i]`; every other port of
either macro is a top-level port of the same name. From it:

  demo_2x2.v      the two macros as instances (what place-and-route reads)
  demo_2x2.lvs.v  flat: each macro's committed gate-level netlist inlined once
                  and wired by the connection list (the LVS reference, and the
                  netlist the frame stream test and STA run on)
The place-and-route netlist leaves out the ports in AT_PAD; the reference has
them.
  links.json      the 632 connections

Usage: netlist.py <loader.routed.v> <fabric.lvs.v> <outdir> [--swap A B]
  --swap A B   for the LVS negative control: exchange the two named cfg nets
               at the fabric's inputs in the flat reference only
"""
import argparse
import json
import re
from pathlib import Path

TOP = "demo_2x2"
TILES = ("x1y1", "x2y1", "x1y2", "x2y2")
CFG_BITS = 158
#: Ports that stay on the loader's own pin pads: place-and-route draws no wire
#: for them (stitch.py labels them in the top cell). A wire from a die edge to
#: these pads puts some of the loader's input gates over the antenna limit, and
#: an input port has no diffusion on the net to earn a higher one.
AT_PAD = ("word",)
LINKS = [f"{t}_cfg[{i}]" for t in TILES for i in range(CFG_BITS)]

DECL = re.compile(r"^\s*(input|output|wire)\s+(?:\[(\d+):(\d+)\]\s*)?(\\\S+\s|\w+)\s*;")


def module(path, name):
    body = re.search(rf"^module {name}\s*\(.*?\);(.*?)^endmodule", Path(path).read_text(), re.M | re.S)[1]
    ports, wires, rest = {}, [], []
    for line in body.splitlines():
        m = DECL.match(line.split("//")[0])
        if not m:
            rest.append(line)
        elif m[1] == "wire":
            wires.append((m[2], m[3], m[4].strip()))
        else:
            ports[m[4].strip()] = (m[1], None if m[2] is None else (int(m[2]), int(m[3])))
    return ports, wires, "\n".join(rest)


def bits(name, rng):
    return [name] if rng is None else [f"{name}[{i}]" for i in range(rng[1], rng[0] + 1)]


def top_ports(macros):
    """Top-level ports: every macro port that is not a cfg link."""
    out = {}
    for ports, _, _ in macros:
        for name, (direction, rng) in ports.items():
            if not re.fullmatch(r"x\dy\d_cfg", name):
                assert name not in out, f"both macros have a port {name}"
                out[name] = (direction, rng)
    return out


def header(ports):
    lines = [f"module {TOP} ({', '.join(ports)});"]
    for name, (direction, rng) in ports.items():
        lines.append(f"  {direction} {'' if rng is None else f'[{rng[0]}:{rng[1]}] '}{name};")
    lines += [f"  wire [{CFG_BITS - 1}:0] {t}_cfg;" for t in TILES]
    return lines


def escape(name):
    return f"\\{name} "


def rename(text, mapping):
    """Replace every identifier of a netlist body by its flat name."""
    token = re.compile(r"(\.\w+)|(\\\S+)\s|\b([A-Za-z_]\w*)\b(\s*\[\d+\])?|(\d+'[bh]\w+)")

    def sub(m):
        if m[1] or m[5]:
            return m[0]
        name = m[2][1:] if m[2] else m[3]
        index = (m[4] or "").strip()
        if name in mapping:
            return mapping[name](index)
        return m[0]

    return token.sub(sub, text)


def flat_macro(prefix, parsed, swap):
    ports, wires, body = parsed
    mapping, decls = {}, []
    for name, (_, rng) in ports.items():
        if re.fullmatch(r"x\dy\d_cfg", name):
            def net(index, name=name):
                bit = name + index
                assert index, f"unindexed use of {name}"
                return swap.get(bit, bit)
            mapping[name] = net
        else:
            mapping[name] = lambda index, name=name: name + index
    for hi, lo, name in wires:
        plain = name[1:] if name.startswith("\\") else name
        flat = prefix + re.sub(r"\W", "_", plain)
        rng = "" if hi is None else f"[{hi}:{lo}] "
        assert f"  wire {flat};" not in decls, f"wire names collide: {flat}"
        decls.append(f"  wire {rng}{flat};")
        mapping[plain] = lambda index, flat=flat: flat + index
    cells = set()

    def instance(m):
        plain = m[2][1:] if m[2].startswith("\\") else m[2]
        flat = prefix + re.sub(r"\W", "_", plain.strip())
        assert flat not in cells, f"instance names collide: {flat}"
        cells.add(flat)
        return f"{m[1]} {flat} ("

    # Protect instance names and cell names before renaming the nets.
    held = []

    def hold(m):
        held.append(instance(m))
        return f"@{len(held) - 1}@"

    body = re.sub(r"\b(sg13g2_\w+)\s+(\\\S+\s+|\w+\s*)\(", hold, body)
    body = rename(body, mapping)
    body = re.sub(r"@(\d+)@", lambda m: held[int(m[1])], body)
    return decls, body, len(cells)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("loader")
    ap.add_argument("fabric")
    ap.add_argument("outdir", type=Path)
    ap.add_argument("--swap", nargs=2)
    a = ap.parse_args()
    loader, fabric = module(a.loader, "cfg_loader"), module(a.fabric, "fabric_2x2")
    for t in TILES:
        assert loader[0][f"{t}_cfg"] == ("output", (CFG_BITS - 1, 0))
        assert fabric[0][f"{t}_cfg"] == ("input", (CFG_BITS - 1, 0))
    ports = top_ports([loader, fabric])
    a.outdir.mkdir(parents=True, exist_ok=True)

    hier = header({n: p for n, p in ports.items() if n not in AT_PAD})
    for inst, cell, parsed in (("u_loader", "cfg_loader", loader), ("u_fabric", "fabric_2x2", fabric)):
        conns = ",\n".join(f"    .{n}({n})" for n in parsed[0] if n not in AT_PAD)
        hier.append(f"  {cell} {inst} (\n{conns});")
    (a.outdir / f"{TOP}.v").write_text("\n".join(hier + ["endmodule", ""]))

    swap = {} if not a.swap else {a.swap[0]: a.swap[1], a.swap[1]: a.swap[0]}
    flat = [f"// {TOP}.lvs.v -- generated by layout/top/netlist.py (issue #250); do not edit.", *header(ports)]
    count = {}
    for prefix, parsed, sw in (("ldr_", loader, {}), ("fab_", fabric, swap)):
        decls, body, count[prefix] = flat_macro(prefix, parsed, sw)
        flat += decls + [body]
    (a.outdir / f"{TOP}.lvs.v").write_text("\n".join(flat + ["endmodule", ""]))
    links = [{"net": n, "from": f"u_loader/{n}", "to": f"u_fabric/{n}"} for n in LINKS]
    (a.outdir / "links.json").write_text(json.dumps({"top": TOP, "links": links}, indent=1) + "\n")
    print(f"{TOP}: {len(links)} cfg links, {len(ports)} top ports, cells {count}")


if __name__ == "__main__":
    main()
