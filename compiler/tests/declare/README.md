# Declare: procedures of a library

`Declare` works as in Visual Basic 6 (`lang-doc/UBE-language.md`, section 2)
for numbers, text, a `Type`, `As Any` and `ByVal` at the call site. Added to
the compiler on 2026-12-01 in three steps: numbers, then `String` arguments,
then `Type` arguments. The seed does not have `Declare`, so the compiler's own
source must not use it.

## What is accepted

```vb
Private Declare Function GetTickCount Lib "kernel32" () As Long
Public Declare Function Product Lib "kernel32" Alias "MulDiv" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long
Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (D As Any, S As Any, ByVal N As LongLong)
Private Declare Function sqrt Lib "msvcrt" (ByVal X As Double) As Double
Private Declare Function lstrlenA Lib "kernel32" (ByVal Text As String) As Long
Private Declare Function CharUpperA Lib "user32" (ByVal Text As String) As LongLong
Private Declare Function SetRect Lib "user32" (Target As Rect, ByVal L As Long, ByVal T As Long, ByVal R As Long, ByVal B As Long) As Long
Private Declare Sub GetSystemTime Lib "kernel32" (Now As SystemTime)
```

```vb
X = Product(6, 7, 1)
CopyMemory L, Q, 4                 ' the addresses of L and Q
CopyMemory ByVal P, Q, 8           ' the value of P is the address
Call CopyMemory(ByVal P + 8, (77), 4)
N = lstrlenA("seven")              ' 5
Address = CharUpperA(S)            ' S is now in capitals
CopyMemory L, ByVal S, 4           ' the bytes of the text of S
SetRect R, 1, 2, 30, 40            ' R.Left is 1, R.Bottom is 40
GetSystemTime Now                  ' Now.Year, Now.Month, ...
```

- `Public`, `Private`, or neither (public) in a standard module; `Private` in
  a class.
- Parameters and results of the types `Byte`, `Boolean`, `Integer`, `Long`,
  `LongLong`, `Single` and `Double`; parameters `ByVal` or `ByRef`.
- `As Any` for a `ByRef` parameter. A variable is passed by its address, any
  other value as a copy.
- `ByVal` before an argument, where the parameter of the library procedure is
  `ByRef` (`As Any` or a type): the value is passed where the address would be.
- A `ByVal … As String` parameter. The library gets the address of the text
  as bytes in the code page of the system that end with zero. When the
  argument is a variable (also an element, a field or a `ByRef` parameter),
  what the library wrote comes back into it after the call, and the text keeps
  its length. Any other value is passed as a copy; a number is converted to
  text.
- `ByVal text` for a parameter that is `As Any`: the text is passed in the
  same way.
- A `ByRef` parameter that is a `Type` whose values are all numbers
  (`Byte`, `Boolean`, `Integer`, `Long`, `LongLong`, `Single`, `Double`, or
  another such `Type`). The library gets the address of the values laid out
  as it expects them (see below), and what it wrote is in the variable after
  the call. The argument may be a variable, an element of an array, a field
  or a `ByRef` parameter.
- `Alias` for the name the procedure has in the library.
- A `Function` of a library called as a statement.

An address is a 64-bit number; hold it in a `LongLong`.

## How a `Type` is laid out for a library

As 64-bit Windows and 64-bit Visual Basic for Applications lay out a
structure: each value takes the bytes of its type (`Byte` 1, `Integer` and
`Boolean` 2, `Long` and `Single` 4, `LongLong` and `Double` 8) and starts at a
multiple of that number; a `Type` inside a `Type` starts at a multiple of its
widest value; the whole is rounded up to a multiple of its widest value. The
bytes between two values are zero when the library is called.

```vb
Private Type SystemInfo        ' 48 bytes
    Architecture As Integer    ' byte 0
    Reserved As Integer        ' byte 2
    PageSize As Long           ' byte 4
    Minimum As LongLong        ' byte 8
    ...
End Type
```

