# Benchmark method

## What we measure

One producer task publishes as fast as it can for a fixed duration
(**3.0 seconds**). One consumer task receives with a per-message delay of
**0.001 s**. Each configuration is:

- Policy: `Block`, `Drop_Oldest`, `Drop_Newest`, `Reject`
- Capacity: 16, 64, 256, 1024
- **5 runs** per configuration (80 data rows total)

Counters come from the Beacon `Stats` API after each run.

## How to rerun

```text
cd bench
alr run
python plot.py
```

Release profile (optional):

```text
alr build --release
alr run --release
```

Output:

- `bench/results/results.csv`
- `bench/results/throughput.png`
- `bench/results/dropped.png`
- `bench/results/blocked_time.png`

`plot.py` plots the **median** of the five runs for each
(policy, capacity) pair.

## Machine notes (fill in for a report)

- Machine:
- OS:
- GNAT / Alire version:
- Other load: (yes/no)

## What the numbers show

- Under `Block`, received counts track published closely and
  `blocked_time` rises when the consumer is slower than the producer.
- Under `Drop_*`, dropped counts grow when the queue stays full.
- Under `Reject`, `rejected` grows; many publish attempts fail with
  `Queue_Full` while the consumer slowly drains.

See also `docs/back-pressure.md` for policy definitions and trade-offs.
