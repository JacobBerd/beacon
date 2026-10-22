# Delivery guarantee

## Choice: at-most-once

Beacon delivers each successfully published message **at most once**.

- A successful `Publish` places one copy of the message on the channel
  queue.
- A successful `Receive` removes that copy; it is never put back.
- There is no ack, retry, or persistence path.

### Trade-off

At-most-once is simple and matches the current API (non-blocking
`Receive`, bounded queue, no durable store). The cost is that a
message can be **lost** if the queue is full (`Queue_Full` — the
publisher is told immediately) or if a subscriber never attaches /
never drains the backlog before the process ends. Callers that need
stronger delivery must handle it above Beacon.

At-least-once was rejected for now: it needs retries or acks and does
not fit a non-blocking `Receive` without a larger redesign.

## Late-join: channel backlog

A subscriber that attaches **after** messages were already published
sees the **channel backlog**: unread messages still in the shared
queue, in FIFO order, up to `Capacity`.

- Late `Attach` does not clear the queue.
- Messages already consumed by an earlier subscriber are gone.
- This is shared residual backlog, not a per-subscriber copy. True
  fan-out (every subscriber gets every message) is a later sprint.

## Full queue (interim back-pressure)

When the queue already holds `Capacity` messages, `Publish` raises
`Queue_Full` (“return error”). That is the interim back-pressure
policy until Sprint 4 documents and possibly changes it.
