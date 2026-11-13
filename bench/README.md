# Beacon benchmark

Sweeps all four `Overflow_Policy` values across capacities
16, 64, 256, and 1024. Each configuration runs for **3.0 seconds**,
**5 times** (80 data rows). Method, machine notes, and the median table:
`docs/benchmark.md`.

## Run

```text
cd bench
alr build --release
./bin/bench          (PowerShell: .\bin\bench)
python plot.py       (needs matplotlib)
```

Output:

- `results/results.csv` (header + 80 data rows)
- `results/medians.csv`, `results/medians.md`
- `results/throughput.png`, `results/dropped.png`,
  `results/blocked_time.png`

## Columns

policy, capacity, consumer_delay, duration, published, received,
dropped, rejected, blocked_time, high_water, recv_per_sec

Numbers come from the Beacon `Stats` API after each run.