## Behaviour, checked against VB6

Observed in VB6 itself (probe programs built with `VB6.EXE /make` on
2026-12-01); the compiler does the same:

| Question | VB6 and UBE |
|---|---|
| When is the library loaded | At the first call of a procedure of it |
| The library is not found | Error 53 at the call |
| The procedure is not in the library | Error 453 at the call |
| `X = F()` where the call fails | `X` keeps its value |
| A library procedure that is never called | Is never looked for |
| `ByVal` before an argument of an ordinary procedure | Refused |
| `ByVal` before an argument for a typed `ByRef` parameter of a `Declare` | Accepted; the value is passed as the address |
| `ByVal` inside `Call F(ByVal x, y)` | Accepted |
| `As Any` in an ordinary procedure, as a result or for a variable | Refused |
| A `Declare` without `Public` or `Private` | Public in a module; refused in a class, as `Public` is |
| A `Declare` inside a procedure | Refused |
| A `Declare` without `Lib`; `Declare Sub … As Long` | Refused |
| The name of a `Declare` used twice, or also by a `Sub` | Refused |
| Too few arguments; a `Sub` used as a value | Refused, as for any procedure |
| An argument of another number type for a `ByVal` parameter | Converted |
| A variable of another type for a typed `ByRef` parameter | Refused |
| A value that is not a variable for a `ByRef` parameter | A copy is passed |
| A `String` variable for a `ByVal … As String` parameter | The text is converted to the code page of the system, and copied back after the call (`CharUpperA S` changes `S`) |
| A text of 8 characters into which the library writes fewer | Stays 8 characters long |
| `ByVal S` where the parameter is `As Any` | The text is passed |
| Library name | With or without `.dll`, in any case |

## Where the compiler differs from VB6

- The program is a 64-bit program. It loads 64-bit libraries, an address is
  64 bits wide (VB6: 32), and a library procedure that exists only in 32-bit
  Windows is not found (error 453).
- A `ByRef … As String` parameter and a `String` result are refused (0/8/93).
  VB6 passes and returns its own kind of text there (a `BSTR`), which only a
  library written for VB6 understands.
- A `String` variable for an `As Any` parameter without `ByVal` is refused
  (0/8/93), for the same reason.
- `ByVal` before an element of an array or a field, for an `As Any`
  parameter, is refused when it is text (0/8/93); assign it to a variable
  first. For a `ByVal … As String` parameter an element or a field is
  accepted.
- A letter that the code page of the system does not have reaches the library
  as `?`, as in VB6. Text is UTF-8 here and UTF-16 in VB6; both are converted.
- A text of more than 134,217,727 bytes cannot be passed (error 7).
- A `Type` is laid out for the library as 64-bit programs expect it. VB6 is a
  32-bit program and never puts a value at more than a multiple of four
  bytes, so a `Double` after a `Long` lies four bytes later here than in VB6,
  which is where a 64-bit library looks for it.
- The library works on a copy of the `Type` that is made for the call and
  copied back after it; in VB6 it works on the variable itself. A library
  that keeps the address and uses it after the call returns (as an
  `OVERLAPPED` structure is used) does not work yet.
- A `Type` that holds text, an object, a `Variant` or an array cannot be
  handed over (0/8/93). VB6 accepts text and arrays of a fixed size there;
  the language does not have those two inside a `Type` yet.
- The `Type`s of one `Declare` together may take at most 2,048 bytes as the
  library lays them out (0/8/93 otherwise). One `Type` takes at most 1,024,
  because a `Type` holds at most 128 values.
- A `Type` variable for an `As Any` parameter is refused (0/8/93): declare
  the parameter with the `Type`. `Len` and `LenB` do not exist yet either,
  so the size of a structure must be written as a number.
- A `ByVal` parameter that is a `Type` is refused (0/8/93); VB6 refuses it
  too, for every procedure.
