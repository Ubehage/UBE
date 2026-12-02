# Reading files by number

`Open … For Input As #n`, `Close`, `Line Input #`, and the functions `EOF`,
`LOF` and `FreeFile`. Added on 2026-12-02 as the second step of "the
numbered-file statements" in `compiler/Roadmap.md`. Writing (`Output`,
`Append`, `Print #`, `Write #`), `Input #`, and `Binary` and `Random` files
are the steps after it; the plan is in `compiler/Progress.md`.

```vb
Dim Text As String
Open "notes.txt" For Input As #1
Do While Not EOF(1)
    Line Input #1, Text
Loop
Close #1
```

## What it does

Checked against Visual Basic 6.00.9782 with two probe programs; every row is
what VB6 did.

| Source | Result |
|---|---|
| `Open path For Input As #n` | Opens the file for reading on number `n`. The `#` may be left out |
| `Close #n` , `Close #a, #b`, `Close n` | Closes the numbers |
| `Close` | Closes every open number |
| `Line Input #n, variable` | Reads the next line into a `String` variable. The `#` is required |
| `EOF(n)` | `True` when nothing more can be read |
| `LOF(n)` | The length of the file in bytes |
| `FreeFile` | The lowest number from 1 that is not open |

A line:

- ends at a carriage return, with the line feed after it when there is one;
- does not end at a line feed alone, which is part of the line;
- may be empty;
- needs no end when it is the last.

A Ctrl-Z byte (26) ends the file where it stands: `EOF` is true there and
nothing after it is read. An empty file has no line.

The file number is any expression. It is converted to an `Integer`, so `#1.5`
is number 2 and 40000 is error 6. File numbers go from 1 to 512.

| While the program runs | Error |
|---|---|
| The file does not exist | 53 |
| The folder of the path does not exist | 76 |
| The path is empty or names a folder | 75 |
| The number is already open (looked at before the path) | 55 |
| `Open` on a number below 1 or above 512 (looked at before the path) | 52 |
| `Line Input`, `EOF` or `LOF` on a number that is not open, or that is no file number | 52 |
| `Line Input` when nothing is left to read | 62 |
| `Close` of a number below 0 or above 512 | 52 |

Not errors: `Close` of a number that is not open, `Close #0`, `Close` twice,
`Close` with nothing open, and the same file open on two numbers. Each number
reads from its own place. A refused `Open` leaves the number free, and a
refused `Line Input` leaves the variable and the place in the file as they
were.

As everywhere in UBE (`lang-doc/UBE-language.md`, "Silent errors"), a
statement that fails is skipped unless the procedure has `On Error GoTo`.

## Different from VB6

- **The bytes of a file are read as UTF-8.** VB6 reads them in the system
  code page. A line whose bytes are not UTF-8 is error 13, and the line can
  be asked for again. This stays until the roadmap item "VB6 strings".
- **`FreeFile(1)`**, which gives a number from 256, is refused (0/10/11): a
  library procedure cannot have an `Optional` parameter yet.
- **`FreeFile` gives up at 255** with error 67 (what VB6 does with 255
  numbers open was not probed). The numbers from 256 to 512 that
  `FreeFile(1)` would give can still be opened by writing them.
- **`Open` clauses other than `For Input`** are refused: another mode with
  8/3/55, and `Access`, `Lock`, `Shared` and `Len =` as an unexpected word
  (8/2/1) or a missing line end.
- **One file number used by two threads at once**: no number is lost and
  nothing crashes, but two threads that read lines from one number at the
  same time can get the same line or parts of lines. VB6 has no threads.

## How it is built

- **The library does the work.** `std-lib/src/portable/NumberedFiles.bas` has
  `OpenInput`, `CloseNumber`, `CloseAll`, `ReadLine`, `EOF`, `LOF` and
  `FreeFile` as ordinary UBE source. It keeps nothing between calls: which
  number names which file is kept by the runtime
  (`FilePrimitives.TryExchangeNumber`, `runtime/tests/file-numbers/README.md`),
  so every thread sees the same numbers. A line is read in blocks of 512
  bytes, and the file's position is then set to the end of the line.
- **A statement is a call.** `SourceParser.ParseFileStatement` turns each
  statement into an ordinary `CallNode`: `Open` into `OpenInput path, n`,
  each number of a `Close` into `CloseNumber n`, `Close` alone into
  `CloseAll`, and `Line Input` into `ReadLine n, variable`. The node's
  `Modifier` holds which procedure (`SourceParser.LibraryOpenInput` and its
  neighbours); the name node points at the statement's own first word.
  Converting the arguments, passing the variable by reference and reporting
  errors are what every call does.
- **The binder finds the procedure.** `ExpressionBinder.LookupName` sees the
  `Modifier` and asks `FindStatementProcedure`, which looks in the library
  module named `NumberedFiles` for the public `Sub` with the wanted name. The
  names are in `compiler/text/catalog.json`.
- **`EOF`, `LOF` and `FreeFile` need no compiler work.** A program can call a
  public procedure of UBECore by its name.
- **The `#` sign.** `SourceScanner` took a `#` only as a type character
  directly after a name. It now also takes one after a word with a space
  between and after a comma, which is where a file number stands. Anywhere
  else it is refused as before (a date literal).

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A mode other than `Input` (`For Output`) | 8/3/55 |
| No `For` (`Open "x" As #1`) | 8/2/1 |
| No `As` and number | 8/2/1 |
| No path | 8/3/11 |
| `Line Input` without `#` | 8/2/1 |
| `Line Input #1` without a variable | 8/2/1 |
| `Line Input` into something that is not a `String` variable (VB6: "Type mismatch") | 0/10/12 |
| A comma with no number after it in `Close` | 8/2/11 |
| A file statement outside a procedure | 8/3/37 |
| `FreeFile(1)` | 0/10/11 |

## Not checked

- Two threads using file numbers at the same time.
- A file larger than 2,147,483,647 bytes (it is refused with error 75).
- A failed read or close by the operating system (error 57).
- Paths with characters outside ASCII.

## Test

```powershell
powershell -NoProfile -File compiler/tests/numbered-files/check.ps1 -CompilerExe <UBE.exe>
```

It writes seven small files and builds three programs, unoptimized and
optimized, that must return 42 (each returns the number of its first failing
check otherwise). It then checks that eleven programs stop the build with the
expected reason and location and write no output file.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/numbered-files/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 56 assertions |
| `runtime/tests/file-numbers/check.ps1 -CompilerExe <UBE.exe>` | File numbers from 1 to 512 | Passed, 4 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 131 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

A first run failed four gates: the addition to `ExpressionBinder.LookupName`
made its unoptimized frame need a stack probe (`undefined symbol: __chkstk`).
Its IDE-context branch became `BindIDEContextName`, and the run above is the
one after that change.
