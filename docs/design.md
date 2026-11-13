# Beacon design

Beacon is an in-process publish-subscribe library written in Ada by a
team of three for a semester project. This document is the final
writeup. Every claim points to a file, a test, a CI run, or a recorded
result that can be reproduced from a clean checkout with the commands in
the [README](../README.md).

Contents:

1. The problem
2. Compile-time typed topics
3. No type erasure
4. The registry decision
5. The delivery guarantee
6. Subscriber lifecycle
7. Back-pressure
8. Test suite
9. SPARK proof of the ring buffer (stretch)
10. What we did not build
11. Honest results

---

## 1. The problem

In most message brokers, topics are strings and messages are bytes. A
publisher and a subscriber agree on the message format only by
convention, so a subscriber that expects the wrong type compiles, runs,
and then either decodes garbage silently or crashes the first time a
message arrives. We wanted a broker where that mistake **cannot get past
the compiler**: if a publisher and a subscriber disagree about the
message type, the program does not build. Everything else is ordinary
broker work done without giving up that guarantee: fan-out, a written
delivery guarantee, subscriber join, leave, and late-join, back-pressure
with measured trade-offs, and tests that prove the behavior.

## 2. Compile-time typed topics

A topic is a generic package instantiated on a message type
([`src/beacon-topic.ads`](../src/beacon-topic.ads)):

```ada
generic
   type Message_Type is private;
   Capacity        : Positive        := 16;
   Max_Subscribers : Positive        := 8;
   Policy          : Overflow_Policy := Reject;
package Beacon.Topic is
   type Channel is limited private;
   type Publisher is tagged limited private;
   type Subscriber is new Ada.Finalization.Limited_Controlled
     with private;
   procedure Attach (P : in out Publisher; C : not null access Channel);
   procedure Attach (S : in out Subscriber; C : not null access Channel);
   procedure Publish (P : in out Publisher; Msg : Message_Type);
   procedure Receive
     (S : in out Subscriber; Msg : out Message_Type; Success : out Boolean);
   ...
```

Each instantiation creates new, distinct `Channel`, `Publisher`, and
`Subscriber` types. A `Pressure` subscriber's `Attach` takes an access to
the `Pressure` channel type, so passing a `Temperature` channel is a type
error, and `Publish` / `Receive` only accept the topic's `Message_Type`.

**Evidence that mismatches refuse to build.** Five cases in
[`tests/should_fail/`](../tests/should_fail/) must fail to compile:

| Case | Mismatch | GNAT reports |
|---|---|---|
| `subscriber_wrong_type.adb` | `Pressure` subscriber on a `Temperature` channel | expected / found access to `Channel` of two different instances |
| `publish_wrong_type.adb` | publish a `Pressure` on a `Temperature` topic | expected type `"Temperature"`, found type `"Pressure"` |
| `lookalike_records.adb` | two records with identical fields | two different instances, even though the fields match |
| `derived_type.adb` | `type Celsius is new Float` vs `Float` | two different instances |
| `receive_into_wrong_var.adb` | `Receive` into a `Pressure` variable | expected type `"Temperature"`, found type `"Pressure"` |

[`check_should_fail.sh`](../tests/should_fail/check_should_fail.sh) (and
the `.ps1` twin) compiles each case and passes only if the compile fails
**and** every needle in
[`expected_errors.txt`](../tests/should_fail/expected_errors.txt)
appears in the output. The needles name the offending line and both
sides of the mismatch, so a syntax error or a missing file cannot pass
as a type error; a deliberately wrong needle makes the script fail
(recorded in [`docs/decisions.md`](decisions.md), Sprint 5 entries). CI
runs it on every push.

Matching pairs work: `tests/src/test_type_safety.adb` sends and receives
on `Temperature` and `Pressure` topics and instantiates one topic per
overflow policy.

