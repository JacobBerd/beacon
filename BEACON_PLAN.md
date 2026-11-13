# Beacon: Build Plan from Sprint 4, Day 2 to the End of Sprint 5

This file is the working plan for the coding agent. Read `AGENTS.md` first for the project background, API shape, and style rules. This file says what to build next, in what order, and how to know each piece is done. For a short written summary of the end-of-semester deliverable, see `docs/final-product.md`.

---

## 1. How to use this file

- Work through the sections in the order of the schedule in Section 9. Don't skip ahead.
- After every change, run `alr build` (and the tests in `tests/`). Fix every error and style warning before moving on.
- Each work item has a **Done when** line. An item is not done until that line is true and the test or result exists in the repo.
- When this file and the existing code disagree, read the code, tell the human what you found, and ask before changing direction.
- When a decision is marked **TBD**, stop and ask the human.
- Keep a running log of decisions in `docs/decisions.md` (template in Section 11).

---

## 2. Where the project is right now

> **Status 2026-11-13:** Sprints 4 and 5 are implemented; see the
> checklist in Section 10 and `docs/design.md`. The text below is the
> Sprint 4 Day 2 starting point, kept for history.

Completed and working (verify these first, see Section 3):

- **Sprint 1:** two Ada tasks passing a typed message through a rendezvous.
- **Sprint 2:** generic `Beacon.Topic` on `Message_Type` with a `Capacity` parameter. `Channel`, `Publisher`, `Subscriber`, `Attach`, `Publish`, non-blocking `Receive`. Exceptions `Not_Attached`, `Already_Attached`, `Queue_Full`. Two instantiations (`Temperature`, `Pressure`) in `tests/src/tests.adb`. A mismatch test in `tests/should_fail/` that fails to compile. Registry decision in `docs/registry-options.md`.
- **Sprint 3:** delivery guarantee implemented and tested, subscriber join/leave/late-join, `docs/delivery-guarantee.md`.
- **Sprint 4, Week 1, Day 1:** planning done, work split agreed, back-pressure options sketched.

Not started: everything from Sprint 4, Week 1, Day 2 onward.

Decisions to read from the repo before writing code (they live in `docs/`):

| Decision | Where | Status |
|---|---|---|
| Registry option (A, B, or C) | `docs/registry-options.md` | read it |
| Delivery guarantee | `docs/delivery-guarantee.md` | read it |
| Late-join behavior | `docs/delivery-guarantee.md` or code | read it |
| Back-pressure policy | this plan proposes making it a generic parameter, see 5.1 | confirm with human |

---

## 3. Step zero: audit before building

Before writing any new code, do an audit and report back to the human:

1. Run `alr build` in the root and in `tests/`. Report any errors or warnings.
2. Run the tests. Report which pass and which fail.
3. Try to build `tests/should_fail/` and confirm it fails with a type error (not a syntax error or a missing file).
4. Read `src/beacon-topic.ads` and `src/beacon-topic.adb` and answer:
   - Does a `Channel` hold **one shared queue** or **one queue per subscriber**?
   - How many subscribers can attach to one channel?
   - Is the queue inside a protected object?
   - What happens today when the queue is full?
   - How is Detach (leave) implemented?
5. Summarize the delivery guarantee and late-join behavior in two sentences each.

**Done when:** the human has the audit summary and has confirmed the plan below fits the code as it stands.

---

## 4. Ground rules for the rest of the semester

These come from the team charter and do not change:

- **Never cut:** the type-safety guarantee (mismatch fails to build) and the delivery-guarantee test.
- **Cut order if time runs out:** (1) stretch goals in Section 7, (2) the disconnection test, (3) repeat runs on the benchmark (one honest run beats none).
- **Every claim needs evidence:** a passing test, a recorded benchmark number, or a document. Nothing counts as "works in a demo we rehearsed."
- **Reproducible from a clean checkout:** anyone on the team clones the repo, runs the documented commands, and gets the same results.
- **One owner per piece of core code:** Jacob owns `Beacon.Topic` internals. Others propose changes to the spec, they don't edit the body at the same time. (This rule came out of the Sprint 3 retro.)

---

## 5. Must-ship work (Sprint 4)

### 5.1 Per-subscriber bounded queues and back-pressure as a generic parameter

