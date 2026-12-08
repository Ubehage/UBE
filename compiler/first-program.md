# The first program runs (roadmap step 1)

The record of `../project-docs/Roadmap.md`, step 1: what it built, the
decisions made in it, and the evidence that it is done. Started and finished
2026-12-08 (the owner: "Yes, please set a goal to complete step 1").

### What step 1 builds

- **The seed.** `../bootstrap/UBE-Bootstrap.vbp` lists the shared compiler
  modules (`src/`) and the VB6 host (`../bootstrap/host/`). It is a console
  program (`[VBCompiler] LinkSwitches=/SUBSYSTEM:CONSOLE`), made on the build
  machine with VB6's run-time checks on.
- **The compiler, for the language of step 1**: a project of several standard
  modules; `Byte`, `Integer`, `Long`, `LongLong`, `LongPtr`, `Boolean`;
  module and local variables (`Dim`, `Private`, `Public`, the `%` `&` `&&`
  suffixes); number literals (decimal, `&H`, `&O`, suffixes); `+ - * \ Mod`,
  unary `-`, comparisons, `And Or Xor Not Eqv Imp`; assignment; `If` (block
  and one-line), `For … Next` with `Step`, `Do … Loop` with `While`/`Until`
  at either end, `While … Wend`; `Exit For`, `Exit Do`, `Exit Sub`,
  `Exit Function`, `Exit Loop`; `Sub` and `Function` with `ByVal`, `ByRef`;
  calls with and without `Call`; `Declare` with these types.
  Everything else gets a clear "not supported yet" message, never a crash.
- **The library's first module**: `../std-lib/UBECore.UBE` and
  `../std-lib/src/win-lib/ProcessLife.bas` with `ProcessEnd`, which ends the
  process (Windows `ExitProcess`).
- **The test setup** (below), and the gate for `../lang-doc/compiler-source.md`.

### Decisions

1. **Project files** (`.UBE`) use VB6's `.vbp` form: `Type=Exe` or
   `Type=Library`, `Name=`, `Module=Name; path`. A module's name is its
   `Attribute VB_Name`. The library is `std-lib\UBECore.UBE`, found by looking
   upward from the compiler's folder (or `/root <folder>`); every program
   gets it.
2. **Arithmetic** follows language definition 3.6: whole numbers are worked
   out in 64 bits and checked when stored. `And`, `Or`, `Xor`, `Not`, `Eqv`,
   `Imp` keep VB6's kinds (`Not` of a `Byte` is a `Byte`), because they cannot
   overflow. Division by zero and a 64-bit overflow make the statement fail.
   (128-bit continuation comes in step 3, with errors.)
3. **A failed statement** is abandoned and the next one runs (definition
   3.4, rule 2). In step 1 a procedure cannot fail as a whole (nothing calls
   `Err.Raise` yet), so a call never fails its caller's statement. A `For`
   counter whose step overflows ends the loop.
4. **A decimal number too large for a `Long`** is a `LongLong` (VB6 makes it
   a `Double`; UBE has a kind that holds it exactly: definition 3.6,
   "default to that").
5. **The start.** The compiler writes one small entry procedure that calls
   `Main` and then the library's `ProcessEnd` with `Main`'s result (0 for
   `Sub Main`). Linked with `/ENTRY`, `/NODEFAULTLIB`,
   `/SUBSYSTEM:CONSOLE`, `/Brepro` (repeatable output).
6. **`Declare`** is bound when the program loads, through import libraries
   that `llvm-dlltool` makes from the `Declare` lines (no Windows SDK). VB6
   binds at the first call and reports errors 48/53/453; that comes in step
   3, when errors exist (added to the roadmap).
7. **LLVM**: one `.ll` text file per module, compiled by `clang -c`, linked
   by `lld-link`. LLVM 23 is required. Step 1's programs have only small
   scalar locals, so LLVM never calls `memcpy`, `memset` or `__chkstk`; the
   link uses `/NODEFAULTLIB`, so if it ever did, the build fails with a clear
   link error instead of a broken program. Serving those calls moves to step
   2, the first step with arrays and records (changed in the roadmap).
8. **64-bit values in the compiler's own source** (compiler-source rule 1):
   module `WholeNumber` with the record `Whole` of four 16-bit pieces held in
   `Long`s, exact in VB6 and UBE alike. Step 1 needs: from text (decimal,
   hex, octal), to text, negate, add, subtract, multiply, compare, range
   checks.
10. **Number literals.** A decimal number is an `Integer` up to 32767, a
    `Long` up to 2147483647, otherwise a `LongLong` (decision 4); beyond that
    it is an error. A hex or octal number is a bit pattern whose kind is set
    by its value: up to `&HFFFF` an `Integer` (`&HFFFF` is -1, `&H8000` is
    -32768), up to `&HFFFFFFFF` a `Long` (`&HFFFFFFFF` is -1), up to 64 bits
    a `LongLong` (`&HFFFFFFFFFFFFFFFF` is -1). The suffix `%`, `&` or `&&`
    sets the kind; the value must fit it (`&H8000&` is 32768). `!`, `#`, `@`
    and `$` give "not supported yet".
