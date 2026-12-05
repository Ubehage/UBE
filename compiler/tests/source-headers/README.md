# Source file heads

UBE reads source files that start the way Visual Basic 6 writes them
(`lang-doc/language-spec.md`, section 4).

| File | Starts with |
|---|---|
| Standard module (`.bas`) | `Attribute VB_Name = "Name"` |
| Class (`.cls`) | `VERSION 1.0 CLASS`, optionally a `BEGIN ... END` block of designer settings, then `Attribute VB_Name = "Name"` |

Other `Attribute VB_...` lines after the name are accepted and not used. The
settings inside `BEGIN ... END` are not used either. Nothing else is required
at the top of a file. `Ube`, `Source` and `Module` are ordinary names.

The earlier `UBE SOURCE 1 MODULE` line and `Attribute UBE_Name` were removed on
2026-11-30 and are rejected like any other file without a name.

## What is rejected

| Head | Reported as (operation/code/reason) |
|---|---|
| No `Attribute VB_Name` | 8/2/33 |
| `Attribute VB_Name` twice | 8/2/33 |
| A class head in a `.bas` file, or no class head in a `.cls` file | 8/2/43, at line 1, column 1 |
| `BEGIN` without `END` | 8/2/32 |

## Test

```powershell
powershell -NoProfile -File compiler/tests/source-headers/check.ps1 -CompilerExe <UBE.exe>
```

It builds and runs a module and a class written exactly as the VB6 editor
saves them, builds a program that uses `Source`, `Ube` and `Module` as variable
names, and checks that each rejected head stops the build with a located
message and writes no output file.

The code is `SourceParser.ParseEnvelope` and `SourceParser.ParseClassPreamble`
in `compiler/src`, and the kind check in `ProjectLoader.TryLoadSource`. The
seed reads only standard modules: `ValidateSource` in
`bootstrap/src/ProjectLoader.bas` and `ParseEnvelope` in
`bootstrap/src/SourceParser.bas`.

## Record

Finished 2026-11-30, in three steps: the compiler accepted the VB6 head beside
the earlier one; all 227 source files, the three generated modules and the test
scripts that write sources were converted, and the seed was changed to read the
VB6 head; then the earlier head was removed from compiler and seed.

Evidence for the final state, with seed and compiler built by
`bootstrap/tools/build-from-vb6.ps1 -Verify`:

- The rebuild comparison (`bootstrap/tests/self-hosting/rebuild-check.ps1`) passes.
- `bootstrap/tests/self-hosting/check.ps1`: 1012 assertions pass.
- `bootstrap/tools/run-gates.ps1`, all gates: 116 passed, 4 failed. Three are the
  long-known failures (`compiler/tests/debug-capability/check.ps1`,
  `bootstrap/tests/concurrent-compilation/check.ps1`,
  `runtime/tests/managed-text/support-install-check.ps1`). The fourth,
  `compiler/tests/object-monitors/admission-check.ps1`, still expected the
  kind mismatch at column 14; with the expectation corrected to column 1 it
  passes when run alone.