**Owner:** Jacob

**Why this design:** The whole project is about making behavior a compile-time property of a topic. Making the overflow policy a generic parameter fits that theme: each topic declares how it handles a slow consumer, and the benchmark can compare all four policies with the same code. That's a stronger result than picking one policy and only measuring that.

**What to build:**

1. Add an enumeration to the parent package `Beacon` (in `src/beacon.ads`):

   ```ada
   package Beacon is
      type Overflow_Policy is
        (Block,        --  publisher waits until there is room
         Drop_Oldest,  --  oldest queued message is discarded
         Drop_Newest,  --  the new message is discarded
         Reject);      --  Publish raises Queue_Full
   end Beacon;
   ```

2. Extend the generic formals of `Beacon.Topic`:

   ```ada
   generic
      type Message_Type is private;
      Capacity        : Positive        := 16;
      Max_Subscribers : Positive        := 8;
      Policy          : Overflow_Policy := Reject;
   package Beacon.Topic is
   ```

   Default `Policy` to `Reject` so existing code keeps today's behavior (a full queue raises `Queue_Full`) and the Sprint 2 and 3 tests still pass unchanged.

3. If the audit showed one shared queue per channel, change to **one bounded queue per subscriber**. Fan-out requires this: each subscriber must get every message, and a slow subscriber should only fill its own queue.

4. Each subscriber queue is a protected type, roughly:

   ```ada
   type Message_Array is array (1 .. Capacity) of Message_Type;

   protected type Bounded_Queue is
      entry Put_Wait (Msg : Message_Type);           --  for Block
      procedure Put_Drop_Oldest (Msg : Message_Type);
      procedure Put_Drop_Newest (Msg : Message_Type; Accepted : out Boolean);
      procedure Put_Reject (Msg : Message_Type; Accepted : out Boolean);
      procedure Get (Msg : out Message_Type; Success : out Boolean);
      procedure Close;                                --  on Detach
      function Length return Natural;
   private
      Items  : Message_Array;
      Head   : Positive := 1;
      Count  : Natural  := 0;
      Closed : Boolean  := False;
   end Bounded_Queue;
   ```

   The `Put_Wait` barrier must be `Count < Capacity or Closed`. Without `or Closed`, a publisher blocked on a subscriber that leaves will wait forever (see 5.3).

5. `Publish` delivers to every attached subscriber queue using the topic's `Policy`. Under `Block`, the publisher waits on each full queue in turn. Document that one slow subscriber slows the publisher for everyone under `Block` (head-of-line blocking). That's the trade-off of that policy and belongs in the write-up.

6. The list of attached subscribers lives in a protected object on the `Channel`, so attach, detach, and publish can't race each other.

7. Keep the delivery guarantee and late-join behavior from Sprint 3 working exactly as before.

**Done when:**
- `alr build` is clean.
- All Sprint 2 and Sprint 3 tests pass with no changes to the tests.
- The mismatch test in `tests/should_fail/` still fails to compile.
- Four instantiations exist in a test, one per policy, and each builds.

### 5.2 Per-channel statistics

**Owner:** Jacob (spec), Carlos (uses it in the benchmark)

Add counters the benchmark and tests can read, instead of guessing from print output:

```ada
type Subscriber_Stats is record
   Delivered      : Natural := 0;  --  put into this subscriber's queue
   Received       : Natural := 0;  --  taken out by Receive
   Dropped        : Natural := 0;  --  lost to Drop_Oldest or Drop_Newest
   High_Water     : Natural := 0;  --  deepest the queue ever got
end record;

type Channel_Stats is record
   Published      : Natural  := 0;
   Rejected       : Natural  := 0;  --  Publish calls that raised Queue_Full
   Blocked_Time   : Duration := 0.0; --  total time publishers waited
end record;

function Stats (Chan : Channel) return Channel_Stats;
function Stats (S : Subscriber) return Subscriber_Stats;
```

Use `Ada.Real_Time` to measure blocked time. Counters must be updated inside the protected objects so they're accurate across tasks.

**Done when:** a test publishes a known number of messages and the counters match exactly.

### 5.3 Safe lifecycle with automatic detach

**Owner:** Jacob (core), Rajunior (tests)

