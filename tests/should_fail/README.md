# should_fail — type mismatch must not compile

`mismatch.adb` attaches a `Pressure` subscriber to a `Temperature`
channel. Those types come from different `Beacon.Topic` instantiations,
so GNAT must reject the program.

This directory is **not** part of the normal `tests` Alire build
(`tests.gpr` does not list it).

## How to verify

From the `tests/` directory, after `alr build` has configured beacon:

```text
alr exec -- gprbuild -P should_fail/should_fail.gpr
```

Expect a compile error about incompatible access / channel types.
A successful link would mean the mismatch test is broken.
