# Demo script (about two minutes)

The presentation runs three things in this order: the stringly-typed foil
fails at **run time**, Beacon's should_fail cases **refuse to build**, and
then the typed demo runs. Everything is one process with Ada tasks.

## 1. The foil fails at run time (20 s)

```text
cd demo
alr build
./bin/foil            (PowerShell: .\bin\foil)
```

Source: [`demo/src/foil.adb`](../demo/src/foil.adb). Topics are names
and messages are text. A pressure gauge and an alarm panel subscribe to
`sensors/temperature` by mistake. Expected output:

```text
temperature sensor published celsius=21.5 on sensors/temperature
pressure gauge read 2.15000E+01 kPa  <-- WRONG DATA, no error raised
alarm panel: RUNTIME FAILURE, Constraint_Error decoding "21.5" as an alarm code
```

Talking point: the first mistake is silent and the second only shows up
when the code runs. Exit status 0 means both failures were observed.

## 2. Beacon refuses to build (30 s)

```text
cd tests/should_fail
./check_should_fail.sh       (PowerShell: .\check_should_fail.ps1)
```

Five cases, each must fail to compile with the expected and found types
named in the error (see [`tests/should_fail/README.md`](../tests/should_fail/README.md)).
Show `subscriber_wrong_type.adb` next to the foil: same mistake, and GNAT
reports

```text
subscriber_wrong_type.adb:25:25: error: expected an access type with designated private type "Channel" ... instance at line 18
subscriber_wrong_type.adb:25:25: error: found an access type with designated private type "Channel" ... instance at line 15
```

Expected checker output ends with `All should_fail cases passed.`

## 3. The typed demo (60 s)

```text
cd demo
alr run
```

Source: [`demo/src/demo.adb`](../demo/src/demo.adb). No input; it runs
for 10 seconds and prints one status line per second.

| Topic | Policy | Capacity | Publisher |
|---|---|---|---|
| `Temperature` | `Drop_Oldest` (only the latest matters) | 8 | 50 readings/s |
| `Pressure` | `Reject` (sensor is told with `Queue_Full`) | 8 | 20 readings/s |
| `Alarm` | `Block` (no alarm may be lost) | 4 | bursts of 6 every 2.5 s |

The dashboard drains every queue every 5 ms. The logger reads one message
per topic every 0.25 s and leaves at 5 s by going out of scope; it never
calls `Detach`, so the controlled `Subscriber` detaches itself.

Shape of the output (numbers vary from run to run):

```text
[01s] T pub=51 dash=51 log=4 lost=40 last=20.0C | P pub=21 rej=10 | A pub=5 dash=6 log=2 wait=0.23s | logger on
...
[05s] T pub=250 dash=249 log=19 lost=221 ... | A pub=12 dash=12 log=12 wait=0.85s | logger on
[06s] T pub=301 dash=301 log=20 lost=233 ... | A pub=18 dash=18 log=12 wait=0.87s | logger GONE
...
Logger left with 14 unread messages (discarded, counted as Dropped).
PASS: no alarm lost (Block): published 24, dashboard received 24
PASS: dashboard kept receiving after the logger left (260 -> 500 temperature readings)
PASS: no task ended with an exception
```

What to point at:

- `T lost` grows while the logger is attached: `Drop_Oldest` throws away
  old temperature readings in the slow logger's queue, while the
  dashboard still gets every reading.
- `P rej` grows: under `Reject` the pressure sensor gets `Queue_Full`
  when the logger's queue is full.
- `A wait` grows during alarm bursts while the logger is attached
  (`Block` makes the sensor wait for the slow queue: head-of-line
  blocking), then stops growing once the logger is gone.
- After `logger GONE`, the dashboard keeps receiving, and no alarm is
  lost (`A pub` equals `A dash` at the end).
- A line can momentarily show `dash` one above `pub`, because the
  channel's `Published` counter is bumped after the copy reaches every
  queue.

The program exits non-zero if an alarm was lost, the dashboard stopped
receiving, or any task ended with an exception. CI runs it on every push.

## 4. Benchmark charts (if time allows)

Show `bench/results/throughput.png`, `dropped.png`, and
`blocked_time.png`, explained in [`docs/benchmark.md`](benchmark.md).
