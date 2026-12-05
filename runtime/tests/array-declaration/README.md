# Resetting a dynamic array that a worker has captured

This regression test covers one case in `NativeStorage.NeutralStorage`: a local
`Dim` of a dynamic array runs a second time, and the array already exists.

The array descriptor (the small record that holds the bounds and the address of
the elements) can already be shared with a worker thread. This happens when the
array was passed `ByRef` in an ordinary `CallNew`. The rule that the test
protects:

- The synchronized clear is the complete reset of the array.
- Writing an empty descriptor directly is valid only before the descriptor is
  published, that is, before another thread can see it.

## How to run

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/array-declaration/check.ps1 -CompilerExe <UBE.exe>
```

| Parameter | Meaning |
|---|---|
| `-CompilerExe <path>` | The compiler that emits the LLVM text for the test program. Required unless `-LoweredIR` is given. |
| `-LoweredIR <path>` | LLVM text that was already emitted for `ThreadPrimitives` followed by `Probe`. The script then does not call a compiler. |
| `-ExpectedExit <number>` | The exit code that the test program must return. The default is 0. |
| `-Clang <path>` | The default is `C:\Program Files\LLVM\bin\clang.exe`. |

The program is compiled and run unoptimized (O0) and optimized (O2). Every
external process has a time limit, and its evidence is kept.

## What it checks

`Probe.bas` runs one dynamic `Dim` twice.

1. In the first pass a real worker thread captures the array.
2. In the second pass a wrapper, which exists only in the test, calls the real
   runtime clear. It then releases the worker and waits for it. The worker
   resizes the same array and stores 42 and 99.
3. This places the worker's update after the clear has unlocked, but before the
   rest of the declaration runs.

The wrapper calls an ordinary source helper. There is no hook in production
code and no new primitive.

The source then asserts a length of two and both values. After that it resizes
the array to zero and checks the ordinary release.

The native part of the test requires: success of the source, all threads
finished, an empty resource registry, successful disposal of the context, and
zero tracked native allocations. Disposal does not free blocks that still have
a live reference. So it cannot hide the leaked elements of a descriptor that
was overwritten.

The exit code is a sum of bits:

| Bit | Meaning |
|---|---|
| 1 | The source reported a failure or a wrong value |
| 2 | Cleanup failed |
| 4 | Native allocations were retained |

This is one targeted interleaving. It does not show that every schedule of
array operations is safe.

## The correction it protects

For an array without fixed bounds, `NeutralStorage` returns early with success
when `ReleaseExisting` is true. Nothing else was changed: the initialization of
an unpublished descriptor and the handling of fixed arrays are as before.

## Record

Both runs were made on 2026-11-13, at O0 and O2.

The compiler without the correction was the second self-build from
`ube compiler rebuild ee02eff8-ab8e-476f-83e3-5f7d9e2e0e0f`. It failed all
three assertion groups (exit 7). The command was:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/array-declaration/check.ps1 -CompilerExe <unfixed-UBE.exe> -ExpectedExit 7
```

Evidence: `ube array declaration 2bfb23cc-8b58-461b-91e4-18dfd8e92e85`.

The corrected compiler source passed with exit 0. The command was:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/native-lowering/check.ps1 -BootstrapExe <qualified-bootstrap> -ArrayDeclarationOnly
```

That script emitted `ThreadPrimitives` followed by `Probe` through the
frontend and lowering code of the UBE-written compiler, and passed the output
to `check.ps1 -LoweredIR <path>`. It was removed on 2026-11-30 with the
`bootstrap/tests/native-lowering` folder (`bootstrap/RECORDS.md`, "Gates
retired on 2026-11-30"). Today the compiler itself emits the program:
`check.ps1 -CompilerExe <UBE.exe>`.

Evidence: `ube native lowering 3387577d-5766-45d3-bb03-07747fafd178`; native
evidence `ube array declaration 5007f770-e164-4309-a274-a07bd4ff0c1b`.

SHA256 of the sources that were tested:

- NativeStorage.bas: `7DA0AA6FD43DC2DE9039311574B77660A7DF32589881D8F6D7759C32EC4F8FA6`
- Probe.bas: `A4A0722D25E46E5817F176FEF1E1B7285602111541A8C2CE0411E1FAD0EE8A57`