**The stringly-typed foil.** [`demo/src/foil.adb`](../demo/src/foil.adb)
is a tiny broker where topics are names and messages are text. It makes
the same mistake as `subscriber_wrong_type.adb`: a pressure gauge and an
alarm panel subscribe to `sensors/temperature`. It compiles, and at run
time the gauge silently reads "21.5 kPa" (wrong data, no error) and the
alarm panel raises `Constraint_Error` decoding "21.5" as an alarm code.
CI runs the foil and checks that both failures appear. Side by side:

| | Foil (strings) | Beacon (generics) |
|---|---|---|
| Wrong subscriber type | compiles; wrong data or exception at run time | does not compile |
| When you find out | when the message arrives, maybe in production | at build time |

The presentation order is in [`docs/demo-script.md`](demo-script.md).

## 3. No type erasure

The easy version of the claim is "generics reject a mismatch." The
stronger claim, and the one we defend, is that **the message type is
kept all the way through the broker**: no path converts messages to
bytes, opaque blobs, or unchecked untyped storage.

| Broker path | Where | What it stores |
|---|---|---|
| Subscriber queues | `Bounded_Queue` in [`src/beacon-topic.ads`](../src/beacon-topic.ads) holds `Buf : Ring.Buffer` | `Ring` is `Beacon.Ring` instantiated with `Element_Type => Message_Type` |
| Ring storage | `Element_Array is array (Index) of Element_Type` in [`src/beacon-ring.ads`](../src/beacon-ring.ads) | `Message_Type` values |
| Late-join holding queue | `Channel.Holding : Bounded_Queue` | same typed queue |
| Holding-to-subscriber transfer | `Attach (S, C)` in [`src/beacon-topic.adb`](../src/beacon-topic.adb) | `Get` into a `Message_Type` variable, then `Put_Reject` |
| Disconnect cleanup | `Detach` / `Finalize` call `Bounded_Queue.Close` | `Ring.Clear`; unread messages are counted, never converted |

There is no `Unchecked_Conversion`, `System.Address` arithmetic, stream
attribute, or `Storage_Elements` buffer anywhere in `src/`. Everything
runs in one process as Ada tasks, so the compiler sees both sides of
every topic.

## 4. The registry decision

A registry would let code look up topics by name at run time. We
documented three options (tagged base with membership check, name plus
type fingerprint as generic formals, a catalog package) in
[`docs/registry-options.md`](registry-options.md) and **deferred** it.
Type safety comes from distinct instantiations, proven by the
should_fail suite. Any name-based lookup would reintroduce a run-time
check, which is exactly what the foil shows going wrong.

## 5. The delivery guarantee

Beacon is **at-most-once**: a successful `Publish` puts one copy on each
attached subscriber's queue, and a successful `Receive` removes it for
good. There is no ack, retry, or persistence. The trade-off: it is
simple and fits a non-blocking `Receive`, but a message can be lost when
a queue is full (under the drop policies, or refused under `Reject`) or
when a subscriber leaves with unread messages. Details:
[`docs/delivery-guarantee.md`](delivery-guarantee.md).

Test: [`tests/src/test_delivery.adb`](../tests/src/test_delivery.adb)
publishes four values, checks each is received exactly once in order,
checks there is no redelivery, and checks `Queue_Full` on overflow. The
whole suite passes 20 runs in a row with
[`tests/run_repeat.sh`](../tests/run_repeat.sh) / `.ps1`, locally
(recorded in [`docs/decisions.md`](decisions.md)) and in CI on every
push.

## 6. Subscriber lifecycle

- **Join:** `Attach` registers the subscriber in the channel's protected
  `Registry` and gives it its own `Bounded_Queue` slot (up to
  `Max_Subscribers`).
- **Leave:** `Detach` closes the queue first (unread messages count as
  `Dropped`, a publisher blocked on it is released by the
  `when not Ring.Is_Full (Buf) or else Closed` barrier), then frees the
  slot.
- **Late-join:** messages published while nobody is attached go to the
  channel's typed holding queue; the first subscriber to attach takes
  that backlog. Later joiners start empty (decision record in
  [`docs/decisions.md`](decisions.md)).