- An element of an array passed by its address is the address of one
  eight-byte cell; the elements of an array of `Long` are not packed four
  bytes apart as a library expects. Use an array of `LongLong` as a buffer
  until arrays are packed.
- Array, object and `Variant` parameters and `ByVal … As Any` are refused
  (0/8/93); VB6 accepts them.
- `Optional` in a `Declare` is refused (8/3/54); VB6 accepts it.
- A `Declare Function` without a type returns a `Variant`, as in VB6, and
  that is refused as any `Variant` result of a library procedure is (0/8/93;
  it was 8/2/8 before 2026-12-04, when a `Function` without a type was
  refused).
- A procedure given by its number (`Alias "#3"`) and a name with other than
  plain characters are refused (0/8/94).
- A `Declare` may follow a procedure in the module; VB6 refuses that. The
  compiler does not check the order of declarations and procedures anywhere.
- A `Boolean` result is `True` when the 32-bit result is not zero. VB6 looks
  at 16 bits and keeps the number as it is.
- `Err.LastDllError`, `AddressOf`, `VarPtr` and `StrPtr` do not exist yet. The
  first two are rows of their own in the language definition.
- `LongPtr` is not a type yet (`lang-doc/UBE-language.md` lists it); use
  `LongLong`.
- A library procedure cannot be started as a thread with `CallNew` (0/3/17).

## How it is built

- `SourceParser.ParseDeclare` keeps a `Declare` as a `SubNode` or
  `FunctionNode` whose value is `LibraryProcedure` and whose body is empty.
  Its first two children are `LibraryNode`s: the library text, then the name
  of the procedure in the library (the `Alias` text or the declared name).
  `As Any` is read only for a parameter of a `Declare`.
- `SourceParser.ParsePassedValue` keeps `ByVal value` as a `UnaryNode` whose
  operator is `ByVal`.
- The procedure is declared and called as any other, so callers, visibility
  and name lookup are unchanged. `ExpressionBinder.CheckLibraryProcedure`
  checks the types and keeps the two names; `BindLibraryArgument` binds an
  argument written with `ByVal` (argument mode 4: the value is passed where
  the address would be) or one for `As Any`.
- `NativeIntrinsics.TryEmitLibraries` writes, for each library procedure that
  is reached, a place for its entry point, its two names, and a procedure
  `@ube.proc.N` with the ordinary parameters. That procedure asks the runtime
  for the entry point and passes each value in the Windows x64 convention.
- The runtime function `@ube.target.library.entry`
  (`bootstrap/src/NativeProcessRuntime.bas`, `NativeLibraryEntry`) loads the
  library with `LoadLibraryW` at the first call, finds the procedure with
  `GetProcAddress`, keeps the address in the caller's place and sets error 53
  or 453. Two threads may both load; they find the same address.
- After the call, `NativeExpressions.RestoreLibraryArguments` brings each
  variable that was passed by its address back to the width of its type: the
  library writes four bytes of a `Long`, which is kept in 64 bits with its
  sign carried upward.
- Text: `BindLibraryArgument` binds the argument as the address of its
  `String`, the variable's own (argument mode 2) or a copy's (mode 3). Just
  before the call, `NativeExpressions.PassLibraryText` asks the runtime
  (`@ube.target.library.text`) for the bytes and passes their address
  instead; after the call `RestoreLibraryArguments` hands them back
  (`@ube.target.library.text.back`), which stores a new text in the variable
  and releases the bytes. The generated procedure takes a `ByVal String`
  parameter as an address. The bytes of one call are linked, so that a
  failure while the next is made releases those before it; nothing else can
  fail between making them and the call.
- The two runtime functions are `ManagedLibraryTextIR` in
  `runtime/bootstrap/NativeManagedRuntime.bas`. They convert UTF-8 to UTF-16
  to the code page and back with `MultiByteToWideChar` and
  `WideCharToMultiByte`, which were imported already.
