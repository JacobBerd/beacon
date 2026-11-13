# Beacon: project context for the coding assistant

## What we're building

Beacon is a publish-subscribe message broker written in Ada, built by a team of three for a semester project. A topic is a generic package instantiated on a message type. If a publisher and a subscriber disagree about the message type, the program must fail to build (or fail cleanly at topic registration) instead of failing at runtime. That compile-time type safety is the point of the whole project and is never traded away.

The thesis is not only “generics reject a mismatch.” Queues, late-join
holding buffers, and disconnect cleanup must keep `Message_Type` end to
end (**no type erasure** to bytes/opaque storage, no unchecked untyped
paths). Prefer in-process Ada tasks over cross-process transport so the
compiler can still see both sides. A stringly-typed foil that fails at
runtime, contrasted with Beacon’s refuse-to-build, belongs in the final
evidence pack (`docs/final-product.md`).

Everything else is ordinary broker work: a delivery guarantee, subscriber lifecycle, back-pressure, and a test suite that proves the behavior.

## Definition of done (semester)

Every item has a passing automated test or a recorded result that someone can reproduce from a clean checkout:

1. A publisher/subscriber pair mismatched on type fails to compile (or fails at registration)
2. A delivery guarantee, chosen and written down with its trade-off, with a test that passes on repeated runs
3. Subscriber join, leave, and defined late-join behavior
4. Back-pressure measured with a benchmark (one producer faster than one consumer, fixed duration, method written down)
5. Fan-out, slow-consumer, and disconnection tests, each with a one-sentence statement of what correct behavior means

Out of scope unless Sprint 5 has room: network transport, persistence, dead-letter path, benchmarking against other brokers.

## Toolchain and style rules

- Ada, built with Alire (`alr build`, `alr run`). Alire drives GNAT/gprbuild through `beacon.gpr`.
- Alire turns on GNAT style checks, and style warnings break the build:
  - Three-space indentation
  - No trailing blank line at the end of a file
  - No trailing whitespace
  - Keep lines under 80 characters
- Specs go in `.ads`, bodies in `.adb`. File names follow GNAT rules: `Beacon.Topic` lives in `beacon-topic.ads` / `beacon-topic.adb`.
- Run `alr build` after every change and fix all errors and style warnings before moving on.
- Prefer plain, readable Ada. Comments start with `--` followed by two spaces.

## Repo layout

```
beacon/
  alire.toml
  beacon.gpr
  README.md                 -- clean-checkout commands
  src/
    beacon.ads              -- Overflow_Policy
    beacon-topic.ads        -- generic spec
    beacon-topic.adb        -- generic body
    beacon-ring.ads/adb     -- SPARK ring buffer behind each queue
  tests/                    -- separate Alire crate
    alire.toml              -- uses: alr with beacon --use=..
    src/tests.adb
  tests/should_fail/        -- mismatch cases, must NOT compile, kept out of the normal build
  demo/                     -- demo + stringly-typed foil (bin/foil)
  bench/                    -- benchmark, results, plot.py
  prove/                    -- gnatprove crate for Beacon.Ring
  docs/
    design.md
    decisions.md
    registry-options.md
    delivery-guarantee.md
    back-pressure.md
    benchmark.md
    demo-script.md
    final-product.md
```

## Core API shape (Beacon.Topic)

```ada
generic
   type Message_Type is private;
   Capacity : Positive := 16;
package Beacon.Topic is

   Not_Attached     : exception;
   Already_Attached : exception;
   Queue_Full       : exception;

   type Channel is limited private;
   type Channel_Access is access all Channel;

   type Publisher is tagged limited private;
   type Subscriber is tagged limited private;

   procedure Attach (P : in out Publisher; Chan : Channel_Access);
   procedure Attach (S : in out Subscriber; Chan : Channel_Access);

   procedure Publish (P : in out Publisher; Msg : Message_Type);

   --  Takes the oldest waiting message. Never blocks.
   --  Success is False when nothing is waiting.
   procedure Receive
     (S       : in out Subscriber;
      Msg     : out Message_Type;
      Success : out Boolean);

   --  Lifecycle (Sprint 3): Detach / leave, late-join behavior

private
   --  Channel holds a bounded queue, protected for task safety
end Beacon.Topic;
```

