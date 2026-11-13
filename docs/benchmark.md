# Benchmark method and results

## What we measure

One producer task publishes as fast as it can for a fixed duration
(**3.0 seconds**). One consumer task receives with a per-message delay of
**0.001 s** (`delay 0.001`), so it is much slower than the producer.
When the producer stops, the consumer drains whatever is left without
delay. Each configuration is:

- Policy: `Block`, `Drop_Oldest`, `Drop_Newest`, `Reject`
- Capacity: 16, 64, 256, 1024
- **5 runs** per configuration (80 data rows), interleaved: each sweep
  runs all 16 configurations once, then the next sweep starts.

Every number comes from the Beacon `Stats` API after each run
(`Stats (Chan)` and `Stats (Sub)`), not from print output. Source:
[`bench/src/bench.adb`](../bench/src/bench.adb). The 3.0 s duration is
shorter than the plan's 10 s default so a full sweep fits in about five
minutes.

## How to rerun

```text
cd bench
alr build --release
./bin/bench                 (PowerShell: .\bin\bench)
python plot.py
```

Run `bench` from `bench/`; it writes `results/results.csv` relative to
the current directory. `plot.py` reads the CSV and writes:

- `bench/results/medians.csv` and `bench/results/medians.md` (median of
  the five runs per policy and capacity; the table below)
- `bench/results/throughput.png`, `dropped.png`, `blocked_time.png`
  (medians by policy and capacity)

## Machine and conditions (results in this repo)

- Machine: AMD Ryzen 7 5700G (8 cores / 16 threads), 28 GB RAM
- OS: Windows 11 Home 10.0.26200
- Toolchain: Alire 2.1.1, GNAT 16.1.0 (`gnat_native`), gprbuild 26.0.1
- Build: `alr build --release` (`Build_Profile = "release"`)
- Commit: built from `c429427` (Sprint 5 core with `Beacon.Ring`),
  run on 2026-11-13
- Other load: the Cursor editor was open and idle; no builds, tests, or
  installs ran during the sweep.

## Results (median of 5 runs)

| Policy | Capacity | Runs | Published | Received | Dropped | Rejected | Blocked (s) | High water | Recv/s |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Block | 16 | 5 | 211 | 211 | 0 | 0 | 3.02 | 16 | 70.3 |
| Block | 64 | 5 | 258 | 258 | 0 | 0 | 3.01 | 64 | 86.0 |
| Block | 256 | 5 | 452 | 452 | 0 | 0 | 3.01 | 256 | 150.7 |
| Block | 1024 | 5 | 1220 | 1220 | 0 | 0 | 3.02 | 1024 | 406.7 |
| Drop_Oldest | 16 | 5 | 32175377 | 210 | 32175166 | 0 | 0.00 | 16 | 70.0 |
| Drop_Oldest | 64 | 5 | 32164959 | 258 | 32164700 | 0 | 0.00 | 64 | 86.0 |
| Drop_Oldest | 256 | 5 | 32045696 | 450 | 32045245 | 0 | 0.00 | 256 | 150.0 |
| Drop_Oldest | 1024 | 5 | 31557324 | 1218 | 31556106 | 0 | 0.00 | 1024 | 406.0 |
| Drop_Newest | 16 | 5 | 32512008 | 210 | 32511798 | 0 | 0.00 | 16 | 70.0 |
| Drop_Newest | 64 | 5 | 31923758 | 258 | 31923500 | 0 | 0.00 | 64 | 86.0 |
| Drop_Newest | 256 | 5 | 31595493 | 449 | 31595042 | 0 | 0.00 | 256 | 149.7 |
| Drop_Newest | 1024 | 5 | 33464420 | 1217 | 33463202 | 0 | 0.00 | 1024 | 405.7 |
| Reject | 16 | 5 | 864810 | 210 | 0 | 864601 | 0.00 | 16 | 70.0 |
| Reject | 64 | 5 | 857872 | 258 | 0 | 857614 | 0.00 | 64 | 86.0 |
| Reject | 256 | 5 | 874598 | 449 | 0 | 874149 | 0.00 | 256 | 149.7 |
| Reject | 1024 | 5 | 870427 | 1218 | 0 | 869209 | 0.00 | 1024 | 406.0 |

"Published" counts `Publish` calls that reached the subscriber queue,
including the ones that then raised `Queue_Full` under `Reject`.
"Blocked" is the channel's total producer wait time.

![Received per second](../bench/results/throughput.png)
![Dropped](../bench/results/dropped.png)
![Producer blocked time](../bench/results/blocked_time.png)

## What the numbers show

1. **`Block` loses nothing and throttles the producer.** Received equals
   published in every `Block` run, dropped and rejected are 0, and the
   producer spends essentially the whole 3 s run waiting
   (blocked time is about 3.0 s). The producer runs at the consumer's
   speed. This is the cost of no loss.
2. **The drop policies never make the producer wait.** Under
   `Drop_Oldest` and `Drop_Newest` the producer completes about 32
   million publishes in 3 s with 0 s blocked, and all but a few hundred
   of them are dropped. The consumer receives the same number of
   messages as under `Block`; the difference is which ones (newest kept
   vs. first kept, covered by `tests/src/test_slow_consumer.adb`).
3. **`Reject` is roughly 37 times slower per publish attempt than the
   drop policies.** The producer gets through about 0.87 million
   attempts in 3 s (vs. about 32 million), because every refused publish raises and handles
   `Queue_Full`. Nothing is dropped silently: each refusal is counted in
   `Rejected` and reported to the caller.
4. **Received counts are bound by the OS timer, not by Beacon.** On
   Windows, `delay 0.001` sleeps for about one timer tick (about
   15.6 ms), so the consumer handles about 64 messages per second, or
   about 192 in 3 s. Received is about 195 plus the capacity in every
   policy: the extra `Capacity` messages are the queue the consumer
   drains with no delay after the producer stops. So the rise in
   received per second with capacity is the end-of-run drain, not a
   throughput gain from larger queues.

## What was not controlled for

- **Timer resolution.** The consumer delay is rounded up to the OS timer
  tick (see point 4). On Linux the same program would run the consumer
  closer to 1 ms per message, so absolute received counts differ by
  machine. The comparisons between policies hold, because every policy
  sees the same consumer.
- **Scheduling.** Producer and consumer are ordinary Ada tasks on a
  desktop OS with no CPU pinning or priority settings.
- **Background processes.** The editor and normal Windows services were
  running.
- **Short runs.** 3 s runs with 5 repetitions; the medians are stable
  (compare `results.csv` rows), but there are no confidence intervals.
- **No comparison against other brokers** (out of scope).

See also [`docs/back-pressure.md`](back-pressure.md) for the policy
definitions and trade-offs.
