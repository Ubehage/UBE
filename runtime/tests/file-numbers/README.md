# File numbers and file position

Two primitives of the native runtime that VB6's numbered files (`Open … As
#1`, `Line Input #1`, `Close #1`) are built on. Added on 2026-12-01 as the
first step of "the numbered-file statements" in `compiler/Roadmap.md`. The
statements built on them are recorded in
`compiler/tests/numbered-files/README.md`.

Two more were added on 2026-12-02 for writing, and are described at the end:
`TryExchangeNumberState` and `TryOpenForWriting`.

Both are declared in `std-lib/src/portable/FilePrimitives.bas`.

## `TryExchangeNumber`

```vb
Public Intrinsic Function TryExchangeNumber(ByVal Number As Long, ByVal Expected As Long, ByVal Replacement As Long, ByRef Found As Long) As Boolean
```

The runtime keeps one cell for each file number from 1 to 512. A cell holds a
file token, or zero when the number is free. The primitive gives the cell
`Replacement` if it holds `Expected`, in one atomic step, and reports in
`Found` what the cell held.

| Use | Call | True means |
|---|---|---|
| Bind a free number | `(Number, 0, Token, Found)` | The number was free and is now bound |
| Find the token of a number | `(Number, 0, 0, Found)` | The number is free; otherwise `Found` is its token |
| Free a number | `(Number, Token, 0, Found)` | The number held that token and is now free |

A number outside 1 to 512 gives False and leaves `Found` alone. The primitive
sets no error number.

Why it is in the native runtime: the file numbers are shared by every thread
of a program, UBECore has no module-level variables, and UBE source has no
lock without an object. With an atomic exchange, of two threads that bind the
same free number exactly one succeeds.

## `TryMove`

```vb
Public Intrinsic Function TryMove(ByVal Token As Long, ByVal Offset As Long, ByVal Origin As Long, ByRef Position As Long, ByRef Failure As Long) As Boolean
```

Moves the position of an open file by `Offset` bytes from its start
(`Origin` 0), from where it is (1) or from its end (2), and reports the new
position counted from the start. `TryMove(Token, 0, 1, Position, Failure)`
reads the position without moving it.

| Refused | `Failure` | Error number |
|---|---|---|
| `Origin` outside 0 to 2 | `InvalidRequest` (1) | 5 |
| The operating system refuses, as for a position before the start | `ReadFailed` (5) | 57 |
| A new position above 2,147,483,647 | `TooLarge` (4) | 6 |
| A token that is not an open file | `InvalidToken` (9) | 5 |

A position past the end of the file is allowed, as the operating system
allows it. On Windows the primitive calls `SetFilePointerEx`.

## Where it is built

| Place | What |
|---|---|
| `bootstrap/src/NativeFileRuntime.bas`, `FileNumbersAndPositionIR` | The native code; `compiler/llvm/windows-runtime.ll` is generated from it |
| `bootstrap/src/SourceSemantics.bas`, `SourceEmitter.bas` | The seed's signatures and calls |
| `compiler/src/PrimitiveRoles.bas`, `NativeIntrinsics.bas`, `compiler/text/catalog.json`, `compiler/llvm/templates.json` | The compiler's signatures, names and calls |
| `bootstrap/tools/native-imports.ps1`, `bootstrap/src/NativeBackend.bas`, `compiler/llvm/kernel32.def` | `SetFilePointerEx` as an import |

## Not checked

- Two threads binding one number at the same time. The exchange is a single
  `cmpxchg` instruction; no test races it.
- A program built by the seed that calls the primitives. The seed compiles
  their declarations when it builds the compiler, and nothing calls them
  there.
- A position above 2,147,483,647, which needs a file of that size.

## Test

```powershell
powershell -NoProfile -File runtime/tests/file-numbers/check.ps1 -CompilerExe <UBE.exe>
```

It builds one program, unoptimized and optimized, that calls both primitives
through 45 checks and returns 42, or the number of its first failing check.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `runtime/tests/file-numbers/check.ps1 -CompilerExe <UBE.exe>` | These two primitives | Passed, 4 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 128 passed, 26 skipped, 4 failed |

Three of the failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`). The fourth,
`compiler/tests/ide-context/loading-check.ps1`, fails now and then; it passed
when run again alone against the same compiler.

## Added for writing

Two more primitives, added on 2026-12-02 for `Open … For Output`, `For
Append` and `Print #`. This gate does not call them; they are checked through
the statements by `compiler/tests/numbered-files/writing-check.ps1`.

```vb
Public Intrinsic Function TryExchangeNumberState(ByVal Number As Long, ByVal Expected As Long, ByVal Replacement As Long, ByRef Found As Long) As Boolean
Public Intrinsic Function TryOpenForWriting(ByRef PathUtf8() As Byte, ByVal Keep As Long, ByRef Token As Long, ByRef Failure As Long) As Boolean
```

- **`TryExchangeNumberState`** exchanges a second cell of a file number,
  exactly as `TryExchangeNumber` exchanges the token. The runtime gives the
  cell no meaning. `NumberedFiles` keeps in it how many characters stand on
  the line being written, which `Print #` needs for commas and `Tab`. In the
  native text both tables go through one routine, `@ube.file.cell`.
- **`TryOpenForWriting`** opens a file for writing and creates it when it is
  not there. With `Keep` zero an existing file is emptied; otherwise it is
  left as it is. The position is at the start either way. The file is opened
  so that nothing else can open it while it is open. With `Keep` 2 (added
  for `Binary` and `Random` files) the file can be read as well as written,
  and others may open it for reading and writing at the same time; the
  runtime keeps such a file as resource kind 6.
- **A file in use.** Every way of opening a file (`TryOpen`, `TryCreateNew`,
  `TryOpenForWriting`) now reports failure `FileInUse` (20), error number 70,
  when the operating system refuses because the file is open elsewhere in a
  way that does not allow it. Before, that was `OpenFailed` (3), error 57.
  On Windows it is `ERROR_SHARING_VIOLATION`, read in
  `@ube.target.file.outcome` directly after `CreateFileW`.

Built in `bootstrap/src/NativeFileRuntime.bas` (`@ube.file.state`,
`@ube.file.rewrite`, `@ube.target.file.rewrite`, and modes 4 and 5 of
`@ube.file.open.mode`), with the same wiring as the two above: roles 69 and
70 in `compiler/src/PrimitiveRoles.bas`, two templates, two catalog texts,
and two cases each in the seed's `SourceEmitter.bas` and
`SourceSemantics.bas`.
