# failure-flow: the error-flow test source

This folder has no gate of its own. It holds one UBE source file and the list
of its checks:

- `SourceOracle.bas` has eight `Check...` functions. Each returns 0 when the
  error flow it tests is right.
- `source-oracles.json` lists the eight functions and the bit that stands for
  each of them.

The error rules being tested are in `../../../lang-doc/language-spec.md`,
section 3.4. How the bootstrap implements them is in
[LOWERING.md](../../LOWERING.md).

Three gates use the files:

- [`native-compilation/check.ps1`](../native-compilation/README.md) compiles
  them with the bootstrap and runs all eight checks at O0 and O2, with an
  input that is read at run time.
- `source-parsing/check.ps1` parses them.
- `source-semantics/check.ps1` checks them semantically.

## The eight checks

| Bit | Function | Checks |
|---|---|---|
| 1 | `CheckSuccessZero` | A successful call that returns zero gives a usable result and leaves an older `Err` 5 unchanged. |
| 2 | `CheckRaiseExit` | `Err.Raise` leaves the procedure at once, so the caller's statement fails. `Err` is 5, the result of the raising function is not stored and the code after the raise does not run. |
| 4 | `CheckDefaultContinuation` | Without a handler, a failed statement skips the rest of its expression and its assignment. The next statement sees the old value 25. |
| 8 | `CheckCallerHandler` | An enabled handler of the caller receives the failure; execution does not continue with the next statement. |
| 16 | `CheckActiveHandler` | A call that fails inside a running handler does not enter the handler again and is not passed on. Its assignment is skipped and the handler continues. |
| 32 | `CheckCleanupOrder` | Clean-up written before `Err.Raise` runs. Clean-up written after it does not. |
| 64 | `CheckByRefPreservation` | A write through a `ByRef` parameter made before the failure stays visible. |
| 128 | `CheckRepeatedError` | Two failures with the same error number are still two separate failures. |

The clean-up in check 32 sets markers that the test can read. It does not use
real operating-system resources.

## Recorded result

The recorded run is in `source-oracles.json`:

> 2026-11-10: native-compilation/check.ps1 passed all 23 groups, including source-oracle O0/O2 checks and input-zero negative control; evidence directory ube native compilation 7ad953f1-5dfb-4994-b557-cbcc35084c7d.

## The removed prototype

Before the bootstrap could compile UBE source, this folder held a hand-written
LLVM file (`probe.ll`) and a `check.ps1` that ran it. The prototype showed
that ordinary native calls and branches can implement the eight checks above.
It was not produced by any compiler and never read `SourceOracle.bas`. Both
files have been removed; they are in the Git history.

Its recorded run, from 2026-11-10:

`rtk proxy powershell -NoProfile -File bootstrap/tests/failure-flow/check.ps1`
passed using installed Clang 23.1.3 and LLD. Both O0 and O2 produced PE x64
outputs returning exactly 0 for all eight assertions. O2 negative controls
returned exactly 158 for false success and 4 for committing a failed
assignment. Evidence artifacts:
`C:\Users\Ubehage\AppData\Local\Temp\ube-failure-flow-b5c240fc-6085-4cd2-9959-e136593b3e9f`.

The script named in that command no longer exists.