Notes:
- `Channel` objects are declared `aliased` so callers can pass `Chan'Access`.
- Keep a channel declared in the same scope as its package instantiation. Moving instantiations into a library package while keeping channels in a procedure caused a `Program_Error` (accessibility check) before.
- Making `Channel` tagged caused "operation can be dispatching in only one type" errors in Sprint 2. Don't make it tagged without a plan for that.
- The channel's queue will be used by more than one Ada task, so it belongs in a protected object.

## Sprint plan and status

- **Sprint 1:** Two Ada tasks pass a typed message through a rendezvous (warm-up, non-generic). Done.
- **Sprint 2:** Generic `Beacon.Topic`, two instantiations (`Temperature`, `Pressure`) that send and receive correctly in `tests/src/tests.adb`, mismatch test in `tests/should_fail/`, registry decision in `docs/registry-options.md`.
- **Sprint 3:** Delivery guarantee implemented and tested, subscriber join/leave/late-join, lifecycle case in tests, `docs/delivery-guarantee.md`.
- **Sprint 4:** Bounded queues, back-pressure policy, benchmark with real numbers, fan-out and slow-consumer tests passing, disconnection test if there's room. Done.
- **Sprint 5 (current):** Bug fixes, design writeup, one stretch item only if earlier sprints landed on time. Full mode with the SPARK ring buffer stretch.

### Audit status (2026-10-22) — what still needs doing

Full detail: Project Context `notes.md` and `internal/sprint-2-3-gap-report.md` (Beacon Ada broker project store).

| Area | Status |
|------|--------|
| Generic `Beacon.Topic` + protected queue | **Present** (per-subscriber queues) |
| Attach / Detach | **Present** (late-join = holding backlog) |
| `tests/` crate, Temperature/Pressure tests | **Present** (split suites + Test_Support) |
| `tests/should_fail/` mismatch | **Present** |
| `docs/registry-options.md` | **Present** (registry deferred) |
| Delivery guarantee + tests + `docs/delivery-guarantee.md` | **Present** (at-most-once) |
| Lifecycle / fan-out / slow-consumer / stats tests | **Present** |
| Sprint 4 Week 1 body + `bench/` CSV sweep | **Present** |
| Sprint 4 Week 2 Day 1 verify | **Done** |
| Sprint 4 Week 2 remainder | **Done**: auto-detach, disconnect, 20-run, back-pressure.md, 5× bench + plots, should_fail suite, CI |
| Sprint 5 (2026-11-13) | **Done**: tightened should_fail needles, SPARK `Beacon.Ring` + `prove/`, invariant asserts + validation-profile run, `demo/` + foil + `docs/demo-script.md`, release bench re-run + medians, CI extended, `docs/design.md`, root `README.md` |

**Do next:** clean-checkout dry run by a teammate who didn't write the core (see `BEACON_PLAN.md` Section 10), then final demo rehearsal. Features are frozen: bug fixes only.

### Target for now: Sprint 5 wrap-up

Everything in `BEACON_PLAN.md` Section 10 is evidenced except the human dry run by a non-author.

## Team decisions

- Registry option: **deferred** (document A/B/C in `docs/registry-options.md`; mismatch via dual instantiations + `tests/should_fail/`)
- Delivery guarantee: **at-most-once** (see `docs/delivery-guarantee.md`)
- What a late subscriber sees: **holding backlog** transferred to the first Attach (see `docs/decisions.md`)
- Back-pressure policy: **generic `Overflow_Policy`** (`Block` / `Drop_Oldest` / `Drop_Newest` / `Reject`), default **`Reject`** (`Queue_Full`)

If a new decision comes up that is not listed here, ask before writing code that depends on it.

## How to help

- Build in sprint order. Don't start a later sprint's code until the earlier one compiles and its tests pass.
- Make small changes, then build. Don't rewrite whole files when an edit will do.
- When a design choice comes up that isn't in this file, list the options with their trade-offs and ask instead of picking silently.
- Tests must check real behavior, not just print output. A test fails loudly when the behavior is wrong.
