#!/usr/bin/env python3
"""
File:        scripts/run_bug_sweep.py
Holds:       Automated mutation study runner sweeping BUG_01..BUG_15.
Why:         Rebuilds DUT with each BUG_ID enabled, runs targeted/core tests,
             and generates results/bug_sweep.md (Section 10 & 11).
Connects to: sim/Makefile, scripts/parse_logs.py, docs/bug_log.md.
"""

import argparse
import subprocess
from pathlib import Path

from parse_logs import parse_log


ROOT = Path(__file__).resolve().parent.parent
SIM_DIR = ROOT / "sim"
RESULTS_DIR = ROOT / "results"

BUG_IDS = [f"BUG_{i:02d}" for i in range(1, 16)]

# Ordered from fastest directed smoke checks to full stress so first detector is clear.
SWEEP_TESTS = [
    ("smoke_test", 1),
    ("boundary_test", 1),
    ("decerr_test", 1),
    ("strobe_test", 1),
    ("order_test", 1),
    ("b2b_test", 1),
    ("concurrent_test", 1),
    ("slverr_wr_test", 1),
    ("slverr_rd_test", 1),
    ("prot_test", 1),
    ("backpressure_test", 1),
    ("reset_midflight_test", 1),
    ("rand_traffic_test", 1),
]


def run_cmd(cmd: list[str], cwd: Path, dry_run: bool) -> int:
    print("[CMD]", " ".join(cmd))
    if dry_run:
        return 0
    return subprocess.run(cmd, cwd=cwd, check=False).returncode


def main():
    parser = argparse.ArgumentParser(description="Run BUG_01..BUG_15 mutation sweep on VCS.")
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--bugs", nargs="*", default=BUG_IDS)
    args = parser.parse_args()

    rows = []
    for bug in args.bugs:
        rc = run_cmd(["make", "clean", "compile", f"BUG={bug}", "COV=0"], SIM_DIR, args.dry_run)
        if rc != 0 and not args.dry_run:
            rows.append((bug, "COMPILE_ERR", "-", "-", "Compile failed"))
            continue

        detected = False
        first_det = "-"
        det_test = "-"
        caught_seeds = 0

        for test_name, seed in SWEEP_TESTS:
            run_cmd(["make", "run", f"TEST={test_name}", f"SEED={seed}", "COV=0"], SIM_DIR, args.dry_run)
            if args.dry_run:
                continue
            rec = parse_log(SIM_DIR / "logs" / f"{test_name}_s{seed}.log")
            if rec["status"] == "FAIL":
                caught_seeds += 1
                if not detected:
                    detected = True
                    first_det = rec["first_detector"]
                    det_test = f"{test_name} (seed {seed})"

        if args.dry_run:
            rows.append((bug, "DRY_RUN", "-", "-", "-"))
        else:
            rows.append((bug, "YES" if detected else "NO", first_det, det_test, f"{caught_seeds}/{len(SWEEP_TESTS)}"))

    if not args.dry_run:
        RESULTS_DIR.mkdir(parents=True, exist_ok=True)
        out = RESULTS_DIR / "bug_sweep.md"
        lines = [
            "# Bug Injection Sweep Results (`results/bug_sweep.md`)",
            "",
            "| Bug ID | Detected? | First Detector | First Detecting Test | Tests Failing |",
            "|---|---|---|---|---|",
        ]
        for bug, det, fdet, dtest, cnt in rows:
            lines.append(f"| `{bug}` | **{det}** | {fdet} | {dtest} | {cnt} |")
        out.write_text("\n".join(lines) + "\n", encoding="utf-8")
        print(f"Wrote {out}")


if __name__ == "__main__":
    main()
