# Beacon: final product (end of semester)

Beacon is an **in-process** publish-subscribe library written in Ada. A
topic is a generic package instantiated on a message type: if a publisher
and a subscriber disagree about that type, the program **fails to
compile**. That compile-time guarantee is the point of the project. It is
not a networked message broker, and it does not claim to replace systems
like Kafka.

## Library surface

The core is `Beacon.Topic` (plus `Beacon.Overflow_Policy` on the parent
package):

- **Fan-out** — each attached subscriber has its own bounded queue and
  receives every published message.
- **Delivery** — at-most-once (documented in `docs/delivery-guarantee.md`).
- **Lifecycle** — join, leave, late-join via a channel holding backlog
  transferred to the first `Attach` (`docs/decisions.md`).
- **Auto-detach** — subscribers detach cleanly when they go out of scope
  (controlled type; Sprint 4 Week 2+).
- **Back-pressure** — overflow behavior is a compile-time generic formal:
  `Block`, `Drop_Oldest`, `Drop_Newest`, or `Reject` (default).
- **Stats** — channel and subscriber counters for tests and the benchmark.

## Evidence pack

The semester is done only when claims have reproducible evidence from a
clean checkout:

| Evidence | What it shows |
|---|---|
| `tests/` suites | Fan-out, slow-consumer (all four policies), disconnect, stats, delivery, lifecycle |
| 20-run loop | Delivery and suite stability on repeated runs |
| `tests/should_fail/` + script | Type mismatches fail to compile for the right reasons |
| `bench/` CSV, charts, `docs/benchmark.md` | Measured trade-offs across policies and capacities |
| `.github/workflows/ci.yml` | Build, tests, and should_fail on every push |
| `demo/` + `docs/demo-script.md` | Two-minute runnable story for the presentation |
| `docs/design.md` | Full writeup; every claim links to a file, test, or result |

Completion checklist and target repo layout: `BEACON_PLAN.md` Sections 10
and 8. Semester definition of done: `AGENTS.md`.

## Presentation arc

1. Show a type mismatch that **does not compile** (`should_fail`).
2. Run the **demo** (typed sensors, fast vs slow subscriber, policies,
   mid-run disconnect).
3. Show **benchmark charts** and the policy trade-offs in the design doc.

## Out of scope and stretch

Unless a Sprint 5 stretch lands and is tested: network transport,
persistence, dead-letter path, and benchmarking against other brokers.
Stretch options (TCP + type fingerprint, SPARK on the queue, dead-letter)
are optional; if dropped, say so honestly in `docs/design.md`.

## Status note (not a living dashboard)

Sprint 4 Week 1 delivered the per-subscriber queues, four policies, live
Stats, reorganized tests (including fan-out and slow-consumer), and a
first full bench CSV sweep. Sprint 4 Week 2 and Sprint 5 close the
remaining gaps: auto-detach, disconnect tests, back-pressure and
benchmark write-ups with plots, richer should_fail, CI, demo, and the
design document.

For what to build next and Done-when criteria, use `BEACON_PLAN.md`.