- **Automatic detach:** `Subscriber` is `Limited_Controlled`, and its
  `Finalize` calls `Detach`. A subscriber that goes out of scope, or
  whose task ends, cannot forget to unsubscribe.

Tests: [`test_lifecycle.adb`](../tests/src/test_lifecycle.adb) (attach,
double attach raises `Already_Attached`, detach, use after detach raises
`Not_Attached`, late-join backlog order) and
[`test_auto_detach.adb`](../tests/src/test_auto_detach.adb) (a
subscriber's scope ends mid-stream; the channel keeps working, the other
subscriber keeps receiving, and a `Block` publisher is released). The
demo shows it live: the logger leaves by going out of scope, with no
`Detach` call.

## 7. Back-pressure

Each topic picks its overflow policy at compile time with the `Policy`
generic formal (decision in [`docs/decisions.md`](decisions.md)):

| Policy | Full queue behavior | Cost |
|---|---|---|
| `Block` | publisher waits for room or for the subscriber to leave | waiting; one slow subscriber stalls the publisher for all (head-of-line blocking) |
| `Drop_Oldest` | oldest queued message discarded | silent loss of old data (counted) |
| `Drop_Newest` | new message discarded | silent loss of new data (counted) |
| `Reject` (default) | `Publish` raises `Queue_Full` | errors the caller must handle; partial fan-out possible |

Benchmark (release build, one fast producer and one slow consumer, 3 s,
16 configurations x 5 runs, medians;
[`docs/benchmark.md`](benchmark.md),
[`bench/results/results.csv`](../bench/results/results.csv),
[`bench/results/medians.csv`](../bench/results/medians.csv)):

- `Block`: received equals published, nothing dropped, and the producer
  is blocked for about the whole run.
- `Drop_*`: the producer never waits and completes about 32 million
  publishes in 3 s, almost all dropped.
- `Reject`: about 0.87 million attempts in 3 s; raising `Queue_Full`
  makes each refused attempt roughly 37x slower than a drop.
- Received counts are bound by the Windows timer tick (about 15.6 ms per
  `delay 0.001`), which `docs/benchmark.md` explains.

![Received per second](../bench/results/throughput.png)
![Dropped](../bench/results/dropped.png)
![Producer blocked time](../bench/results/blocked_time.png)

More on policies: [`docs/back-pressure.md`](back-pressure.md).

## 8. Test suite

[`tests/src/tests.adb`](../tests/src/tests.adb) runs every suite;
`Test_Support.Summary` sets a failing exit status if any check fails, so
CI turns red. Tests check counts and order, never timing thresholds.

| Scenario | Correct behavior | Test |
|---|---|---|
| Type safety | Matching pairs send and receive; mismatches do not compile | `test_type_safety.adb`, `tests/should_fail/` |
| Delivery | Each published value is received exactly once, in order, with no redelivery | `test_delivery.adb` |
| Lifecycle | Attach, detach, double attach, use after detach, and late-join backlog behave as specified | `test_lifecycle.adb` |
| Auto-detach | A subscriber leaving scope detaches itself, with no hang, and others keep receiving | `test_auto_detach.adb` |
| Fan-out | With N subscribers and M messages under a non-dropping policy, every subscriber receives all M in publish order | `test_fan_out.adb` |
| Slow consumer, `Block` | The publisher waits, no message is lost, and `Blocked_Time > 0` | `test_slow_consumer.adb` |
| Slow consumer, `Drop_Oldest` | The slow subscriber ends with the newest `Capacity` messages and `Dropped = M - Capacity` | `test_slow_consumer.adb` |
| Slow consumer, `Drop_Newest` | The slow subscriber ends with the first `Capacity` messages and `Dropped` matches | `test_slow_consumer.adb` |
| Slow consumer, `Reject` | `Publish` raises `Queue_Full` once the queue fills and `Rejected` counts it | `test_slow_consumer.adb` |
| Disconnect mid-delivery | A subscriber leaving mid-stream causes no hang, no publisher exception, and no loss for others | `test_disconnect.adb` |
| Disconnect under `Block` | A publisher blocked on a full queue is released when that subscriber detaches | `test_disconnect.adb` |
| Stats | Every counter matches the known number of operations | `test_stats.adb` |
| Repeat run | The whole suite passes 20 runs in a row | `run_repeat.sh` / `.ps1` |