- A `Type`: the caller passes the address of its cells, as to any procedure.
  The generated procedure (`NativeIntrinsics.EmitLibraryRecords`) makes room
  in its own frame for the record as the library lays it out, copies each
  value there before the call and back to its cell after it, at the width of
  its type. `ManagedLayouts.TryLibraryPlace` and `LibraryRecordBytes` give
  the place of each value; `ExpressionBinder.CheckLibraryProcedure` admits
  the parameter. The room is in the frame, so nothing is allocated and
  nothing can fail; the limit of 2,048 bytes keeps that frame below the size
  that needs a stack probe.
- `NativeExpressions.WriteCall` writes the call instruction and is a
  procedure of its own on purpose: with it inline, `EmitCall` grew past the
  frame size that needs a stack probe, and the compiler's own source no
  longer linked unoptimized (`undefined symbol: __chkstk`).

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `Declare` without `Lib "text"`, or `Alias` without a text | 8/2/52 |
| `Declare` without `Sub` or `Function` | 8/2/53 |
| `Optional` in a `Declare` | 8/3/54 |
| `As Any` anywhere but a parameter of a `Declare`; `Declare` inside a procedure | 8/3/4 |
| A `Declare` in a class that is not `Private` | 8/3/42 |
| `ByVal` before an argument where it is not allowed | 0/3/32 |
| A parameter, result or argument of a type that cannot be handed to a library yet | 0/8/93 |
| A library or procedure name that is empty, has other than plain characters, or is a number (`"#3"`) | 0/8/94 |
| A `Declare` named `Main` as the start of the program | 0/3/6 |
| A library procedure started with `CallNew` | 0/3/17 |
| A `Private` library procedure of another module | 0/2/12 |

At run time: error 53 when the library is not found, error 453 when the
procedure is not in it, error 7 when there is no memory for the bytes of a
text.

## Test

```powershell
powershell -NoProfile -File compiler/tests/declare/check.ps1 -CompilerExe <UBE.exe>
```

It builds six programs of a class and two modules, unoptimized and
optimized, and requires each to return 42 (each returns the number of its
first failing check otherwise). They call procedures of Windows (`kernel32`,
`user32`) and of its C library (`msvcrt`). The program for text also makes
20,000 calls in a loop. Letters outside ASCII are checked only where the code
page of the system is 1252 or UTF-8. The program for `Type` arguments calls
`SetRect`, `UnionRect`, `GetSystemTime`, `GetSystemInfo` and others, checks
the place of each value by copying one `Type` over another of a different
shape, and passes two `Type`s of 128 values. It then checks that 45 programs
stop the build with the expected reason and location and write no output
file.

## Record

Step 1 (numbers, `As Any` and `ByVal` at the call site), verified on
2026-12-01 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/declare/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 156 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 125 passed, 26 skipped, 4 failed |

Three of the failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

The fourth, `compiler/tests/ide-context/loading-check.ps1`, fails now and
then and does not come from `Declare`: run again on the same compiler it
passed twice and failed once, and with the sources and compiler of the commit
before this work it failed one run of five in the same way. It is listed in
`compiler/Roadmap.md`.

Step 2 (`String` arguments), verified on 2026-12-01 with a compiler built
from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/declare/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 168 assertions |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 126 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work.

A first run of every gate had two more failures,
`compiler/tests/emission-cancellation/check.ps1` and
`compiler/tests/request-cancellation/check.ps1`: the compiler's own source
did not link unoptimized, because `NativeExpressions.EmitCall` had grown past
the frame size that needs a stack probe. `WriteCall` was split from it and
everything above was run again.

Step 3 (`Type` arguments), verified on 2026-12-01 with a compiler built
from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed; the two self-builds differ only in the COFF time stamp |
| `compiler/tests/declare/check.ps1 -CompilerExe <UBE.exe>` | This feature | Passed, 204 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still links unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 126 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work:
`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1` and
`runtime/tests/managed-text/support-install-check.ps1`.
