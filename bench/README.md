# Beacon benchmark

Sweeps all four `Overflow_Policy` values across capacities
16, 64, 256, and 1024. Each configuration runs for **3.0 seconds**
(Week 1 default; shorter than the plan’s 10s so a full sweep finishes
quickly).

## Run

```text
cd bench
alr run
```

For a release build:

```text
alr build --release
alr run --release
```

Output: `results/results.csv` (header + 16 data rows).

## Columns

policy, capacity, consumer_delay, duration, published, received,
dropped, rejected, blocked_time, high_water, recv_per_sec

Numbers come from the Beacon `Stats` API after each run.
