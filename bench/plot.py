#!/usr/bin/env python3
"""Plot Beacon bench CSV medians by policy and capacity."""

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
            buckets[key]["recv_per_sec"].append(float(row["recv_per_sec"]))
            buckets[key]["dropped"].append(float(row["dropped"]))
            buckets[key]["blocked_time"].append(float(row["blocked_time"]))
    med: dict[tuple[str, int], dict[str, float]] = {}
    for key, fields in buckets.items():
        med[key] = {k: median(v) for k, v in fields.items()}
    return med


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
    med = load_medians()
    plot_metric(med, "recv_per_sec", "recv/sec", "throughput.png")
    plot_metric(med, "dropped", "dropped", "dropped.png")
    plot_metric(med, "blocked_time", "blocked_time (s)", "blocked_time.png")


if __name__ == "__main__":
    main()
