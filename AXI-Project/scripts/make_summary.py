#!/usr/bin/env python3
"""
File:        scripts/make_summary.py
Holds:       Generates results/summary.md strictly from measured regression JSON.
Why:         Ensures results/ contains only observed counts and coverage (Sec 11).
Connects to: scripts/run_regression.py, results/summary.md.
"""

import argparse
import json
from datetime import datetime
from pathlib import Path


def generate_summary(runs: list[dict], cov_info: dict, out_path: Path) -> None:
    total = len(runs)
    passed = sum(1 for r in runs if r["status"] == "PASS")
    failed = total - passed
    failing_runs = [r for r in runs if r["status"] != "PASS"]

    lines = [
        "# Regression Summary (`results/summary.md`)",
        "",
        f"- **Generated:** {datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        f"- **Total runs:** {total}",
        f"- **Passed:** {passed}",
        f"- **Failed:** {failed}",
        "",
        "## Per-Run Results",
        "",
        "| Test | Seed | Status | UVM Errors | UVM Fatals | UVM Warnings | First Detector |",
        "|---|---|---|---|---|---|---|",
    ]

    for r in runs:
        lines.append(
            f"| `{r['test']}` | `{r['seed']}` | **{r['status']}** | "
            f"{r['uvm_error']} | {r['uvm_fatal']} | {r['uvm_warning']} | {r['first_detector']} |"
        )

    lines.extend(["", "## Failing Seeds", ""])
    if not failing_runs:
        lines.append("None.")
    else:
        for r in failing_runs:
            lines.append(f"- `{r['test']}` (seed `{r['seed']}`): {r['first_detector']} — `{r['log']}`")

    lines.extend(["", "## Functional Coverage (URG)", ""])
    groups = cov_info.get("groups", {}) if cov_info else {}
    if groups:
        lines.append("| Covergroup | Score (%) |")
        lines.append("|---|---|")
        for gname, score in sorted(groups.items()):
            lines.append(f"| `{gname}` | {score:.2f}% |")
    else:
        lines.append("No parsed URG covergroup scores available yet (check `sim/urgReport/`).")

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description="Generate results/summary.md from run JSON.")
    parser.add_argument("--runs-json", type=Path, required=True)
    parser.add_argument("--cov-json", type=Path, default=None)
    parser.add_argument("--out", type=Path, default=Path("results/summary.md"))
    args = parser.parse_args()

    runs = json.loads(args.runs_json.read_text(encoding="utf-8"))
    cov_info = json.loads(args.cov_json.read_text(encoding="utf-8")) if args.cov_json and args.cov_json.exists() else {}
    generate_summary(runs, cov_info, args.out)
    print(f"Wrote {args.out}")


if __name__ == "__main__":
    main()
