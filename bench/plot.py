#!/usr/bin/env python3
"""Plot Beacon bench CSV medians by policy and capacity.

Also writes results/medians.csv and results/medians.md (the table in
docs/benchmark.md).
"""

from __future__ import annotations

import csv
from collections import defaultdict
from pathlib import Path

try:
    import matplotlib.pyplot as plt
except ImportError as exc:
    raise SystemExit(
        "matplotlib required: pip install matplotlib"
    ) from exc

ROOT = Path(__file__).resolve().parent
CSV_PATH = ROOT / "results" / "results.csv"
OUT = ROOT / "results"

METRICS = [
    "published",
    "received",
    "dropped",
    "rejected",
    "blocked_time",
    "high_water",
    "recv_per_sec",
]
POLICY_ORDER = ["Block", "Drop_Oldest", "Drop_Newest", "Reject"]


def median(xs: list[float]) -> float:
    s = sorted(xs)
    n = len(s)
    if n == 0:
        return 0.0
    mid = n // 2
    if n % 2:
        return s[mid]
    return 0.5 * (s[mid - 1] + s[mid])


def load_medians():
    # key: (policy, capacity) -> lists
    buckets: dict[tuple[str, int], dict[str, list[float]]] = defaultdict(
        lambda: defaultdict(list)
    )
    with CSV_PATH.open(newline="") as f:
        reader = csv.DictReader(f)
        for row in reader:
            # Positive'Image leaves a leading space
            cap = int(row["capacity"].strip())
            key = (row["policy"].strip(), cap)
            for metric in METRICS:
                buckets[key][metric].append(float(row[metric]))
    med: dict[tuple[str, int], dict[str, float]] = {}
    runs: dict[tuple[str, int], int] = {}
    for key, fields in buckets.items():
        med[key] = {k: median(v) for k, v in fields.items()}
        runs[key] = len(fields["received"])
    return med, runs


def ordered_keys(med):
    def rank(key):
        pol, cap = key
        pos = POLICY_ORDER.index(pol) if pol in POLICY_ORDER else 99
        return (pos, cap)

    return sorted(med, key=rank)


def write_medians(med, runs) -> None:
    csv_out = OUT / "medians.csv"
    with csv_out.open("w", newline="") as f:
        writer = csv.writer(f)
        writer.writerow(["policy", "capacity", "runs", *METRICS])
        for key in ordered_keys(med):
            writer.writerow(
                [key[0], key[1], runs[key]]
                + [f"{med[key][m]:g}" for m in METRICS]
            )
    print(f"wrote {csv_out}")

    md_out = OUT / "medians.md"
    lines = [
        "| Policy | Capacity | Runs | Published | Received | Dropped "
        "| Rejected | Blocked (s) | High water | Recv/s |",
        "|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|",
    ]
    for key in ordered_keys(med):
        m = med[key]
        lines.append(
            f"| {key[0]} | {key[1]} | {runs[key]} "
            f"| {m['published']:.0f} | {m['received']:.0f} "
            f"| {m['dropped']:.0f} | {m['rejected']:.0f} "
            f"| {m['blocked_time']:.2f} | {m['high_water']:.0f} "
            f"| {m['recv_per_sec']:.1f} |"
        )
    md_out.write_text("\n".join(lines) + "\n")
    print(f"wrote {md_out}")


def plot_metric(med, metric: str, ylabel: str, filename: str) -> None:
    policies = sorted({k[0] for k in med})
    capacities = sorted({k[1] for k in med})
    fig, ax = plt.subplots(figsize=(8, 4.5))
    for pol in policies:
        ys = [med[(pol, c)][metric] for c in capacities]
        ax.plot(capacities, ys, marker="o", label=pol)
    ax.set_xlabel("capacity")
    ax.set_ylabel(ylabel)
    ax.set_title(f"Median {ylabel} by policy and capacity")
    ax.legend()
    ax.grid(True, alpha=0.3)
    fig.tight_layout()
    out = OUT / filename
    fig.savefig(out, dpi=120)
    plt.close(fig)
    print(f"wrote {out}")


def main() -> None:
    if not CSV_PATH.exists():
        raise SystemExit(f"missing {CSV_PATH}; run the bench first")
    OUT.mkdir(parents=True, exist_ok=True)
    med, runs = load_medians()
    write_medians(med, runs)
    plot_metric(med, "recv_per_sec", "recv/sec", "throughput.png")
    plot_metric(med, "dropped", "dropped", "dropped.png")
    plot_metric(med, "blocked_time", "blocked_time (s)", "blocked_time.png")


if __name__ == "__main__":
    main()
