# What the compiler's own source may use

The compiler is written once, in the part of UBE that VB6 also understands.
VB6 builds it into the *seed*; the seed builds the compiler; the compiler
builds itself (`../project-docs/Roadmap.md`). The owner, 2026-12-08: "Can we
make one compiler that runs in VB6 and is UBE? That would be awesome,
absolutely." So the source must mean exactly the same in VB6 and in UBE.

Written 2026-12-08 (roadmap step 0). A gate that scans the compiler's source
for everything forbidden here comes with step 1.

## 1. The two parts

- **Shared source**: almost all of the compiler. Built by VB6 and by UBE
  alike. Everything below applies to it.
- **The host**: a few small modules that talk to the operating system (files,
  processes, the console, the clock). There are two hosts with the same
  public procedures: one for the VB6 build, one for the UBE build. They are
  separate because a VB6 address is 32 bits and a UBE address is 64 bits, so
  the same Windows call is declared differently. Shared source never names a
  Windows type, call or path rule, so a host for another operating system can
  be added later (root `CLAUDE.md`, "Build for OS independence").

## 2. Allowed in shared source

- Standard modules only (`.bas`). No classes until the compiler builds itself
  (the owner, 2026-12-08: "almost all of the compiler can be build in
  modules").
- `Long`, `Boolean`, `Byte`, `String`; `Integer` only for storage.
- `Type` records, `Enum`, `Const`.
- On `Long`: `+`, `-`, `*`, `\`, `Mod`, the comparisons, `And`, `Or`, `Xor`,
  `Not`. On `Boolean`: `And`, `Or`, `Not`, `=`, `<>`.
- Fixed and dynamic arrays of these, with `ReDim`, `ReDim Preserve`, `Erase`,
  `LBound`, `UBound`.
- `If`, `Select Case`, `For … Next`, `Do … Loop`, `While … Wend`, `With` on a
  record variable, `Exit For`, `Exit Do`, `Exit Sub`, `Exit Function`.
- `Sub`, `Function`, `ByVal`, `ByRef`, `Optional` with a default, `Private`,
  `Public`.
- For text: `&`, `=`, `<>`, `<`, `>`, `<=`, `>=` between strings (binary comparison),
  `Len`, `Mid$`, `Left$`, `Right$`, `InStr` (binary), `AscW`, `ChrW$`,
  `Space$`, `Mid$ =`.

## 3. Rules

1. **No 64-bit number type.** VB6 has no `LongLong` or `LongPtr`. Values that
   need 64 bits (constants, sizes, offsets, bounds) are held in a record of
   the compiler's own and worked out by one module of plain `Long`
   arithmetic, exact in both builds (built in roadmap step 1).
2. **`Long` arithmetic stays inside the `Long` range**, for every
   intermediate result too (`a * b \ c` included), and `Integer` and `Byte`
   are never used in arithmetic. VB6 gives error 6 where UBE would not
   (language definition, section 3.6), so a result that could leave the range
   would mean different things in the two builds. In VB6 a plain number is an
   `Integer` (`300 * 200` overflows), so a number in arithmetic is written
   with the `&` suffix (`300& * 200&`), and every `Const` has a type
   (`Const Limit As Long = 1000`).
3. **`And` and `Or` work out both sides**, in both builds. `i <= UBound(a) And
   a(i) > 0` reads `a(i)` even when `i` is too large; test in two steps.
4. **No error handling** (`On Error`, `Err`, `Resume`, `WasError`). VB6 stops
   on an error; UBE goes on silently. A failure that can be expected is tested
   for first, or reported by a host procedure that returns `False`. Any
   run-time error in shared source is a compiler bug, which the host reports
   as an internal compiler error.
5. **One call per statement that changes what the statement also reads**
   (`x = a + F()` where `F` changes `a` is forbidden). VB6's order of work
   differs between its builds; UBE's is left to right.
6. **Large text is built in a buffer**, not with `&` in a loop, which is very
   slow in VB6.
7. **Nothing depends on the machine.** No regional settings (`CStr`, `Str`,
   `Val`, `Format`, `CLng` of text, text comparison), no time or date in the
   output, no sizes taken from the program the compiler runs in. The seed is a
   32-bit program that writes 64-bit programs.
8. **Ready for many threads.** Work is split into numbered items; each item
   writes only its own results, which are merged in a fixed order. The
   compiler starts with one thread and gets more when the language has threads
   (roadmap, later steps); the output never depends on how many run.
9. **Source text** is ASCII only, with CRLF line ends. Other characters are
   written with `ChrW$`.

## 4. Not allowed in shared source

`LongLong`, `LongPtr`, `&&`; `Single`, `Double`, `Currency`, `Decimal`,
`Date`, `Variant`, `Object`; every floating-point form (`/`, `^`, a number
with a point or an exponent, `CDbl`, `CSng`, `Int`, `Fix`, `Sqr`, `Rnd`,
`Val`); classes, `New`, `Set`, `Is Nothing`, `Collection`, events,
`Implements`; `For Each`; `GoSub`, `GoTo`, `On … GoTo`, line numbers,
`Static`, `As New`, `ParamArray`; VB6's file statements, `Shell`, `Command$`,
`App`, `DoEvents`, `Debug.Print`, `Declare` (only the host declares);
`LenB`, `VarPtr`, `StrPtr`, `ObjPtr` (only the host uses them); `Split`,
`Join`, `Replace`, `LCase$`, `UCase$`, `Hex$`, `CStr`, `Str$`, `Format$`;
every UBE addition (`CallNew`, `SyncLock`, `Intrinsic`, `Asm`, native types,
`Exit Loop`, `WasError`); `Option Compare Text`, `Option Base`, fixed-length
`String * n`; `ReDim` or `Erase` of an array inside a `With` on one of its
elements (error 10 in VB6). The seed is made with VB6's run-time checks on
(no "Remove integer overflow checks" or other advanced optimisation), so a
bug in it is an internal error, not wrong output.

A word on this list may be allowed later, when the library has it and the
roadmap step that builds it is finished. The list only changes with a line in
`../project-docs/Roadmap.md`.

## 5. What the host gives shared source

Each procedure returns `True` when it worked, or `False` with a message.

| Procedure | Does |
|---|---|
| `Arguments` | the command line, split into words |
| `ReadAllBytes`, `WriteNewFile`, `ReplaceFile` | read a whole file, write a file |
| `FileExists`, `FolderExists`, `CreateFolder`, `FullPath`, `ExecutablePath`, `DeleteFile` | files and folders |
| `RunTool` | run a program (`clang`, `lld-link`, a test program) with a time limit, and give its exit code and output |
| `EnvironmentValue` | read an environment variable |
| `WriteOut`, `WriteError` | write to the console |
| `DecodeCodePage` | turn bytes in a Windows code page into text (UTF-8 is decoded by shared source itself) |
| `Milliseconds` | milliseconds since the compiler started, as a `Long`, for `/timings` |
| `EndProcess` | end the compiler with an exit code (VB6 starts only in `Sub Main`, so the seed has no other way to give one) |

Byte arrays and word lists are handed back as dynamic arrays with an explicit
count, the same in both hosts.

On Windows both hosts use only the Unicode calls, so paths with any
characters work: `GetCommandLineW`, `lstrlenW`, `RtlMoveMemory`,
`CreateFileW`, `GetFileSizeEx`, `ReadFile`, `WriteFile`, `CloseHandle`,
`GetLastError`, `FormatMessageW`, `GetFileAttributesW`, `CreateDirectoryW`,
`GetFullPathNameW`, `GetModuleFileNameW`, `DeleteFileW`, `MoveFileExW`,
`CreateProcessW`, `CreatePipe`, `PeekNamedPipe` (output is read while the
tool runs, so a tool with much output never blocks), `WaitForSingleObject`,
`GetExitCodeProcess`, `TerminateProcess`, `GetEnvironmentVariableW`,
`GetStdHandle`, `GetFileType` (a console or a redirected file),
`WriteConsoleW`, `MultiByteToWideChar`, `GetTickCount64`, `ExitProcess`. A host may use VB6's or UBE's error handling
inside itself; it never lets an error reach shared source.
