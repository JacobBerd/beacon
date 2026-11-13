# Back-pressure

Beacon’s overflow behavior is a compile-time generic formal
`Beacon.Overflow_Policy` on each `Beacon.Topic` instantiation. The default
is **`Reject`**.

## Policies

| Policy | When a subscriber queue is full |
|---|---|
| `Block` | Publisher waits on that queue (`Put_Wait`) until there is room or the subscriber closes (Detach / Finalize). |
| `Drop_Oldest` | Discard the oldest queued message, then enqueue the new one. |
| `Drop_Newest` | Discard the new message; queue unchanged. |
| `Reject` | `Publish` raises `Queue_Full` (and `Rejected` increments). |

Per-subscriber queues mean a slow consumer only fills **its** queue. Under
`Block`, however, the publisher walks every active queue and can stall
behind one full subscriber (**head-of-line blocking**): one slow
subscriber slows delivery for everyone until that queue drains or the
subscriber detaches.

## Why default Reject

`Reject` matches Sprint 2–3 behavior (`Queue_Full`), fails fast, and needs
no waiting. Callers that prefer wait or drop pick another policy at
instantiation time — the same code path, different formal.

## Measured cost

From the release-mode benchmark (`docs/benchmark.md`, median of 5 runs,
one fast producer and one slow consumer for 3 s):

| Policy | Loss | Waiting | Errors |
|---|---|---|---|
| `Block` | none (received = published) | producer blocked for about the whole run | none |
| `Drop_Oldest` / `Drop_Newest` | almost every publish is dropped (counted in `Dropped`) | none | none |
| `Reject` | refused publishes are not delivered to the full queue | none | every refusal raises `Queue_Full`, which makes each attempt about 37x slower than a drop |

The demo (`demo/`, `docs/demo-script.md`) shows the head-of-line effect
live: the alarm sensor's `Block` wait grows while the slow logger is
attached and stops growing once it leaves.

## Evidence

- Slow-consumer tests: `tests/src/test_slow_consumer.adb` (all four
  policies; counts and order only).
- Disconnect under Block: `tests/src/test_disconnect.adb` (Detach
  releases a blocked publisher via the `Closed` barrier).
- Benchmark CSV: `bench/results/results.csv` (policy × capacity runs).
  See `docs/benchmark.md` for method and plots.
