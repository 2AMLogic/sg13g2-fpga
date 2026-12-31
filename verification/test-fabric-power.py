#!/usr/bin/env python3
"""Regression tests for layout/fabric-2x2/power/run.py on the committed record.

Tool-free: no PDK, simulator, klt or OpenROAD.
"""
import gzip
import importlib.util
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from unittest import mock
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
RECORD = Path("measurements/20261231-fabric-2x2-power")
SCRIPT = Path("layout/fabric-2x2/power/run.py")

_spec = importlib.util.spec_from_file_location("fabric_power", ROOT / SCRIPT)
power = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(power)


class FabricPower(unittest.TestCase):
    def setUp(self):
        os.chdir(ROOT)  # the runners read repo-relative paths
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.tmp = Path(tmp.name)

    def test_truncated_vcd_is_rejected(self):
        vcd = gzip.decompress((ROOT / RECORD / "window.vcd.gz").read_bytes()).decode()
        ports, instances = power.parse_netlist()
        loops = power.timing.harness()[0]
        nets = power.connectivity(ports, instances, loops)
        power.activity_table(vcd, ports, instances, nets, loops)
        for cut in ("\n#75000\n", "\n#160000"):
            with self.assertRaisesRegex(ValueError, "before the window ends"):
                power.activity_table(vcd.split(cut)[0], ports, instances, nets, loops)

    def test_annotation_differences_are_rejected(self):
        record = self.tmp / "record"
        shutil.copytree(ROOT / RECORD, record)
        power.check_responses(record)
        changes = {
            "partially_unannotated_driver_count": 1,
            "partially_unannotated_driver_sample": ["x2y1_u_sm__217_/X"],
            "unannotated_driver_count": 5,
            "unannotated_driver_sample": ["power_period_ref", "x1y1_e_in[0]", "x1y1_s_in[0]",
                                          "x2y1_u_sm__217_/X"],
            "nets_annotated": 1416,
            "design_nets_annotated": 1416,
        }
        for name in power.RUNS:
            path = record / f"{name}.sta.json"
            original = path.read_text()
            for key, value in changes.items():
                with self.subTest(run=name, key=key):
                    response = json.loads(original)
                    response["spef_annotation"][key] = value
                    path.write_text(json.dumps(response))
                    with self.assertRaisesRegex(ValueError, f"SPEF annotation {key}"):
                        power.check_responses(record)
            path.write_text(original)

    def test_changed_toolchain_pin_invalidates_the_record(self):
        bound = [line.split("  ")[1] for line in (ROOT / RECORD / "inputs.sha256").read_text().splitlines()]
        self.assertIn("flow/toolchain.json", bound)
        # The timing loader also reads files the power record does not bind.
        loaded = [str((ROOT / p).resolve().relative_to(ROOT)) for p in power.timing.read_inputs()[3]]
        for name in [*bound, *loaded]:
            if not name.startswith("PDK/"):
                (self.tmp / name).parent.mkdir(parents=True, exist_ok=True)
                shutil.copyfile(ROOT / name, self.tmp / name)
        shutil.copytree(ROOT / RECORD, self.tmp / RECORD)

        def check():
            return subprocess.run([sys.executable, self.tmp / SCRIPT, "--check", self.tmp / RECORD],
                                  text=True, capture_output=True, check=False)

        self.assertEqual(check().returncode, 0, check().stderr)
        pins = self.tmp / "flow/toolchain.json"
        version = json.loads(pins.read_text())["openroad"]["version"]
        pins.write_text(pins.read_text().replace(version, version + "x"))
        result = check()
        self.assertNotEqual(result.returncode, 0)
        self.assertIn("bound inputs changed: ['flow/toolchain.json']", result.stderr)

    def test_second_run_cannot_take_the_scratch_lock(self):
        lock = self.tmp / "scratch.lock"
        with power.scratch_lock(lock):
            with self.assertRaisesRegex(ValueError, "another run"):
                with power.scratch_lock(lock):
                    pass
        with power.scratch_lock(lock):
            pass

    def test_destination_inside_scratch_is_rejected(self):
        scratch = (ROOT / power.SCRATCH).resolve()
        link = self.tmp / "link"
        link.symlink_to(scratch)
        with mock.patch.object(power, "scratch_lock") as lock, mock.patch.object(power, "produce") as produce:
            for destination in (scratch, scratch / "trial-a", scratch / "record" / "nested",
                                link / "trial-a", ROOT / "measurements" / ".." / power.SCRATCH / "trial-a"):
                with self.subTest(destination=destination):
                    with self.assertRaisesRegex(ValueError, "inside the scratch directory"):
                        power.run(destination)
            lock.assert_not_called()
            produce.assert_not_called()
            outside = ROOT / "measurements" / "judge-trial-b"
            power.run(outside)
            produce.assert_called_once_with(outside)

    def test_publication_is_complete_or_absent(self):
        source, destination = self.tmp / "source", self.tmp / "out" / "record"
        source.mkdir()
        (source / "a").write_text("first")
        (source / "broken").symlink_to("missing")  # the copy fails part way
        with self.assertRaises(OSError):
            power.publish(source, destination)
        self.assertEqual(list(destination.parent.iterdir()), [])
        (source / "broken").unlink()
        power.publish(source, destination)
        (source / "a").write_text("second")
        with self.assertRaises(OSError):
            power.publish(source, destination)
        self.assertEqual((destination / "a").read_text(), "first")
        self.assertEqual(list(destination.parent.iterdir()), [destination])


if __name__ == "__main__":
    unittest.main()
