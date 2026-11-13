# Beacon: final product (end of semester)

Beacon is an **in-process** publish-subscribe library written in Ada. A
topic is a generic package instantiated on a message type: if a publisher
and a subscriber disagree about that type, the program **fails to
compile**. That compile-time guarantee is the point of the project. It is
not a networked message broker, and it does not claim to replace systems
like Kafka.

## Thesis (what must stay true)

The easy reading of the claim is “Ada generics reject a mismatch.” A
reviewer can dismiss that as no work. The project’s real thesis is:

**No type erasure anywhere in the broker path**, while still doing real
broker work (bounded queues, late-join backlog, disconnect mid-delivery).

| Broker path | Requirement |
|---|---|
| Bounded subscriber queues | Store `Message_Type`, not bytes or opaque blobs |
| Holding / late-join buffer | Same typed storage |
| Disconnect / cleanup | No unchecked conversion to untyped storage |

If internals fall back to untyped buffers, the headline claim gets thin.
Effort goes into keeping the guarantee intact through queues and
lifecycle code — not into the generic form alone.

**Stay in one process.** Publishers and subscribers are Ada tasks in one
program. That is enough for fan-out, a fast producer / slow consumer, and
a subscriber leaving or aborting mid-delivery. Cross-process transport
forces runtime checks and weakens the main point; treat it as stretch
only, with eyes open.

**Side-by-side proof (required for a convincing demo):** show the same
mismatch bug against a small stringly-typed foil API that fails at
**runtime** (wrong data or decode error), then show Beacon refusing to
**build**. Together with `tests/should_fail/`, that turns the thesis into
something a reader can watch happen. `docs/design.md` must state “no
type erasure” with pointers into the queue/lifecycle code.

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
| Stringly-typed foil + Beacon contrast | Same bug: runtime failure vs refuse-to-build |
| `bench/` CSV, charts, `docs/benchmark.md` | Measured trade-offs across policies and capacities |
| `.github/workflows/ci.yml` | Build, tests, and should_fail on every push |
| `demo/` + `docs/demo-script.md` | Two-minute runnable story for the presentation |
| `docs/design.md` | Full writeup; “no type erasure” + links to code/tests |

Completion checklist and target repo layout: `BEACON_PLAN.md` Sections 10
and 8. Semester definition of done: `AGENTS.md`.

## Presentation arc

1. Stringly-typed foil: mismatch fails at **runtime**.
2. Beacon / `should_fail`: same kind of mismatch **does not compile**.
3. Run the **demo** (typed sensors, task pub/sub, policies, mid-run
   disconnect) — still one process.
4. Show **benchmark charts** and the “no type erasure” argument in the
   design doc.

## Out of scope and stretch

Unless a Sprint 5 stretch lands and is tested: network transport,
persistence, dead-letter path, and benchmarking against other brokers.
Network stretch is explicitly **secondary to the thesis**: it needs
runtime fingerprinting and must not be sold as the same compile-time
guarantee. SPARK on the queue or dead-letter are optional; if dropped,
say so honestly in `docs/design.md`.

## Status note (not a living dashboard)

As of 2026-11-13 the evidence pack is complete: the demo and foil
(`demo/`, `docs/demo-script.md`), `docs/design.md`, hardening (invariant
asserts, validation-profile runs), the release-mode benchmark re-run
with medians, extended CI, and the SPARK stretch (`Beacon.Ring` proved
in `prove/`). The remaining step is the clean-checkout dry run by a
teammate who did not write the core.

For what to build next and Done-when criteria, use `BEACON_PLAN.md`.