Make `Subscriber` a limited controlled type (`Ada.Finalization.Limited_Controlled`) so that when a subscriber goes out of scope, or its task ends, it detaches itself and closes its queue. This is a good Ada feature to show off: you can't forget to unsubscribe.

Rules:
- Detach closes the subscriber's queue first, then removes it from the channel's list.
- A publisher blocked on that queue wakes up (barrier includes `Closed`) and skips it.
- Messages still in a closed queue are discarded, and the count goes into `Dropped`.
- Detach on a subscriber that isn't attached raises `Not_Attached` (existing behavior).

Watch for: making `Subscriber` controlled may conflict with how it was declared before (`tagged private`). If the audit shows a conflict, ask before changing the public spec.

**Done when:** a test where a subscriber's scope ends mid-stream leaves the channel with one fewer subscriber, no hang, and other subscribers still receiving.

### 5.4 Test suite

**Owner:** Rajunior (Jacob reviews)

Use a tiny in-house test harness so every test reports pass or fail and the process exits non-zero on failure (CI depends on this):

```ada
package Test_Support is
   procedure Check (Condition : Boolean; Name : String);
   procedure Summary;  --  prints totals, sets exit status
end Test_Support;
```

`Summary` calls `Ada.Command_Line.Set_Exit_Status (Ada.Command_Line.Failure)` if any check failed.

Organize tests into separate procedures called from one main, one file per area:

```
tests/src/
  tests.adb                 -- main: calls every suite, then Summary
  test_support.ads/.adb
  test_type_safety.adb      -- matching pairs work
  test_delivery.adb         -- Sprint 3 guarantee test, moved here
  test_lifecycle.adb        -- join, leave, late-join
  test_fan_out.adb
  test_slow_consumer.adb
  test_disconnect.adb
  test_stats.adb
```

Avoid timing-based assertions. Tests check counts and order, not "this took under 5 ms". Where a test needs a slow consumer, the consumer task uses `delay` but the assertion only checks counters.

**Required tests and what correct means:**

| Test | Correct behavior (one sentence, goes in the doc) |
|---|---|
| Fan-out | With N subscribers attached and M messages published under a policy that doesn't drop, every subscriber receives all M messages in publish order. |
| Slow consumer, Block | The publisher waits, no message is lost, and `Blocked_Time > 0`. |
| Slow consumer, Drop_Oldest | The slow subscriber ends with the newest `Capacity` messages, `Dropped = M - Capacity` (when it reads nothing until the end), and fast subscribers lose nothing. |
| Slow consumer, Drop_Newest | The slow subscriber ends with the first `Capacity` messages, and `Dropped` matches. |
| Slow consumer, Reject | `Publish` raises `Queue_Full` once the slow queue fills, and `Rejected` counts it. |
| Disconnection mid-delivery | A subscriber detaching while a publisher is mid-stream causes no hang, no exception in the publisher, and no loss for the other subscribers. |
| Disconnection under Block | A publisher blocked on a full queue is released when that subscriber detaches. |
| Stats | Every counter matches the known number of operations. |
| Repeat run | The whole suite passes 20 runs in a row (a script loops it). |

**Done when:** `alr run` in `tests/` passes every row above and exits 0, and the 20-run loop passes.

### 5.5 Type-safety showcase

**Owner:** Carlos or Rajunior

The core claim deserves more than one failing file. Build a small suite of cases that must **not** compile, plus a script that proves each one fails for the right reason.

```
tests/should_fail/
  01_subscriber_wrong_type.adb     -- Pressure subscriber on Temperature channel
  02_publish_wrong_type.adb        -- publish a Pressure into Temperature topic
  03_lookalike_records.adb         -- two records with identical fields
  04_derived_type.adb              -- type Celsius is new Float vs Float
  05_receive_into_wrong_var.adb
  expected_errors.txt              -- the GNAT error text each case should produce
  check_should_fail.sh             -- compiles each, confirms failure + expected message
```

