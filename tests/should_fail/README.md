# should_fail — type mismatches must not compile

Each `*.adb` case here mixes incompatible Beacon topic types. They are
**not** part of the normal `tests` Alire build; `should_fail.gpr` builds
one case at a time.

| Case | Mismatch |
|---|---|
| `subscriber_wrong_type.adb` | `Pressure` subscriber attached to a `Temperature` channel |
| `publish_wrong_type.adb` | `Pressure` value published on a `Temperature` topic |
| `lookalike_records.adb` | Two records with identical fields are still different topics |
| `derived_type.adb` | `type Celsius is new Float` vs `Float` |
| `receive_into_wrong_var.adb` | `Receive` into a `Pressure` variable on a `Temperature` topic |

## Check all cases

From `tests/should_fail/`:

```text
powershell -File check_should_fail.ps1
```

or:

```text
./check_should_fail.sh
```

Each case must fail to compile **and** the compiler output must contain
every needle listed for it in `expected_errors.txt`. The needles name the
offending line and both sides of the mismatch (expected and found type,
or the two instantiations), so a syntax error, missing file, or style
warning cannot pass as a type error. The needles match GNAT 16.1.0, the
toolchain CI pins.
