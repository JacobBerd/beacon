# Beacon decision log

## 2026-10-22: Overflow policy as generic parameter

**Decision:** `Beacon.Overflow_Policy` is a generic formal of
`Beacon.Topic`, defaulting to `Reject`.

**Options considered:** Pick one fixed policy for all topics; make
policy a run-time channel setting; make policy a compile-time generic
formal.

**Why:** Compile-time typed topics are the project thesis; each topic
declares how it handles a full queue, and the benchmark can instantiate
all four policies with the same code.

**Trade-off accepted:** Changing policy requires a new instantiation,
not a run-time switch.

**Decided by:** team (Sprint 4 Day 2)

## 2026-10-22: Three-week schedule trim

**Decision:** If time runs short, cut in this order: (1) stretch goals,
(2) disconnection tests, (3) repeated benchmark runs (one honest run
beats none). Prefer hardening Sprint 5 over a half-finished stretch.

**Options considered:** Full Section 5+6+stretch; trimmed core only.

**Why:** Fan-out, four policies, stats, and a reproducible benchmark
are the presentation spine; stretch and polish are optional.

**Trade-off accepted:** May ship without network/SPARK/dead-letter and
with thinner disconnect coverage.

**Decided by:** Jacob (with team plan)

## 2026-10-22: Late-join under per-subscriber queues

**Decision:** When the body moves to one queue per subscriber, messages
published while subscriber count is zero go into a channel holding
queue. The first subscriber `Attach` transfers that holding backlog
into that subscriber's personal queue so Sprint 3 late-join tests stay
valid. Further late joiners only see messages published after they
attach (plus their own empty start).

**Options considered:** Empty queue on every late Attach (breaks Sprint
3 tests); copy full history to every late joiner; holding queue for
zero-subscriber publishes.

**Why:** Preserves at-most-once channel backlog for the existing
late-join test without pretending fan-out includes past messages for
every new subscriber.

**Trade-off accepted:** Only the first joiner after a quiet period gets
the holding backlog; that matches "shared residual," not per-sub
replay.

**Decided by:** team (Sprint 4 Day 2)

## 2026-10-22: Reject fan-out partial delivery

**Decision:** Under `Reject`, if any subscriber queue refuses a message,
`Publish` still raises `Queue_Full`, but subscribers that already
accepted the copy keep it (partial fan-out).

**Options considered:** All-or-nothing rollback; stop at first failure
with partial delivery.

**Why:** Queues have no undo; rollback would need buffering. At-most-once
still holds per subscriber.

**Trade-off accepted:** Subscribers can diverge by one message on a
`Queue_Full` mid-fan-out.

**Decided by:** Jacob (Week 1 body)
