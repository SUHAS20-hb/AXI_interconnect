#!/usr/bin/env python3
"""
File:        scripts/merge_coverage.py
Holds:       Synopsys URG coverage merge & report parser wrapper.
Why:         Centralizes simulator-specific coverage commands and parses URG
             text summaries for results/summary.md (Section 11).
Connects to: scripts/run_regression.py, scripts/make_summary.py.
"""

import argparse
import json
import re
import subprocess
from pathlib import Path


URG_CMD_TEMPLATE = [
    "urg",
    "-full64",
    "-format",
    "both",
]


def run_urg(vdb_dirs: list[Path], report_dir: Path, dry_run: bool = False) -> int:
    cmd = list(URG_CMD_TEMPLATE)
    for d in vdb_dirs:
        cmd.extend(["-dir", str(d)])
    cmd.extend(["-report", str(report_dir)])

    print("[URG]", " ".join(cmd))
    if dry_run:
        return 0
    proc = subprocess.run(cmd, check=False)
    return proc.returncode


def parse_urg_reports(report_dir: Path) -> dict:
    dash = report_dir / "dashboard.txt"
    grp = report_dir / "grpinfo.txt"
    summary = {"dashboard_found": dash.exists(), "groups": {}}

    if dash.exists():
        summary["dashboard_text"] = dash.read_text(encoding="utf-8", errors="replace")

    if grp.exists():
        text = grp.read_text(encoding="utf-8", errors="replace")
        # Parse URG group lines matching "SCORE  INSTANCES  NAME" or "name : xx.xx%"
        for m in re.finditer(r"^\s*(\d+\.\d+)\s+\d+\.\d+\s+(\S*cg_\w+)", text, re.MULTILINE):
            summary["groups"][m.group(2)] = float(m.group(1))
        for m in re.finditer(r"Group\s*:\s*(\S+).*?Score\s*:\s*(\d+\.\d+)%", text, re.DOTALL):
            summary["groups"][m.group(1)] = float(m.group(2))

    return summary


def main():
    parser = argparse.ArgumentParser(description="Merge VCS .vdb databases with URG.")
    parser.add_argument("--vdb", nargs="+", type=Path, required=True, help=".vdb directories")
    parser.add_argument("--report", type=Path, default=Path("sim/urgReport"))
    parser.add_argument("--dry-run", action="store_true")
    parser.add_argument("--json-out", type=Path, default=None)
    args = parser.parse_args()

    rc = run_urg(args.vdb, args.report, args.dry_run)
    if not args.dry_run:
        info = parse_urg_reports(args.report)
        if args.json_out:
            args.json_out.write_text(json.dumps(info, indent=2), encoding="utf-8")
        else:
            print(json.dumps(info, indent=2))
    raise SystemExit(rc)


if __name__ == "__main__":
    main()
