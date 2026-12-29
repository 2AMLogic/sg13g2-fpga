"""Compare every extracted latch's D and GATE to the simulated reference, keyed by Q."""
import json
import re
import sys
from pathlib import Path

LATCH = "sg13g2_dlhq_1"
EXPECTED_Q = {f"x{x}y{y}_cfg[{bit}]" for x in (1, 2) for y in (1, 2) for bit in range(158)}


def extracted_pins(path):
    """Read the X instances in klt's flat top, using the latch subcircuit's pin order."""
    statements = re.sub(r"\n\+\s*", " ", path.read_text()).splitlines()
    circuit = None
    pin_order = []
    instances = []
    for line in statements:
        words = line.split()
        if not words:
            continue
        if words[0].upper() == ".SUBCKT":
            circuit = words[1]
            if circuit == LATCH:
                pin_order = words[2:]
        elif words[0].upper() == ".ENDS":
            circuit = None
        elif circuit == "fabric_2x2" and words[0].upper().startswith("X") and words[-1] == LATCH:
            instances.append(words[1:-1])
    if set(pin_order) != {"D", "GATE", "Q", "VDD", "VSS"} or len(pin_order) != 5:
        raise ValueError(f"{path}: unexpected {LATCH} subcircuit pins {pin_order}")
    return [dict(zip(pin_order, nets, strict=True)) for nets in instances]


def reference_pins(path):
    """Trace latch inputs through the flat reference's bitwise pass-through assigns."""
    text = path.read_text()
    drivers = dict(re.findall(r"^\s*assign\s+(\S+)\s*=\s*(\S+?)\s*;", text, re.MULTILINE))
    instances = []
    for body in re.findall(rf"^\s*{LATCH}\s+\w+\s*\(([^;]*)\)\s*;", text, re.MULTILINE):
        pins = dict(re.findall(r"\.(\w+)\s*\(\s*([^()\s]+)\s*\)", body))
        for pin in ("D", "GATE"):
            net = pins[pin]
            seen = set()
            while net in drivers:
                if net in seen:
                    raise ValueError(f"{path}: cyclic assign at {net}")
                seen.add(net)
                net = drivers[net]
            pins[pin] = net
        instances.append(pins)
    return instances


def by_q(instances, path):
    indexed = {}
    for pins in instances:
        q = pins["Q"]
        if q in indexed:
            raise ValueError(f"{path}: multiple latches drive {q}")
        indexed[q] = pins
    if indexed.keys() != EXPECTED_Q:
        raise ValueError(f"{path}: missing Q {sorted(EXPECTED_Q - indexed.keys())}, "
                         f"unexpected Q {sorted(indexed.keys() - EXPECTED_Q)}")
    return indexed


def frame_input(net):
    # The geometric check verifies all four pin aliases of each physical frame net.
    # SPICE can name any one of them. Use the external driver on the west or south edge.
    match = re.fullmatch(r"x([12])y([12])_(FrameData|FrameStrobe)(?:_O)?\[(\d+)\]", net)
    if not match:
        return net
    x, y, bus, bit = match.groups()
    edge = f"x1y{y}" if bus == "FrameData" else f"x{x}y2"
    return f"{edge}_{bus}[{bit}]"


def compare(spice, verilog):
    layout = by_q(extracted_pins(spice), spice)
    reference = by_q(reference_pins(verilog), verilog)
    mismatches = []
    for q in sorted(reference):
        for pin in ("D", "GATE"):
            actual = frame_input(layout[q][pin])
            expected = reference[q][pin]
            if actual != expected:
                mismatches.append({"q": q, "pin": pin, "layout": actual, "reference": expected})
    return {"status": "mismatch" if mismatches else "match", "latches": len(layout), "mismatches": mismatches}


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit("usage: check-latches.py EXTRACTED.gate.spice REFERENCE.lvs.v")
    try:
        result = compare(Path(sys.argv[1]), Path(sys.argv[2]))
    except (OSError, ValueError, KeyError) as exc:
        sys.exit(str(exc))
    print(json.dumps(result, indent=2))
    sys.exit(3 if result["mismatches"] else 0)
