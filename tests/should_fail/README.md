# should_fail — type mismatches must not compile

Each `0N_*.adb` case mixes incompatible Beacon topic types. They are
**not** part of the normal `tests` Alire build.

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
the substring listed in `expected_errors.txt`.
