# Compiler command options

This gate checks `CommandOptions` (`compiler/src/CommandOptions.bas`), the
module of the UBE compiler that reads the compiler's command line.

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/command-options/check.ps1 -BootstrapExe <bootstrap-executable>
```

The gate compiles the real `CommandOptions` module and the Windows argument
parser it depends on. It does not treat any parsed path as a file, and it does
not run any command that a test input describes. The same source assertions
run at O0 and at O2. Each generated executable must have an AMD64 PE header
and has a time limit. Evidence stays in the folder that the script prints.

## `CommandOptions.TryParse`

`CommandOptions.TryParse(CommandLine, Options, Diagnostic) As Boolean` accepts
only these command forms. The spelling is exact and case-sensitive.

```text
<executable> --emit-llvm <project.UBE> <output.ll> [--stdlib <path>]
<executable> --build <project.UBE> <output.exe> [--clang <path>] [--stdlib <path>]
<executable> --emit-llvm-ide <project.UBE> <output.ll> [--stdlib <path>]
<executable> --build-ide <project.UBE> <output.exe> [--clang <path>] [--stdlib <path>]
```

`--clang` and `--stdlib` may come in either order. Each may be given once.
`--clang` is accepted only with the two build forms. The parser accepts no
other command.

Input:

- `WindowsArguments.TryReadArgument` handles quoting and checks that the raw
  text is valid UTF-8.
- The caller keeps the raw command line.
- Arguments 2 and 3 are the project and the output. They must not be empty.
  They are not normalized, not opened, and not checked for a file extension
  here.

Result, in `CommandRequest`:

| Field | Value |
|---|---|
| `Mode` | 1 for emission, 2 for a build. |
| `ClangArgument` | Zero when `--clang` is absent. Otherwise the index of the argument that holds the path (5 or 7). |
| `LibraryArgument` | Zero when `--stdlib` is absent. Otherwise the index of the argument that holds the path (5 or 7). |
| `IsInIDE` | `True` only for the two `-ide` forms. The ordinary forms set it `False`, whatever the request held before. |

Diagnostic, in `CommandDiagnostic`:

| Field | Value |
|---|---|
| `Code` | 0 on success, 1 for a usage error, 2 when an argument cannot be read. |
| `Argument` | The index of the argument that was being checked, counted from zero. When the raw text is invalid, the index is zero. |

Rules:

- A successful parse sets both diagnostic fields to zero.
- A refused command leaves every field of `Options` as it was.
- A usage error leaves `Err` as it was.
- When a helper fails, `Err` holds the helper's error: 5 for invalid raw text,
  7 for a failed allocation.
- The request and the scratch storage belong to the caller or to the one call.

## What the gate checks

The script holds 49 command lines, each with the expected result written by
hand. The count was taken from the script text on 2026-12-05. They cover:

- both modes and the two `-ide` forms;
- `--clang` and `--stdlib`, alone, together and in both orders;
- spaces, tabs and Unicode text;
- escaped quotes and backslashes at the end of an argument;
- a flag written with quotes inside it;
- paths that begin with dashes;
- missing and empty arguments;
- unknown flags and flags in the wrong letter case;
- `--clang` with an emission form;
- a flag given twice;
- extra arguments at the end;
- raw input that is invalid UTF-8, contains NUL, or is empty.

Each assertion requires the exact status, diagnostic code and index, request
fields and `Err`.

Allocation failures:

- The fully filled build command makes 19 allocation calls: three for each
  argument that is present and one for the absent seventh argument.
- The script fails each of these calls in turn, together with its retry.
- Each failure must keep the old request and report the exact argument index
  and `Err` 7. Parsing the same command afterwards must succeed.
- After the context is disposed, no allocation may be live, at each
  optimization level.

Negative control: the spelling of the first mode is changed while its expected
request stays. The program must then end with exit code 100.

## What the gate does not check

Project loading, running the backend, publishing the output, and a compiler
that builds itself. Other gates check these.

## Recorded results

No run is recorded in this file.