The suite also passes under the validation profile
(`alr build --profiles '*=validation'`, which turns on `-gnata`), so the
`Beacon.Ring` contracts and the `Bounded_Queue` invariant asserts
(`Check_Invariant` in `src/beacon-topic.adb`) are checked at run time.
CI runs the normal suite, the 20-run loop, the validation run, the
should_fail checker, the demo, the foil, and the proof
([`.github/workflows/ci.yml`](../.github/workflows/ci.yml)).

## 9. SPARK proof of the ring buffer (stretch)

The ring buffer behind every queue is its own generic package,
[`Beacon.Ring`](../src/beacon-ring.ads), written in SPARK. Its contracts
say that `Push` needs room and adds one element, `Pop` needs an element
and removes one, `Push_Drop_Oldest` reports whether it dropped, and the
length stays in `0 .. Capacity` (the `Count_Type` subtype). The
tail-index arithmetic is written so that no intermediate value can
exceed `Capacity`.

[`prove/`](../prove/) instantiates it at capacity 1, 16, and
`Positive'Last` (the overflow edge case) and runs:

```text
cd prove
alr exec -- gnatprove -P prove.gpr --level=2 --checks-as-errors=on
```

Result with gnatprove 16.1.0: **all 61 checks proved** (6
initialization and 15 termination checks by flow analysis; 22 run-time
checks and 18 functional contracts by CVC5), with nothing justified and
nothing unproved. The proof found one real edge case on the way:
with `Capacity => 1`, the old "next index" expression `I + 1` was
statically out of range in the unreachable branch, which GNAT reports
for any topic declared with capacity 1. It is now `(I mod Capacity) + 1`.

What is proved: the absence of run-time errors in the ring (no index out
of range, no overflow, length bounds) and the length contracts. What is
not: FIFO order as a functional property (the test suite covers it), and
the task-safety layer (`Bounded_Queue` is a protected object, outside
SPARK).

## 10. What we did not build

- **Network transport.** Across processes the compiler cannot see both
  sides, so a mismatch would be caught at connection time with a type
  fingerprint at best. That is a weaker guarantee than the thesis, so it
  stayed out.
- **Persistence and a dead-letter path.** At-most-once with counted
  drops was enough for the semester; dropped messages are counted in
  `Stats`, not kept.
- **A run-time registry** (section 4).
- **Benchmarks against other brokers.** Out of scope; our benchmark
  compares Beacon's own policies.

## 11. Honest results

**Works, with evidence:** compile-time rejection of every mismatch case
we tried; at-most-once delivery; fan-out; join, leave, late-join, and
automatic detach; all four overflow policies; disconnection including
the `Block` release; exact stats; 20/20 repeat runs; a SPARK-proved ring
buffer; a demo that runs with no input and checks its own outcome; and
CI green on `main`
([run 43488369926](https://github.com/JacobBerd/beacon/actions/runs/43488369926)
and later).

**Partial or limited:**

- Under `Reject`, a `Queue_Full` in the middle of fan-out leaves the
  subscribers that already accepted the message with it (partial
  fan-out; decision in `docs/decisions.md`).
- Under `Block`, one slow subscriber stalls the publisher for every
  subscriber (head-of-line blocking), by design and measured.
- Only the first subscriber after a quiet period gets the holding
  backlog.
- The benchmark's absolute received counts depend on the OS timer
  resolution; the comparison between policies is what the numbers
  support.
- The proof covers the ring buffer, not the protected-object layer.
- The should_fail needles match GNAT 16.1.0 error text; CI pins that
  toolchain.

**What we would do next:** a dead-letter topic of the same message type,
per-subscriber policies instead of per-topic, a proof of FIFO order with
a functional model, and a cross-process mode with a runtime type
fingerprint, presented as a separate, weaker guarantee.
