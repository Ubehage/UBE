# A failed If condition

A condition that fails counts as False. The rule is in
`lang-doc/language-spec.md`, section 3.4, "A failed condition". This gate
checks it for `If` and `ElseIf`, through the compiler and through the seed.

## Run

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <compiler-or-seed.exe>
```

`-Clang` gives the path of `clang.exe` (default
`C:\Program Files\LLVM\bin\clang.exe`).

## What it checks

`Probe.bas` is built and run four times: at O0 and O2 (without and with
optimization), each time unchanged and with one result changed.

- The unchanged source must return exactly 0.
- The changed source must return exactly 1.
- A build must print its success line and nothing on standard error.
- A run must give the exact exit status and print nothing.

Every run keeps the hashes of the compiler and the source, the process logs
and `report.json` in a folder `ube if errors <id>` under the temporary
folder.

The program checks:

- A failed condition records its error in `Err` and takes the False path, in
  a block `If`, a one-line `If`, a chain of `ElseIf`, a nested `If`, an `If`
  without `Else`, and a division of whole numbers.
- What remains of the condition is not worked out. Calls made before the
  failure stay made.
- An old error left in `Err` does not stop a condition that succeeds from
  taking its True path.
- `On Error Resume Next` follows the same rule.
- A handler set with `On Error GoTo` receives control. A handler that is
  already running is not entered again.
- An `Until` condition that fails, at the top or at the bottom of a loop,
  still ends the loop.

`Resume` is not built yet and is not tested here.

## How it is built

`NativeControl` in the compiler, and `SourceEmitter` in the bootstrap, send a
failed `If` or `ElseIf` condition to the place a False condition goes to.
Recording the error, calling a handler and releasing temporaries work as for
every failed statement. Loops were not changed by this work.

## Record

The correction was made on 2026-11-28.

Compilers used:

| Name | Path | SHA256 |
|---|---|---|
| Initial corrected compiler | `%TEMP%/ube if corrected compiler 20261128/UBE.exe` | `8CE9C0D2B777CA53C0174413EAFC587B571C9C3826B195162DF9E9CB51120AE4` |
| Fresh seed | `%TEMP%/ube source scanning d8d1e912-6d9d-4a7a-be0d-604aef9e92c4/build/UBE-Bootstrap.exe` | |
| Final compiler | `generation-2/UBE.exe` in `%TEMP%/ube compiler rebuild 8fb6c199-d6fa-4776-8548-d65d6b28678a` | `E99F0B8E678195B41E7D066FCF1E1AB47D151B73AA60FBA0D98D61A6C8153322` |

The commands:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <corrected compiler>
rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <fresh seed>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe <initial corrected compiler> -BootstrapExe <fresh seed>
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <initial corrected compiler>
rtk proxy powershell -NoProfile -File docs/assets/tools/validate-docs.ps1
```

| Run | Result | Evidence |
|---|---|---|
| `if-errors/check.ps1` on the compiler from before the correction | Failed at O0 with exit 13 (expected 0). This shows that the gate finds the fault. | `%TEMP%/ube if errors 9ba5203e-c1dd-475c-8c65-f8ac16d8526e` |
| `if-errors/check.ps1` on the corrected compiler | Passed: exact exit 0 at O0 and O2, and exit 1 with the changed result | `%TEMP%/ube if errors 6bacf727-c4cc-43f4-921f-a10a9cb0f3dd` |
| `if-errors/check.ps1` on the fresh seed | Passed all four native runs | `%TEMP%/ube if errors 0af4eba2-f50c-4685-a0ff-df3ac325ff6f` |
| `if-errors/check.ps1` on the final compiler | Passed all four exact O0/O2 native runs | `%TEMP%/ube if errors ec38d045-df0f-4d57-97c6-914a5180bbfe` |
| `source-scanning/check.ps1` | Passed 90 groups, including unchanged loop behaviour and an exact negative exit 23 | The folder above the fresh seed's `build` folder |
| `self-hosting/check.ps1` | All 1004 shared CLI conformance assertions passed. The suite checks deterministic emission, exact native results, diagnostics, preserved output on backend failures and timeouts, and recovery, through both the compiler and the seed. | `%TEMP%/ube compiler conformance 3a844d0e-16bd-4fef-bb40-b79543722084` |
| `self-hosting/rebuild-check.ps1` | Passed: the sources and assets match, successive LLVM outputs are identical byte for byte, and the native images are equal once the time stamp is set aside. LLVM SHA256: `75FE785C37CFCB04A9D9167E59EC84E722CC011B0EFF197EED0A16557FB5A8FE` | `%TEMP%/ube compiler rebuild 8fb6c199-d6fa-4776-8548-d65d6b28678a` |
| `validate-docs.ps1` | Passed 278 public HTML files, 4807 references and 191 word pages. How the pages look in a browser was not checked. | |
