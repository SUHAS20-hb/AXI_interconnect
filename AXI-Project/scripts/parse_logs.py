#!/usr/bin/env python3
"""
File:        scripts/parse_logs.py
Holds:       VCS/UVM log parser extracting error/warning/fatal counts, SVA triggers,
             and PASS/FAIL classification.
Why:         Automates log triage across regression and bug sweeps (Section 11).
Connects to: scripts/run_regression.py, scripts/run_bug_sweep.py, make_summary.py.
"""

import argparse
import json
import re
from pathlib import Path


UVM_SUMMARY_RE = {
    "uvm_info": re.compile(r"^UVM_INFO\s*:\s*(\d+)", re.MULTILINE),
    "uvm_warning": re.compile(r"^UVM_WARNING\s*:\s*(\d+)", re.MULTILINE),
    "uvm_error": re.compile(r"^UVM_ERROR\s*:\s*(\d+)", re.MULTILINE),
    "uvm_fatal": re.compile(r"^UVM_FATAL\s*:\s*(\d+)", re.MULTILINE),
}

SVA_FAIL_RE = re.compile(r"\[SVA_FAIL\]\s+\[(\w+)\]")
SVA_EXP_RE = re.compile(r"\[SVA_EXP\]\s+\[(\w+)\]")
SB_ERR_RE = re.compile(r"\[(SB_\w+)\]")
WATCHDOG_RE = re.compile(r"\[WATCHDOG\]\s+(Expected watchdog timeout|Bus stalled)")
TEST_DONE_RE = re.compile(r"UVM Report Summary")


def parse_log(log_path: Path) -> dict:
    text = log_path.read_text(encoding="utf-8", errors="replace")

    counts = {}
    for key, pat in UVM_SUMMARY_RE.items():
        m = pat.search(text)
        counts[key] = int(m.group(1)) if m else None

    sva_fails = sorted(set(SVA_FAIL_RE.findall(text)))
    sva_expected = sorted(set(SVA_EXP_RE.findall(text)))
    sb_errors = sorted(set(SB_ERR_RE.findall(text)))
    wd_matches = WATCHDOG_RE.findall(text)

    # Determine first detector category for bug-sweep classification.
    first_detector = "NONE"
    for line in text.splitlines():
        if "[SVA_FAIL]" in line:
            m = SVA_FAIL_RE.search(line)
            first_detector = f"SVA ({m.group(1)})" if m else "SVA"
            break
        if any(tag in line for tag in ("[SB_", "UVM_ERROR")) and "UVM_ERROR :" not in line:
            m = SB_ERR_RE.search(line)
            first_detector = f"Scoreboard ({m.group(1)})" if m else "UVM_ERROR"
            break
        if "[WATCHDOG]" in line and "Bus stalled" in line:
            first_detector = "Watchdog"
            break
        if "UVM_FATAL" in line and "UVM_FATAL :" not in line:
            first_detector = "UVM_FATAL"
            break

    completed = bool(TEST_DONE_RE.search(text))
    err_cnt = counts["uvm_error"] if counts["uvm_error"] is not None else -1
    fatal_cnt = counts["uvm_fatal"] if counts["uvm_fatal"] is not None else -1
    warn_cnt = counts["uvm_warning"] if counts["uvm_warning"] is not None else 0

    passed = completed and (err_cnt == 0) and (fatal_cnt == 0)

    return {
        "log": str(log_path),
        "completed": completed,
        "status": "PASS" if passed else "FAIL",
        "uvm_warning": warn_cnt,
        "uvm_error": err_cnt,
        "uvm_fatal": fatal_cnt,
        "sva_fails": sva_fails,
        "sva_expected": sva_expected,
        "sb_errors": sb_errors,
        "watchdog": wd_matches,
        "first_detector": first_detector,
    }


def main():
    parser = argparse.ArgumentParser(description="Parse VCS UVM simulation logs.")
    parser.add_argument("logs", nargs="+", type=Path, help="Log files to parse.")
    parser.add_argument("--json", action="store_true", help="Print JSON output.")
    args = parser.parse_args()

    results = [parse_log(p) for p in args.logs]
    if args.json:
        print(json.dumps(results, indent=2))
    else:
        for r in results:
            print(
                f"{r['status']:4s} | err={r['uvm_error']} fatal={r['uvm_fatal']} "
                f"warn={r['uvm_warning']} | det={r['first_detector']} | {r['log']}"
            )


if __name__ == "__main__":
    main()
