#!/usr/bin/env python3
"""
File:        scripts/run_regression.py
Holds:       Multi-test, multi-seed VCS regression runner.
Why:         Compiles DUT+TB once, runs all Section 9 tests across configured
             seeds, merges coverage via URG, and writes results/summary.md.
Connects to: sim/Makefile, scripts/parse_logs.py, scripts/merge_coverage.py,
             scripts/make_summary.py.
"""

import argparse
import json
import subprocess
from pathlib import Path

from make_summary import generate_summary
from merge_coverage import parse_urg_reports, run_urg
from parse_logs import parse_log


# Centralized simulator configuration (Section 11.2)
ROOT = Path(__file__).resolve().parent.parent
SIM_DIR = ROOT / "sim"
RESULTS_DIR = ROOT / "results"

# Directed tests run 1 seed; constrained-random tests run multiple seeds.
REGRESSION_SUITE = [
    ("smoke_test", [1]),
    ("addr_sweep_test", [1]),
    ("strobe_test", [1, 2]),
    ("order_test", [1, 2]),
    ("b2b_test", [1]),
    ("concurrent_test", [1, 2, 3]),
    ("slverr_wr_test", [1, 2]),
    ("slverr_rd_test", [1, 2]),
    ("mixed_resp_test", [1, 2]),
    ("decerr_test", [1, 2]),
    ("boundary_test", [1, 2]),
    ("reset_midflight_test", [1, 2]),
    ("unaligned_test", [1]),
    ("prot_test", [1]),
    ("backpressure_test", [1, 2, 3]),
    ("corner_delay_test", [1, 2]),
    ("slow_slave_test", [1]),
    ("stuck_slave_test", [1]),
    ("violation_selftest", [1]),
    ("rand_traffic_test", [1, 2, 3, 4, 5]),
    ("full_random_test", [101, 202, 303, 404, 505]),
]


def run_cmd(cmd: list[str], cwd: Path, dry_run: bool) -> int:
    print("[CMD]", " ".join(cmd))
    if dry_run:
        return 0
    return subprocess.run(cmd, cwd=cwd, check=False).returncode


def main():
    parser = argparse.ArgumentParser(description="Run full AXI4-Lite UVM regression on VCS.")
    parser.add_argument("--dry-run", action="store_true", help="Print commands without executing.")
    parser.add_argument("--skip-compile", action="store_true")
    args = parser.parse_args()

    if not args.skip_compile:
        rc = run_cmd(["make", "clean", "compile"], SIM_DIR, args.dry_run)
        if rc != 0:
            raise SystemExit(rc)

    run_records = []
    for test_name, seeds in REGRESSION_SUITE:
        for seed in seeds:
            cmd = ["make", "run", f"TEST={test_name}", f"SEED={seed}", "COV=1"]
            run_cmd(cmd, SIM_DIR, args.dry_run)
            log_file = SIM_DIR / "logs" / f"{test_name}_s{seed}.log"
            if args.dry_run:
                rec = {
                    "test": test_name,
                    "seed": seed,
                    "status": "DRY_RUN",
                    "uvm_error": "-",
                    "uvm_fatal": "-",
                    "uvm_warning": "-",
                    "first_detector": "-",
                    "log": str(log_file),
                }
            else:
                rec = parse_log(log_file)
                rec["test"] = test_name
                rec["seed"] = seed
            run_records.append(rec)

    if not args.dry_run:
        run_urg([SIM_DIR / "simv.vdb"], SIM_DIR / "urgReport", dry_run=False)
        cov_info = parse_urg_reports(SIM_DIR / "urgReport")
        RESULTS_DIR.mkdir(parents=True, exist_ok=True)
        (RESULTS_DIR / "regression_runs.json").write_text(json.dumps(run_records, indent=2), encoding="utf-8")
        generate_summary(run_records, cov_info, RESULTS_DIR / "summary.md")
    else:
        run_urg([SIM_DIR / "simv.vdb"], SIM_DIR / "urgReport", dry_run=True)


if __name__ == "__main__":
    main()
