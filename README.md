# Beacon

Beacon is an in-process publish-subscribe library in Ada. A topic is a
generic package instantiated on a message type, so a publisher and a
subscriber that disagree about the type **fail to compile**. Queues,
the late-join holding buffer, and disconnect cleanup all keep the
message type end to end (no type erasure). The full writeup is
[`docs/design.md`](docs/design.md).

## Requirements

- [Alire](https://alire.ada.dev/) 2.1.1 or later (`alr`). It fetches the
  GNAT 16.1.0 / gprbuild 26.0.1 toolchain the project is tested with
  (`alr toolchain --select gnat_native=16.1.0 gprbuild=26.0.1`).
- Python 3 with `matplotlib`, only to regenerate the benchmark charts.
- Commands below are written for bash; PowerShell equivalents are noted
  where they differ.

## From a clean checkout

```text
git clone https://github.com/JacobBerd/beacon.git
cd beacon
```

| Step | Command (from the repo root) | Expected result |
|---|---|---|
| Build the library | `alr build` | `Success: Build finished successfully` |
| Run the test suite | `cd tests && alr run` | `All tests passed.`, exit 0 |
| Repeat the suite 20 times | `cd tests && bash run_repeat.sh` (PowerShell: `.\run_repeat.ps1`) | `All 20 runs passed.` |
| Suite with assertions and contracts on | `cd tests && alr build --profiles '*=validation' && ./bin/tests` | `All tests passed.` |
| Type mismatches refuse to build | `cd tests/should_fail && bash check_should_fail.sh` (PowerShell: `.\check_should_fail.ps1`) | 5 `PASS` lines, `All should_fail cases passed.` |
| Stringly-typed foil fails at run time | `cd demo && alr build && ./bin/foil` | `WRONG DATA` and `RUNTIME FAILURE` lines, exit 0 |
| Demo (no input, about 10 s) | `cd demo && alr run` | One status line per second, three `PASS` lines, exit 0 |
| SPARK proof of the ring buffer | `cd prove && alr update && alr exec -- gnatprove -P prove.gpr --level=2 --checks-as-errors=on` | `Success: all checks proved` |
| Benchmark (about 5 min) | `cd bench && alr build --release && ./bin/bench` | Writes `bench/results/results.csv` (80 rows) |
| Benchmark charts and medians | `python bench/plot.py` | Writes `medians.csv`, `medians.md`, and three PNGs in `bench/results/` |

CI ([`.github/workflows/ci.yml`](.github/workflows/ci.yml)) runs every
step above except the benchmark on each push.

## Layout

| Path | Contents |
|---|---|
| `src/` | `Beacon` (overflow policy), `Beacon.Topic` (generic topic), `Beacon.Ring` (SPARK ring buffer) |
| `tests/` | Test suite crate; `tests/should_fail/` holds cases that must not compile |
| `demo/` | Typed sensor demo and the stringly-typed foil |
| `bench/` | Back-pressure benchmark, results, and `plot.py` |
| `prove/` | Proof-only crate for `gnatprove` |
| `docs/` | Design writeup, decisions, method notes, demo script |

## Minimal use

```ada
type Temperature is record
   Celsius : Float;
end record;

package Temp_Topic is new Beacon.Topic
  (Message_Type => Temperature, Policy => Beacon.Drop_Oldest);

Chan : aliased Temp_Topic.Channel;
Pub  : Temp_Topic.Publisher;
Sub  : Temp_Topic.Subscriber;
...
Pub.Attach (Chan'Access);
Sub.Attach (Chan'Access);
Pub.Publish ((Celsius => 21.5));
Sub.Receive (Msg, Got);
```

Keep the channel declared in the same scope as the instantiation (see
`AGENTS.md`).
