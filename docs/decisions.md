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

## 2026-10-29: Thesis weight — no erasure, in-process, foil demo

**Decision:** The final product must defend compile-time typing through
real broker paths, not only through the generic API surface.

1. Bounded queues and the late-join holding buffer store `Message_Type`
   only — no byte/opaque erasure.
2. Disconnect and cleanup must not introduce unchecked untyped storage.
3. Stay in-process (Ada tasks) for the core thesis; network remains
   stretch and weakens the compile-time story.
4. Ship a small stringly-typed foil that fails the same mismatch at
   runtime, side by side with Beacon’s build failure + `should_fail`.

**Options considered:** Rely on generics alone; push early to TCP with
runtime fingerprints; erase types inside queues for “simpler” storage.

**Why:** A reviewer can dismiss “just Ada generics.” Typed internals plus
a runtime foil make the thesis watchable and hard to shrug off.

**Trade-off accepted:** Less time for network stretch; more time on
queues, lifecycle, foil, and design-doc proof.

**Decided by:** Jacob (thesis review note)

## 2026-10-29: Sprint 4 Week 2 Day 1 verified

**Decision:** Week 2 Day 1 Done-when lines are satisfied; move to the
rest of Week 2.

**Evidence:**
- Jacob: `alr build` clean; live Stats; Sprint 2–3 covered by suite
- Rajunior: `alr run` in `tests/` → All tests passed (fan-out,
  slow-consumer ×4, stats included); `should_fail` is a type mismatch
- Carlos: `bench/results/results.csv` has header + 16 data rows

**Next:** controlled auto-detach, disconnect tests, 20-run loop,
`docs/back-pressure.md`, 5-run medians / plots / `docs/benchmark.md`,
type-safety showcase (5.5).

**Decided by:** team (Day 1 verify session)

## 2026-10-29: Sprint 4 Week 2 remainder complete

**Decision:** Week 2 Day 2 / remainder items are implemented and verified.

**Evidence:**
- `Subscriber` is `Limited_Controlled`; `Finalize` → `Detach`
- Disconnect + auto-detach tests green; `run_repeat.ps1` 20/20
- `docs/back-pressure.md`, `docs/benchmark.md`
- Bench CSV 80 data rows (5×16); plots in `bench/results/`
- `should_fail` checker passes all five cases
- `.github/workflows/ci.yml` added

**Detach note:** kept safe if already detached (does not raise
`Not_Attached`), matching existing tests.

**Decided by:** team (Week 2 Day 2 session)

## 2026-11-13: Sprint 5 full mode, SPARK ring buffer stretch

**Decision:** Sprint 5 runs in full mode. The one stretch item is a
SPARK proof of the ring buffer behind each subscriber queue
(`Beacon.Ring`, proved by `gnatprove` in `prove/`).

**Options considered:** Hardening mode only; SPARK ring buffer; typed
dead-letter channel; TCP transport with a type fingerprint.

**Why:** SPARK strengthens the compile-time thesis (absence of runtime
errors proved before the program runs). Network transport would need
runtime fingerprints and weakens the thesis.

**Trade-off accepted:** No dead-letter path or network transport. If
the proof stalls, keep the runtime asserts and record the stretch as
dropped in `docs/design.md`.

**Decided by:** team (Sprint 5 Day 1)

## 2026-11-13: Benchmark re-run in release mode

**Decision:** Re-run the full sweep (16 configurations x 5 runs) with a
release build on one documented machine, after the core freeze.

**Options considered:** Keep the Sprint 4 data with a caveat; re-run
with a busy-wait consumer.

**Why:** The Sprint 4 numbers had blank machine notes and an unknown
build profile. The core changes in Sprint 5 (SPARK ring) also mean the
old numbers no longer describe the shipped code.

**Trade-off accepted:** The 1 ms consumer delay is still subject to the
OS timer resolution; `docs/benchmark.md` explains the effect instead of
hiding it.

**Decided by:** team (Sprint 5 Day 1)

## 2026-11-13: Sprint 5 baseline verified

**Evidence (commit `1f822f1`, Windows 11, alr 2.1.1):**
- `alr build` clean in root, `tests/`, `bench/`
- `tests/bin/tests` prints "All tests passed.", exit 0
- `tests/should_fail/check_should_fail.ps1`: 5/5 PASS
- CI run 40927239415 green on `main`
- `tests/run_repeat.ps1`: 20/20 runs passed

## 2026-11-13: Sprint 5 implementation verified

**Decision:** Sprint 5 work items are done; features are frozen (bug
fixes only).

**Evidence:**
- should_fail: needles now name the offending line plus the expected and
  found types (or both instance lines); duplicate `mismatch.adb` removed.
  Negative check: replacing one needle with `found type "Humidity"`
  made `check_should_fail.ps1` report 2 failing cases and exit 1.
- Core: queue storage moved into SPARK `Beacon.Ring`; `gnatprove`
  (level 2, `prove/`) proves all 61 checks. The proof caught a static
  range error in the "next index" expression for `Capacity => 1`, now
  fixed. `Bounded_Queue` checks its invariants with `pragma Assert`; the
  suite passes under the validation profile (`-gnata`). Public spec
  unchanged apart from comments.
- Demo: `demo/` runs with no input (about 10 s), exits 0 with three
  PASS lines; `bin/foil` shows wrong data and a `Constraint_Error`.
- Benchmark: release build, 80 rows, medians in
  `bench/results/medians.csv` and `docs/benchmark.md`.
- CI: alr 2.1.1 + GNAT 16.1.0 pinned; jobs build-test (suite, 20-run
  loop, validation run, should_fail, bench build, demo, foil) and prove.
  Green on `main`: runs 43488369926 and 43489706598
  (https://github.com/JacobBerd/beacon/actions/runs/43489706598).
- Red check: branch `ci-red-check` changed one stats assertion
  (`CS.Published = 6`); run 43490149368 failed in "Build and run tests"
  with `FAIL: stats published 5` and exit 1
  (https://github.com/JacobBerd/beacon/actions/runs/43490149368).
  Branch deleted afterwards.

**Decided by:** team (Sprint 5 session)

## 2026-11-13: Clean-checkout dry run (scripted)

**What:** fresh `git clone` of `main` at `8f04a4a` into an empty
temporary folder on Windows 11 (alr 2.1.1, GNAT 16.1.0), then only the
README commands.

**Results:**
- `alr build` (root): success
- `tests/`: `alr run` all passed; `run_repeat.ps1` 20/20; validation
  profile all passed
- `check_should_fail.ps1`: 5/5 PASS
- `demo/`: `alr run` three PASS lines, exit 0; `bin/foil` WRONG DATA +
  RUNTIME FAILURE, exit 0
- `bench/`: `alr build --release` success (full sweep not repeated; it
  is the recorded run above)
- `prove/`: all 61 checks proved
- `python bench/plot.py`: regenerated outputs, `git status` clean after

**Still open:** the plan asks for a teammate who did not write the core
to repeat this by hand from the README (Rajunior or Carlos). Record the
date, commit, OS, and any doc gaps here when done.

**Decided by:** team (Sprint 5 session)