The script exits 0 only if every case fails to compile **and** the error message matches the expected one (so a typo can't fake a pass).

**Done when:** `./tests/should_fail/check_should_fail.sh` prints a pass line for each case and exits 0.

### 5.6 Benchmark

**Owner:** Carlos

Separate Alire crate in `bench/` (same `alr with beacon --use=..` setup as `tests/`).

**Setup:**
- One producer task publishing as fast as it can for a fixed duration (default 10 seconds).
- One consumer task with a configurable delay per message (to make it slower than the producer).
- Run once per policy (`Block`, `Drop_Oldest`, `Drop_Newest`, `Reject`), and for each capacity in 16, 64, 256, 1024.
- Read all numbers from the stats API (5.2), not from prints.

**Record per run:** policy, capacity, consumer delay, duration, published, received, dropped, rejected, producer blocked time, high-water mark, messages per second received.

**Output:** append one CSV row per run to `bench/results/results.csv`. Include a header row.

**Method rules (write these into `docs/benchmark.md`):**
- Build in release mode (`alr build --release` or the equivalent profile in `alire.toml`).
- Run each configuration 5 times and report the median.
- Write down the machine, OS, GNAT version, and whether other programs were running.
- State what wasn't controlled for.

**Charts:** a short Python script `bench/plot.py` (matplotlib) that reads the CSV and saves:
- Received throughput by policy and capacity
- Dropped messages by policy and capacity
- Producer blocked time by policy and capacity

Charts go in `bench/results/` and into the design document.

**Done when:** `results.csv` has every configuration with 5 runs, the charts exist, and `docs/benchmark.md` explains how to rerun and what the numbers show.

### 5.7 Back-pressure write-up

**Owner:** Rajunior

`docs/back-pressure.md`: what each policy does, which one is the default and why, what each costs (loss vs. waiting vs. errors), and the head-of-line blocking trade-off under `Block`. Link to the benchmark numbers once they exist.

**Done when:** the doc exists and every claim in it points to a test or benchmark result.

---

## 6. Must-ship work (Sprint 5)

### 6.1 Continuous integration

**Owner:** anyone, small task

A GitHub Actions workflow (`.github/workflows/ci.yml`) that on every push:
1. Installs Alire with the official `setup-alire` action (check its README for the current version).
2. Builds the library.
3. Builds and runs `tests/`.
4. Runs `tests/should_fail/check_should_fail.sh`.

A green check on every commit is strong evidence for the "reproducible from a clean checkout" rule.

**Done when:** CI is green on the main branch and a deliberately broken test turns it red.

### 6.2 Demo program

**Owner:** Carlos

A small runnable program in `demo/` that tells the story in about two minutes:

- A sensor simulation: tasks publishing `Temperature`, `Pressure`, and `Alarm` messages on three typed topics.
- One fast dashboard subscriber and one deliberately slow logger subscriber.
- Each topic uses a different overflow policy, chosen to make sense (alarms use `Block` so none are lost, temperature readings use `Drop_Oldest` since only the latest matters).
- Prints a live line per second with the stats for each topic.
- Halfway through, the logger disconnects and the demo shows the other subscribers continue.

Pair it with a one-command demo of the type-safety showcase (5.5) so the presentation opens with "watch this fail to compile." Also include a **stringly-typed foil** (same mismatch failing at runtime) beside Beacon’s refuse-to-build — see `docs/final-product.md` thesis section. Publishers/subscribers in the demo stay **Ada tasks in one process**.

**Done when:** `alr run` in `demo/` runs start to finish with no input and the output matches the script in `docs/demo-script.md`; the foil contrast is documented in the demo script or design doc.

### 6.3 Hardening

**Owner:** everyone

- Fix every bug the test suite and benchmark turned up.
- Run the test suite under `-gnata` (assertions on) and with `pragma Assert` checks added to the queue invariants (`Count <= Capacity`, `Head in 1 .. Capacity`).
- Run the 20-run loop again after every fix.
- Remove dead code, debug prints, and unused `with` clauses.
- Every public subprogram in the specs gets a short comment saying what it does and what it raises.

**Done when:** a full clean-checkout run (build, tests, should-fail script, benchmark at one configuration) passes with no warnings.

### 6.4 Design document

**Owner:** everyone, one section each

`docs/design.md`, the final writeup. Sections:

1. The problem, in one paragraph (reuse the charter's problem statement)
2. How compile-time typed topics work, with the generic spec, should-fail examples, and the stringly-typed foil contrast
3. **No type erasure:** queues, holding backlog, and disconnect cleanup stay typed (with code pointers)
4. The registry decision and why
5. The delivery guarantee, its trade-off, and the test that proves it
6. Subscriber lifecycle, including automatic detach
7. Back-pressure: the four policies, the trade-offs, and the benchmark charts
8. Test suite: each scenario and its one-sentence definition of correct
9. What we didn't build and why (from the charter's scope section); network stretch vs thesis
10. Honest results: what works, what's partial, what we'd do next

**Done when:** every section exists, every claim links to a test, result, or file, and a teammate who didn't write a section can follow it.

---

## 7. Stretch goals (only after Sections 5 and 6 are done)

Pick at most one or two, in this order. Each one is independent, so a half-finished stretch can be dropped without breaking anything.

### 7.1 Network transport with a typed handshake (top pick, from the charter)

Publishers and subscribers in separate processes over TCP, using `GNAT.Sockets`.

- Messages are written with `Message_Type'Output` and read with `Message_Type'Input` over a stream.
- When a remote subscriber connects, it sends the topic name plus a **type fingerprint**. The broker refuses the connection if the fingerprint doesn't match the topic's type.
- For the fingerprint: check whether GNAT's `'Type_Key` attribute works for your compiler version. If it doesn't, add a generic formal `Schema_Id : String` that each instantiation sets, and document that it's a manual contract.

Why it's interesting: in-process, a mismatch fails to compile. Across processes, the compiler can't see both sides, so the next best thing is failing at connection time with a clear error, before any bad message moves. That contrast is a great section for the design document.

**Done when:** two separate programs exchange typed messages, and a mismatched subscriber is refused with a clear error, both covered by a test.

### 7.2 Proving the queue with SPARK

Rewrite the ring buffer at the core of `Bounded_Queue` as a SPARK package and run `gnatprove` (available through Alire) to prove it has no runtime errors: no index out of range, no overflow, `Count` never exceeds `Capacity`.

Why it's interesting: SPARK is Ada's formal verification subset, and proving the core data structure correct is something almost no student broker project can claim.

**Done when:** `gnatprove` reports the ring buffer package fully proved at the chosen level, and the proof command is in the docs.

### 7.3 Dead-letter topic

Messages dropped by `Drop_Oldest` or `Drop_Newest`, or left in a closed queue on detach, go to an optional dead-letter channel of the same type instead of disappearing. Off by default.

**Done when:** a test shows dropped messages arrive on the dead-letter channel and the counts match `Dropped`.

---

## 8. Final repo layout

```
beacon/
  AGENTS.md
  BEACON_PLAN.md
  alire.toml
  beacon.gpr
  .github/workflows/ci.yml
  src/
    beacon.ads                  -- Overflow_Policy
    beacon-topic.ads/.adb       -- generic core
    beacon-registry.ads/.adb    -- if used
  tests/
    src/ (test files listed in 5.4)
    should_fail/ (cases + script from 5.5)
    run_repeat.sh               -- 20-run loop
  bench/
    src/bench.adb
    plot.py
    results/results.csv, *.png
  demo/
    src/demo.adb
  docs/
    decisions.md
    registry-options.md
    delivery-guarantee.md
    back-pressure.md
    benchmark.md
    demo-script.md
    design.md
```

---

## 9. Schedule

Sprints have two weeks. The days below match the team's standup days, with work in between.

### Sprint 4, Week 1 (rest of it)

**Day 2**
- Jacob: audit (Section 3). Draft the updated `beacon.ads` and `beacon-topic.ads` with `Overflow_Policy`, the new generic formals, and the stats API. Share the spec, no body yet.
- Carlos: create the `bench/` crate. First version of the benchmark against the current code (one policy, one capacity), writing a CSV row.
- Rajunior: create `Test_Support` and reorganize existing tests into the file layout in 5.4 without changing what they check. First draft of the fan-out test.
- Everyone: confirm the policy-as-generic-parameter design, record it in `docs/decisions.md`.

**Rest of week 1**
- Jacob: per-subscriber bounded queues and all four policies in the body (5.1).
- Rajunior: slow-consumer tests for all four policies, written against the spec so they're ready when the body lands.
- Carlos: benchmark loops over policies and capacities, release build, CSV output.

### Sprint 4, Week 2

**Day 1**
- Jacob: body pushed, Sprint 2 and 3 tests still green. Stats API implemented (5.2).
- Rajunior: fan-out and slow-consumer tests running against the real code, report failures to Jacob.
- Carlos: first full benchmark run, numbers in the CSV.

**Rest of week 2 and Day 2**
- Jacob: fix what the tests catch. Controlled subscriber with automatic detach (5.3).
- Rajunior: disconnection tests (both rows in 5.4), 20-run loop script, `docs/back-pressure.md`.
- Carlos: 5 runs per configuration, `plot.py`, `docs/benchmark.md`.
- Carlos or Rajunior: type-safety showcase cases and script (5.5).
- Sprint 4 review: demo the four policies, the benchmark charts, and the passing suite.

**Sprint 4 done when:** every row in the 5.4 table passes, the benchmark CSV and charts exist, and `docs/back-pressure.md` and `docs/benchmark.md` are written.

### Sprint 5, Week 1

**Day 1**
- Team decides honestly which mode Sprint 5 is in: **full mode** (Sections 6 and one stretch from 7) or **hardening mode** (Section 6 only). Record it in `docs/decisions.md`.
- Anyone: CI workflow (6.1).
- Jacob: hardening pass on the core, assertions on queue invariants (6.3).

**Rest of week 1**
- Carlos: demo program and `docs/demo-script.md` (6.2).
- Rajunior: any leftover test gaps, then start the design document outline (6.4).
- Jacob (full mode only): start the stretch goal (7.1 or 7.2).

### Sprint 5, Week 2

**Day 1**
- Everyone: write your design document sections.
- Stretch work continues only if Section 6 is on track.

**Rest of week 2 and Day 2**
- Freeze features. Bug fixes only.
- Clean-checkout dry run: one person who didn't write the code clones fresh and follows the docs.
- Final demo rehearsal: type-safety showcase, then the demo program, then the benchmark charts.
- Attach evidence (commits, test output, charts, docs) to every card.

**Sprint 5 done when:** the checklist in Section 10 is all checked.

---

## 10. Final checklist (end of Sprint 5)

- [x] `alr build` clean in root, `tests/`, `bench/`, `demo/`
- [x] Type-safety showcase script passes (every case fails to compile for the right reason)
- [x] Stringly-typed foil contrast documented (runtime fail vs Beacon refuse-to-build)
- [x] Design doc states no type erasure in queues / holding / disconnect paths (with code pointers)
- [x] Delivery-guarantee test passes on 20 runs in a row
- [x] Join, leave, late-join, and automatic detach tested
- [x] Fan-out test passes
- [x] Slow-consumer tests pass for all four policies
- [x] Disconnection tests pass, including the Block case
- [x] Stats test passes
- [x] Benchmark CSV with 5 runs per configuration, median reported, charts generated
- [x] CI green on main
- [x] Demo runs start to finish with no input
- [x] `docs/design.md` complete, every claim backed by a file, test, or result
- [ ] Clean-checkout dry run done by someone who didn't write the code (scripted fresh-clone run recorded in `docs/decisions.md`; a teammate still needs to repeat it by hand)
- [x] Stretch goal finished and tested (SPARK proof of `Beacon.Ring`, `prove/`, CI job)

---

## 11. Decision log template

Append to `docs/decisions.md` whenever a choice is made:

```markdown
## YYYY-MM-DD: <short title>

**Decision:** what we chose
**Options considered:** the alternatives
**Why:** the reason in one or two sentences
**Trade-off accepted:** what we gave up
**Decided by:** names
```

---

## 12. Instructions for the agent

- Start with the audit in Section 3 and report before writing code.
- Work one item at a time. Small edits, then `alr build`, then tests.
- Never weaken a test to make it pass. If a test looks wrong, explain why and ask.
- Never change the public spec of `Beacon.Topic` without saying so first; three people build on it.
- Keep Alire's style rules (three-space indent, no trailing blank line, lines under 80 characters).
- Don't put timing thresholds in tests; check counts and order.
- When something in this plan turns out to be wrong for the actual code, say so and suggest a fix instead of forcing it.
- At the end of each work session, list what was finished, what's next, and any open questions, in a form the human can turn into a standup.
