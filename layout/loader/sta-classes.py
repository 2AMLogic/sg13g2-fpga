#!/usr/bin/env python3
"""Split the loader's STA by path class (issue #237).

`klt sta` reports one setup and one hold violation count per corner, so it
cannot say whether register-to-register hold passed while an input path
failed. This reruns OpenSTA per corner on the script `klt sta` itself
generated (kept in <record>/sta.tcl/), with layout/loader/sta-classes.tcl
appended, and writes <record>/sta-classes/<corner>.log and
<record>/sta-classes.json. Run from the repo root while the DEF and SPEF the
scripts name still exist (layout/loader/run.sh does).

Usage: sta-classes.py <record dir>
Exit: 0 every class covered with no violation; 3 violations or uncovered
endpoints (both listed in the JSON); 1 the engine or its output failed.
"""
import glob
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
CLASSES = [f"{kind}_{check}" for kind, checks in (
    ("register_to_register", ("hold", "setup")), ("data_input", ("hold", "setup")),
    ("reset", ("removal", "recovery")), ("output", ("hold", "setup")),
) for check in checks]


def path_row(fields):
    check, start, end, slack = fields
    return {"check_type": check, "startpoint": start, "endpoint": end,
            "slack_ns": round(float(slack) * 1e9 if abs(float(slack)) < 1e-6 else float(slack), 6)}


def parse(text):
    """The per-class rows of one corner's log."""
    classes, violations, missing, done = {}, {}, {}, False
    for line in text.splitlines():
        tag, *f = line.split("\t")
        if tag == "KLT237_VIOLATION":
            violations.setdefault(f[0], []).append(path_row(f[1:]))
        elif tag == "KLT237_MISSING":
            missing.setdefault(f[0], []).append(f[1])
        elif tag == "KLT237_CLASS":
            name, in_class, reachable, timed, miss, bad = f[0], *map(int, f[1:6])
            classes[name] = {
                "endpoints_in_class": in_class, "endpoints_reachable": reachable,
                "endpoints_timed": timed, "endpoints_uncovered": miss, "violations": bad,
                "worst": path_row(f[6:]) if len(f) == 10 else None,
            }
        elif tag == "KLT237_DONE":
            done = True
    if not done or sorted(classes) != sorted(CLASSES):
        raise ValueError("incomplete class report")
    for name, row in classes.items():
        row["violating_paths"] = violations.get(name, [])
        row["uncovered_endpoints"] = missing.get(name, [])
    return classes


def main(argv):
    if len(argv) != 1:
        print(__doc__)
        return 2
    record = os.path.relpath(argv[0])
    with open(os.path.join(record, "sta.json")) as fh:
        sta = json.load(fh)
    with open(os.path.join(HERE, "sta-classes.tcl")) as fh:
        queries = fh.read()
    out_dir = os.path.join(record, "sta-classes")
    os.makedirs(out_dir, exist_ok=True)
    result, clean = {}, True
    for corner in (c["corner"] for c in sta["corners"]):
        # klt names the script after the DEF's stem: cfg_loader_eco after an ECO.
        pattern = os.path.join(record, "sta.tcl", f"sta_cfg_loader*__{corner}.tcl")
        matches = sorted(glob.glob(pattern))
        if len(matches) != 1:
            print(f"expected one STA script matching {pattern}, found {len(matches)}: {matches}", file=sys.stderr)
            return 1
        with open(matches[0]) as fh:
            base = fh.read()
        script = os.path.join(out_dir, f"{corner}.tcl.in")
        with open(script, "w") as fh:
            fh.write(base + "\n" + queries)
        # The docker openroad wrapper mounts $PWD and $PDK_ROOT only.
        root = base.split("read_lef ", 1)[1].split("/ihp-sg13g2/", 1)[0]
        run = subprocess.run(["openroad", "-no_init", "-exit", script],
                             capture_output=True, text=True, env={**os.environ, "PDK_ROOT": root})
        os.remove(script)  # sta.tcl/ plus sta-classes.tcl reproduce it
        kept = [ln for ln in run.stdout.splitlines() if ln.startswith("KLT237_")]
        with open(os.path.join(out_dir, f"{corner}.log"), "w") as fh:
            fh.write("\n".join(kept) + "\n")
        try:
            if run.returncode != 0:
                raise ValueError(f"openroad exited {run.returncode}")
            result[corner] = parse(run.stdout)
        except ValueError as exc:
            print(f"{corner}: {exc}\n{run.stdout[-3000:]}\n{run.stderr[-3000:]}", file=sys.stderr)
            return 1
        for name in CLASSES:
            row = result[corner][name]
            worst = row["worst"]["slack_ns"] if row["worst"] else None
            print(f"{corner:18} {name:28} timed {row['endpoints_timed']:4}/{row['endpoints_reachable']:4}"
                  f" violations {row['violations']:5} worst {worst}")
            clean &= not (row["violations"] or row["endpoints_uncovered"] or not row["endpoints_timed"])
    with open(os.path.join(record, "sta-classes.json"), "w") as fh:
        json.dump(result, fh, indent=2)
        fh.write("\n")
    return 0 if clean else 3


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
