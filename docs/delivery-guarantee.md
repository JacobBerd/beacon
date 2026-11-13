# Delivery guarantee

## Choice: at-most-once

Beacon delivers each successfully published message **at most once**.

- A successful `Publish` places one copy of the message on each attached
  subscriber's queue (or on the channel holding queue when nobody is
  attached).
- A successful `Receive` removes that subscriber's copy; it is never put
  back.
- There is no ack, retry, or persistence path.

Test: `tests/src/test_delivery.adb` (each value received exactly once,
no redelivery, `Queue_Full` when full). The whole suite, including this
test, passes 20 runs in a row (`tests/run_repeat.sh` / `.ps1`, also run
in CI).

### Trade-off

At-most-once is simple and matches the current API (non-blocking
`Receive`, bounded queue, no durable store). The cost is that a
message can be **lost** if the queue is full (`Queue_Full` — the
publisher is told immediately) or if a subscriber never attaches /
never drains the backlog before the process ends. Callers that need
stronger delivery must handle it above Beacon.

At-least-once was rejected for now: it needs retries or acks and does
not fit a non-blocking `Receive` without a larger redesign.

## Late-join: holding backlog

Since Sprint 4 each subscriber has its own queue (fan-out). Messages
published while **no** subscriber is attached go into the channel's
holding queue (typed, bounded by `Capacity`). The first subscriber to
`Attach` after that moves the holding backlog into its own queue, in
FIFO order. Later joiners start empty and only see messages published
after they attach. Decision record: `docs/decisions.md` (2026-10-22,
"Late-join under per-subscriber queues"). Test:
`tests/src/test_lifecycle.adb` (late-join backlog).

## Full queue

What `Publish` does when a subscriber queue is full is the topic's
`Overflow_Policy` (default `Reject`, which raises `Queue_Full`). See
`docs/back-pressure.md`.