11. **Kinds of results.** Arithmetic is worked out in 64 bits, but a result
    keeps VB6's kind (`Byte + Byte` is a `Byte`) for what follows. `Not` of a
    `Byte` is 255 minus it; for the signed kinds `Not`, `And`, `Or`, `Xor`
    give the same value at any width. A result outside its kind is carried as
    a `LongLong`. `Boolean` with a number gives the number's kind (`True` is
    -1); `-b` of a `Byte` is an `Integer`; comparisons give `True` (-1) or
    `False` (0). `\` of the smallest `LongLong` by -1 is an overflow (the
    statement fails); `Mod` of it by -1 is 0. Neither reaches the
    processor's division, which would trap.
12. **Calls, as VB6.** An argument in parentheses (`F (x)`), a constant or an
    expression passed `ByRef` goes through a copy. A variable of another
    type passed `ByRef` is the error "ByRef argument type mismatch". Inside
    `F`, the bare name `F` is its return value and `F(…)` a call.
13. **Statements, as VB6.** In `If c Then a: b Else d` the `Then` part is
    `a: b`; an `Else` belongs to the nearest `If`. After a `For` loop ends
    normally, the counter holds the first value past the end; a counter
    changed inside the loop changes the loop. When the step overflows the
    counter, the counter keeps its last value and the loop ends.
14. **Names.** The compiler's own names in the LLVM text contain a `.`, which
    no UBE name can, so they never clash with a program's names
    (definition 3.10). A program's names are `Module.Name`, the library's
    `lib.Module.Name` (so a program module may share a library module's
    name), and the entry procedure is `ube.program.start`. `Lib "kernel32"` means `kernel32.dll`; `Alias` gives
    the name in the DLL; an ordinal (`Alias "#12"`) is "not supported yet".
    Import libraries are made in the build folder.
9. **Messages**: `file(line,column): error UBEnnnn: text`, VB6's wording
   where VB6 has one. Exit codes: 0 built, 1 errors in the program, 2 the
   build could not run, 3 internal compiler error.

### Tests

- `tests/programs/<name>/`: a test program (`.UBE`, `.vbp`, `.bas`) and
  `expected.txt`. Every program prints its results through the test module
  `TestOutput`: `Sub Show(ByVal Value As Long)` writes the number and a line
  end, one byte at a time through `WriteFile` with a `ByRef Long` as the
  buffer. It has a VB6 version (`tests/support/TestOutput.vb6.bas`, handles
  as `Long`) and a UBE version (`tests/support/TestOutput.bas`, handles as
  `LongPtr`, plus `ShowLongLong`). It is test equipment, not the library's
  printing (step 2). Test programs never depend on the order of work, which
  differs between VB6's builds. `expected.txt` is recorded by building and
  running the program with VB6 on the build machine; a program that uses UBE's
  differences (64-bit arithmetic, `LongLong`, `Exit Loop`) has a hand-written
  `expected.txt` and says why in a comment.
- `tests/run-tests.ps1` compiles every test program with the seed on the
  owner's PC (hidden), runs it, and compares its output. Also: programs with
  errors must give the expected messages; the seed must never end with an
  internal error on them.
- `tests/source-rules.ps1` scans `src/` for what `compiler-source.md`
  forbids.
- `tests/support/` holds the scripts for the build machine.

### Done when

The seed builds on the build machine; every test program gives the expected
output; the source-rules gate passes; the commands and counts are recorded
here.

### Evidence (2026-12-08): done

- The design note was checked by an independent agent before the code; an
  independent desk review of the code before the first VB6 build found no
  compile errors and seven defects, all fixed before the build.
- **The seed builds.** `powershell -File
  compiler\tests\support\vb6-machine.ps1 -Seed` on "UBE Build W11": VB6
  `/make` succeeded at the first attempt; the seed was copied to
  `../bootstrap/bin/UBE-Bootstrap.exe`.
- **Expected output recorded with VB6.** `vb6-machine.ps1 -Record
  first,arithmetic,control,procedures`: each built and ran with VB6, exit code
  0; 3, 49, 27 and 19 lines written to `expected.txt`. `silent` and
  `exitcode` use what VB6 lacks (64-bit arithmetic, `LongLong`, `Exit Loop`,
  `Function Main`), so their expected output is written by hand.
- **All tests pass.** `powershell -File compiler\tests\run-tests.ps1`: the
  seed builds each program on the owner's PC (hidden), the program runs and
  its output and exit code are compared: `arithmetic`, `control`,
  `exitcode`, `first`, `procedures`, `silent` ok; `errors/names` gives
  exactly its 18 expected messages with exit code 1. "7 passed, 0 failed
  (2.9 s)". No internal compiler error.
- **The source-rules gate is clean.** `powershell -File
  compiler\tests\source-rules.ps1`: "source rules: clean".

Notes for later steps:
- The build machine is reached with `VBoxManage guestcontrol ... --username
  Ubehage` and no `--password` at all (the account has none; Windows
  PowerShell 5.1 drops an empty `''` argument, which made the next word the
  password). The first word after `--` is the program's own name.
- The seed is a 32-bit program: it finds 64-bit LLVM through
  `ProgramW6432`.
