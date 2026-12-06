# VB6 measurements: run-time errors, the stack, and numbered files

> **The earlier compiler is removed.** "UBE today" and "what UBE does today" below describe the earlier compiler, removed in commit 76066fc on 2026-12-06; its paths (`compiler/src/`, `compiler/tests/`, `compiler/RECORDS.md`, `bootstrap/`, `runtime/`, `std-lib/src/`) name files in the Git tag `old-compiler-final`. The VB6 results stand; they become probes of the VB6 comparison suite (`../../project-docs/Target-Design.md` 9.2, step S1).

Measured on 2026-12-05 with real VB6 (`VB6.EXE /make`), in native code and in
P-code. Each section gives what VB6 does, what UBE does today, and what UBE
must do. The finding IDs (P1, R1, ...) come from the hunt of 2026-12-05.

The probe folders were under `%TEMP%\verify-r-items\`. They will not last.
Everything needed is written here.

How the UBE side was measured: the compiler in
`%TEMP%\ube fail wording 021419\compiler\UBE.exe`. Some probes were built
with `Optimization = "2"`, because at level 0 a procedure with a frame over
4 KB does not link (`undefined symbol: __chkstk`, see section 1.4).

The rules that bound the fixes are in `../../lang-doc/language-spec.md`:
silent errors (3.4), 64-bit arithmetic (3.11), order of evaluation (3.13).
Where this file says "rule 1", VB6's behaviour applies because no owner rule
says otherwise.

## 1. Recursion and GoSub depth (P1, R1)

### 1.1 What VB6 does

VB6 has no limit on the number of calls. Only the stack limits recursion. A
VB6 executable reserves 1 MiB of stack (PE header: SizeOfStackReserve
1,048,576, SizeOfStackCommit 4,096). When the stack runs out, VB6 raises
error 28, "Out of stack space".

Probe (`rec1`): four recursive functions with frames of different sizes. A
handler in the calling `Sub` catches error 28 and writes the deepest level.

```vb
Private Type Big1K
    A(127) As Double
End Type
Private Type Big8K
    A(1023) As Double
End Type

Function D0(ByVal N As Long) As Long          ' no locals
    If N > MaxDepth Then MaxDepth = N
    D0 = D0(N + 1) + 1
End Function
' D1: 5 Double and 5 Variant locals.
' D2: one local Big1K.  D3: one local Big8K.

Sub Try(ByVal Which As Long)
    MaxDepth = 0
    On Error GoTo H
    ' call D0, D1, D2 or D3 with 1
    Exit Sub
H:
    Out "D" & Which & " depth=" & MaxDepth & " err=" & Err.Number & " " & Err.Description
End Sub
' Main: Try 0, Try 1, Try 2, Try 3, Try 0 again, then writes "after all: still running".
```

Deepest level reached before error 28:

| Procedure | Frame | Native | P-code |
|---|---|---|---|
| D0 | no locals | 129,419 | 6,635 |
| D1 | 5 Double + 5 Variant | 4,462 | 3,001 |
| D2 | 1 KB Type | 996 | 857 |
| D3 | 8 KB Type | 126 | 120 |

Native output, exactly:

```
D0 depth=129419 err=28 Out of stack space
D1 depth=4462 err=28 Out of stack space
D2 depth=996 err=28 Out of stack space
D3 depth=126 err=28 Out of stack space
D0 depth=129419 err=28 Out of stack space
after all: still running
```

The program survives error 28. The handler catches it. The same recursion
runs again with the same result, and the program goes on.

A handler in every frame (`rec3`): `D0` has `On Error GoTo H`; the handler
sets `D0 = -1`. The deepest frame (14,380) catches the error, returns -1, and
every caller finishes its statements normally:

```
R=14378 max=14380 firstTrapAt=14380 traps=1 statementsAfter=14379 Err=0
```

No handler anywhere (`rec2`, native and P-code): the program ends at once.
The statements after the call do not run. The exit code is 0. (On this
machine no message box could be seen for any unhandled VB6 error; normally
VB6 shows "Run-time error" and then ends.)

GoSub (`gs1`): a label that does `GoSub` to itself, with a handler in `Main`.

```vb
Down:
    N = N + 1
    GoSub Down
    Return
```

| Build | Levels | Error |
|---|---|---|
| Native | 124,469,611 | 7, "Out of memory" (return addresses are kept on the heap) |
| P-code | 252,187 | 28, "Out of stack space" |

### 1.2 What UBE does today

Each thread may have 256 calls active, `Main` included. Call 257 is not made:
it is error 28, and the caller's statement is abandoned (section 3.4).

- `compiler/llvm/templates.json`, `ProcedureDepth` and
  `ManagedProcedureDepth`: `icmp ult i64 %depth.initial, 256`.
- Emitted by `compiler/src/NativeFrames.bas` (about line 476).
- Written as a rule in `lang-doc/error-handling.md` ("Out of stack space",
  line 101) and in `bootstrap/LOWERING.md` ("Limits").

Probe (`urec1`), the same `D0`, with `After = After + 1` after the call:

```
D0 R=254 max=255 after=255 err=28
D1 R=0 max=255 after=255 err=28
```

GoSub (`ugs1`): 126 levels, then error 28. The frame holds a fixed table of
return places (`NativePlanning.ReturnSiteFrameCells`;
`NativeControl.TryEmitSubroutine`).

### 1.3 What UBE must do

Rule 1: error 28 only when the stack really runs out, not at a fixed count.
Section 3.4 still applies: error 28 is silent, the failed call gives no
value, and the caller's statement is abandoned. GoSub needs no fixed limit
either.

The documents that state 256 as a rule (`error-handling.md`, `LOWERING.md`)
must change with the fix.

### 1.4 How UBE can find real stack exhaustion (proposal, not built)

The stack sizes today:

- Main thread: the linker gets `/stack:8388608` (8 MiB), in
  `bootstrap/src/NativeBackend.bas` line 534 and in `CompilerText`
  (`ToolArgumentExecutableOptions`).
- Worker threads: `runtime/bootstrap/NativeThreadRuntime.bas` line 23 calls
  `CreateThread(null, 8388608, ..., 65536, null)`. 65536 is
  `STACK_SIZE_PARAM_IS_A_RESERVATION`: 8 MiB reserved, pages committed when
  first touched, through the guard page.

Proposal:

1. When a thread starts (the `Entry` template and the worker thunk), read the
   low end of its stack reservation with `GetCurrentThreadStackLimits`
   (kernel32). Keep it in the thread context.
2. At procedure entry, where `ProcedureDepth` is now, compare the stack
   pointer (`llvm.frameaddress(0)` or `llvm.read_register` "rsp") with that
   low end plus a safety margin. The margin must hold the guard pages and any
   library or runtime code that does not check, for example 64 to 256 KiB.
3. Below the limit: store 28 and leave through the existing `depth.refused`
   path. The cost is one load and one compare, about the same as the counter
   today.
4. A frame larger than one page (4 KB) must touch its pages in order, or it
   jumps over the guard page and the program crashes with an access
   violation instead of error 28. So the missing stack probe must be
   supplied: define `__chkstk` in the runtime, or give procedures the LLVM
   attribute `"probe-stack"="inline-asm"`. This is the open item in
   `../Roadmap.md` ("A procedure whose frame is larger than a page ...").
   The probe in this file hit it: an ordinary test procedure did not link at
   level 0.

With 8 MiB and frames of 100 to 300 bytes, UBE would allow tens of thousands
of calls, more than VB6 with its 1 MiB.

## 2. A program that ends with a file open (R2)

### 2.1 What VB6 does

Probe (`r2`, native):

```vb
Sub Main()
    Open App.Path & "\result.txt" For Output As #1
    Print #1, "written, never closed"
    Open App.Path & "\b.dat" For Binary As #2
    Put #2, , 258
End Sub
```

VB6 closes both files when the program ends. `result.txt` holds
`written, never closed`. `b.dat` holds `02 01`. The exit code is 0.

### 2.2 What UBE does today

```vb
Function Main() As Long
    Open "result.txt" For Output As #1
    Print #1, "written, never closed"
    Main = 5
End Function
```

The text is in the file, but the exit code is **1**, not 5. With `Close #1`
before `Main = 5` the exit code is 5.

Cause: `compiler/llvm/templates.json`, `Entry`:
`%final.status = select i1 %clean, i32 %exit.status, i32 1`.
`%clean` is false because `@ube.context.dispose` (in `ContextPrefix`) returns
false when `ube.resource.empty` is false (`%files.live`). It then also skips
`ube.resource.release`.

### 2.3 What UBE must do

Rule 1: close every open file when the program ends, then return `Main`'s
result as the exit code.

## 3. Put and Get of a Variant (R4)

### 3.1 What VB6 does

Probe (`r4`): every value goes into one `Variant v` and is written with
`Put #1, , v` to a Binary file. Then each is read back with `Get #1, , w`
into an Empty `Variant w`.

```vb
v = 5: Put #1, , v
v = "ab": Put #1, , v
v = 1.5: Put #1, , v
v = 70000: Put #1, , v
v = Empty: Put #1, , v
v = Null: Put #1, , v
v = True: Put #1, , v
v = CByte(7): Put #1, , v
v = CSng(2.5): Put #1, , v
v = CCur(1): Put #1, , v
v = CDate(1): Put #1, , v
' Random file, Len = 20:
v = "cd": Put #2, 1, v
v = 5: Put #2, 2, v
```

VB6 writes a 2-byte tag (the `VarType`) and then the value. Text has a 2-byte
length after the tag. Empty and Null are the tag alone.

| Value | Bytes VB6 writes |
|---|---|
| 5 (Integer) | `02 00 05 00` |
| "ab" | `08 00 02 00 61 62` |
| 1.5 (Double) | `05 00 00 00 00 00 00 00 F8 3F` |
| 70000 (Long) | `03 00 70 11 01 00` |
| Empty | `00 00` |
| Null | `01 00` |
| True | `0B 00 FF FF` |
| CByte(7) | `11 00 07` |
| CSng(2.5) | `04 00 00 00 20 40` |
| CCur(1) | `06 00 10 27 00 00 00 00 00 00` |
| CDate(1) | `07 00 00 00 00 00 00 00 F0 3F` |

The whole Binary file:

```
02 00 05 00 08 00 02 00 61 62 05 00 00 00 00 00
00 00 f8 3f 03 00 70 11 01 00 00 00 01 00 0b 00
ff ff 11 00 07 04 00 00 00 20 40 06 00 10 27 00
00 00 00 00 00 07 00 00 00 00 00 00 00 f0 3f
```

The Random file (Len = 20). Record 1 is padded with zeros to 20 bytes:

```
08 00 02 00 63 64 00 00 00 00 00 00 00 00 00 00
00 00 00 00 02 00 05 00
```

`Get` into an Empty Variant reads the tag and gives back the same kind:

```
 1  2 [ 5 ]
 2  8 [ab]
 3  5 [ 1,5 ]
 4  3 [ 70000 ]
 5  0 []
 6  1 [Null]
 7  11 [True]
 8  17 [ 7 ]
 9  4 [ 2,5 ]
 10  6 [ 1 ]
 11  7 [31-12-1899 ]
rec1 8 [cd]
rec2 2 [ 5 ]
```

(The second column is `VarType`. The comma in 1,5 is the regional setting of
the test machine.) Native and P-code wrote the same bytes and read the same
values.

### 3.2 What UBE does today

The first seven values of the same probe (`ur4`) give:

```
Binary: 05 00 61 62 00 00 00 00 00 00 f8 3f 70 11 01 00 ff ff
Random: 02 00 63 64 00 ... (record 2 at byte 21:) 05 00
```

- No tag is written, and Binary text has no length.
- Empty and Null write nothing.
- In a Random file, text has a length but no tag.
- `Get` into an Empty Variant reads nothing and gives `VarType` 0 every
  time, because the kind of the target (Empty) has no size (error 13 in
  `SizeOfKind`).

Source: `std-lib/src/portable/NumberedFiles.bas`, `PutValue` (about line
1028) and `GetValue` (about line 1125). Both work from the Variant's current
kind.

### 3.3 What UBE must do

Rule 1: write and read exactly the bytes in the table above. `Put` of a
`Variant` writes the tag first; `Get` into a `Variant` reads the tag and
takes that kind.

Not in the findings: UBE writes text in UTF-8 (`Text.ToUtf8`). VB6 writes
text in the Windows code page (one byte per character). No owner rule covers
this, so rule 1 says the code page. This affects every text that `Put`,
`Print #` and `Write #` write, not only Variants.

## 4. Input # (R5, and the hex part of R10)

### 4.1 What VB6 does

Probe (`r5`): each case writes a small file with `Put` of a text, opens it
For Input, and reads two values with `Input #2`. Before the read, `a` and `b`
hold -7 (numbers) or "?" (text). `e` is `Err.Number` after the read (the case
runs under `On Error Resume Next`). LF, CR and TAB below are the bytes 10, 13
and 9. Every file ends with CR LF.

Numbers into `Long`:

| Case | File | VB6 result |
|---|---|---|
| num-lf | `12` LF `34` | a=12; b: error 62 |
| num-cr | `12` CR `34` | a=12, b=34 |
| num-lf-lf | `12` LF LF `34` | a=12; b: error 62 |
| num-tab | `12` TAB `34` | a=12, b=34 |
| num-sp | `12 34` | a=12, b=34 |
| num-lead-tab | TAB TAB `12,34` | a=12, b=34 |

A lone LF does **not** end a number field. In num-lf the field runs to CR
LF: VB6 takes 12 and uses up the rest of the line, so the next `Input` is
past the end (62).

Text into `String`:

| Case | File | VB6 a | VB6 b |
|---|---|---|---|
| str-lf | `ab` LF `cd` | `ab` LF `cd` | error 62 |
| str-lead-tab | TAB TAB `abc,de` | `abc` | `de` |
| str-lead-sp | two spaces, `abc,de` | `abc` | `de` |
| str-lead-tabsp | TAB space TAB `abc,de` | `abc` | `de` |
| str-trail-tab | `abc` TAB `,de` | `abc` TAB | `de` |
| str-q-tab | TAB `"ab"` TAB `,de` | `ab` | `de` |
| str-lf-lead | LF `abc,de` | LF `abc` | `de` |

Before a text field VB6 skips spaces and TABs. A TAB after the text is kept.
A quoted field after a TAB is unquoted. A lone LF is part of the text.

Into a `Variant`:

| Case | File | VB6 a | VB6 b |
|---|---|---|---|
| var-lf | `12` LF `34` | 12, VarType 2 | error 62, Empty |
| var-lead-tab | TAB `abc,12` | `abc`, VarType 8 | 12, VarType 2 |

A numeric field read into a `Variant` becomes a number (here an `Integer`).

Hex and octal:

| Case | File | Target | VB6 a | VB6 b |
|---|---|---|---|---|
| hex-long | `&HFFFF,&HFFFFFFFF` | Long | -1 | -1 |
| hex-int | `&HFFFF,&H7FFF` | Integer | -1 | 32767 |
| hex-var | `&HFFFF,&HFFFFFFFF` | Variant | -1, VarType 2 | -1, VarType 2 |
| oct-long | `&O177777,&H8000` | Long | -1 | -32768 |

Four hex digits are an `Integer` (`&HFFFF` = -1, `&H8000` = -32768), as in
source code. Native and P-code gave the same output in every case.

### 4.2 What UBE does today

The same cases (`ur5`):

| Case | UBE a | UBE b |
|---|---|---|
| num-lf | 12 | **34** |
| num-lf-lf | 12 | **0, no error** |
| str-lead-tab | **TAB TAB `abc`** | `de` |
| str-lead-tabsp | **TAB space TAB `abc`** | `de` |
| str-q-tab | **TAB `"ab"` TAB** | `de` |
| var-lf | **`12` LF `34`, VarType 8** | error 62 |
| var-lead-tab | **TAB `abc`, VarType 8** | **`12`, VarType 8** |
| hex-long | **65535** | **error 6** |
| hex-int | **error 6** | 32767 |
| hex-var | **`&HFFFF`, VarType 8** | **`&HFFFFFFFF`, VarType 8** |
| oct-long | **65535** | **32768** |

The other cases match VB6. Source: `NumberedFiles.ReadField` (about line
628) and the conversion of the field.

### 4.3 What UBE must do

Rule 1: the VB6 results in 4.1. Under section 3.11, a hex field too large for
the target still fails at the assignment with error 6, as in VB6.

Not in the findings: the Variant kinds, the quoted field after a TAB, the
empty field after two LFs, `&HFFFFFFFF`, `&H8000` and `&O177777`.

## 5. EOF of a file open for writing (R6)

### 5.1 What VB6 does

Probe (`r6`), under `On Error Resume Next`, with `Err.Clear` before each
`EOF`:

```
output empty: eof True err 0
output after print: eof True err 0
append: eof True err 0
binary at 1: eof False err 0
input at 1: eof False err 0
if eof output: then
  err 0
```

Native and P-code agree.

### 5.2 What UBE does today

```
output empty: eof True err 5
output after print: eof True err 5
append: eof True err 5
binary at 1: eof False err 0
input at 1: eof False err 0
if eof output: then
  err 5
```

`EOF` gives the right answer but leaves `Err` = 5.
`NumberedFiles.EOF` (about line 210) tries to read one byte. On a file open
for writing, the `FilePrimitives.TryRead` intrinsic fails with
`InvalidToken`, and the code then returns True (line 227). But the failed
intrinsic has already set `Err` to 5.

### 5.3 What UBE must do

Rule 1: True with `Err` unchanged. `EOF` must not try to read from a file
open for Output or Append.

## 6. The file number is worked out once (R7)

### 6.1 What VB6 does

Probe (`r7`). `NumF()` adds "N" to a trace and returns 2. `V(x)` adds x.

```vb
Print #NumF(), V(1); V(2); V(3)
Print #NumF(), V(1), V(2)
Write #NumF(), V(1), V(2), V(3)
Print #NumF(),
Input #NumF(), a, b, c
Put #NumF(), V(1), V(5)
Get #NumF(), V(1), a
```

| Statement | Native | P-code |
|---|---|---|
| Print with `;` | calls 1, N123 | calls 1, N123 |
| Print with `,` | calls 1, N12 | calls 1, N12 |
| Write | calls 1, N123 | calls 1, N123 |
| Print with nothing | calls 1, N | calls 1, N |
| Input | calls 1, N | calls 1, N |
| Put | calls 1, **5N1** | calls 1, **N15** |
| Get | calls 1, N1 | calls 1, N1 |

In every statement the file number is worked out once. For `Put`, native
code works out the value first. P-code works from left to right.

### 6.2 What UBE does today

| Statement | UBE |
|---|---|
| Print with `;` | calls **4**, N1N2N3N |
| Print with `,` | calls **4**, N1NN2N |
| Write | calls **6**, N1NN2NN3N |
| Print with nothing | calls 1, N |
| Input | calls **3**, NNN |
| Put | calls 1, N15 |
| Get | calls 1, N1 |

The parser makes one library call for each part and parses the file number
again for each (`SourceParser.ParsePrint` about line 1591-1594, and
`ParseInput` about line 1504). `Get` and `Put` are
right. Targets of `Get` and `Input` that are themselves expressions were not
tested.

### 6.3 What UBE must do

Section 3.13: each part once, from left to right. The file number is worked
out once, first. `Put` keeps UBE's order (file number, place, value), as in
P-code. VB6 native's order is not followed (3.13).

## 7. The numbers Err.Raise accepts (R8)

### 7.1 What VB6 does

Probe (`r8`):

```vb
Sub T(ByVal N As Long)
    On Error Resume Next
    Err.Clear
    Err.Raise N
    Print #F, N & " -> " & Err.Number & " [" & Err.Description & "]"
End Sub
' TV is the same with ByVal N As Variant.
```

Output, the same in native code and P-code:

```
0 -> 5 [Invalid procedure call or argument]
1 -> 1 [Application-defined or object-defined error]
-1 -> -1 [Automation error]
5 -> 5 [Invalid procedure call or argument]
32767 -> 32767 [Application-defined or object-defined error]
32768 -> 32768 [Application-defined or object-defined error]
65535 -> 65535 [Application-defined or object-defined error]
65536 -> 5 [Invalid procedure call or argument]
70000 -> 5 [Invalid procedure call or argument]
-2 -> -2 [Automation error]
-32768 -> -32768 [Automation error]
-32769 -> -32769 [Automation error]
-65535 -> -65535 [Automation error]
-65536 -> -65536 [Automation error]
2147483647 -> 5 [Invalid procedure call or argument]
-2147483648 -> -2147483648 [Automation error]
-2147221504 -> -2147221504 [Automation error]
-2147220991 -> -2147220991 [Automation error]
-2147483647 -> -2147483647 [Automation error]
-1073741824 -> -1073741824 [Automation error]
2147418112 -> 5 [Invalid procedure call or argument]
V 1,6 -> 2 [Application-defined or object-defined error]
V 0,4 -> 5 [Invalid procedure call or argument]
V 7 -> 7 [Out of memory]
V 2147483648 -> 6 [Overflow]
V -2147483649 -> 6 [Overflow]
V  -> 5 [Invalid procedure call or argument]
```

The rule:

- The number is turned into a `Long` first, rounded as VB6 rounds (1.6 gives
  2; 0.4 gives 0). Text is converted ("7" gives 7). A value outside a `Long`
  is error 6.
- **1 to 65535**: raised as given.
- **Any negative number** (-1 down to -2147483648): raised as given.
- **0, and 65536 to 2147483647**: error 5 instead.
- Empty is error 5.

### 7.2 What UBE does today

Probe (`ur8`), `Err.Raise N` in a `Sub`, `Err.Number` read in the caller:

```
0 -> 0
1 -> 1
-1 -> -1
65535 -> 65535
65536 -> 65536
70000 -> 70000
2147483647 -> 2147483647
-2147483648 -> -2147483648
```

Every number is kept. `compiler/src/NativeExpressions.bas`, `EmitCall`, Role
2 (about line 568): it stores the argument (`StoreErrorValue`) with no check.

### 7.3 What UBE must do

Rule 1: the rule in 7.1. A number that VB6 refuses records error 5 (or 6)
instead. `Err.Raise` still leaves the procedure (section 3.4, rule 4).

## 8. Opening, Seek and Random record length (R10)

The hex part of R10 is in section 4.

### 8.1 What VB6 does

Probe (`r10`), under `On Error Resume Next`, with `Err.Clear` before each
step. `h.txt` holds `hello world` CR LF (13 bytes) before the Append test.

```
binary then input: err 55
binary then binary: err 0
input then binary: err 55
input then input: err 0
output then input: err 55
append: seek 1 loc 0 lof 13 err 0
append+6: seek 7 loc 0 lof 19 err 0
output: seek 1 loc 0 lof 0
output+6: seek 7 loc 0 lof 6 err 0
random len -1: err 0
put: err 0 lof 4 seek 2
random len 0: err 5
random len 32768: err 6
random len 32767: err 0
```

- "binary then input": `Open "bin.dat" For Binary As #2`, then
  `Open "bin.dat" For Input As #3`. The other lines are named the same way.
  A file open for Binary or Output cannot also be opened For Input (55), and
  a file open For Input cannot also be opened For Binary (55). Two Binary
  opens, or two Input opens, are allowed.
- After `Open ... For Append`, `Seek` is 1, although the file has 13 bytes.
  After `Print #2, "more"` (6 bytes) it is 7. `LOF` is 13 and then 19. So
  `Seek` on an Append file counts from where the file was opened.
- `Len = -1` on a Random file is accepted. A `Put` of a `Long` to record 1
  makes the file 4 bytes long, and `Seek` is then 2. `Len = 0` is error 5.
  `Len = 32768` is error 6 (it does not fit an `Integer`). 32767 is accepted.

Native and P-code gave the same output.

### 8.2 What UBE does today

Probe (`ur10`). `Len = 32768` was written as a variable, because UBE refuses
the written number at build time (finding E1).

```
binary then input: err 0
binary then binary: err 0
input then binary: err 0
input then input: err 0
output then input: err 55
append: seek 14 loc 0 lof 13 err 0
append+6: seek 20 loc 0 lof 19 err 0
output: seek 1 loc 0 lof 0
output+6: seek 7 loc 0 lof 6 err 0
random len -1: err 5
random len 0: err 5
random len 32768: err 6
random len 32767: err 0
```

The "put:" line is missing: the `Open` failed, so `LOF(2)` failed and the
whole `Out` statement was abandoned (section 3.4).

Different from VB6: "binary then input", "input then binary", the two Append
`Seek` values, and `Len = -1`. Source: `NumberedFiles.OpenOn` (about line 96),
`SeekPosition` (about line 1234). `compiler/tests/numbered-files/README.md`
lists these as "Different from VB6" without an owner decision.

### 8.3 What UBE must do

Rule 1: the VB6 output in 8.1, line for line. `Len = -1` must be accepted;
what record length it gives was not measured beyond the 4-byte `Put` above.

## 9. A failure while an error handler runs (R12)

### 9.1 What VB6 does

Probe (`r12`, `r12b`). `Boom N` is a `Sub` that does `Err.Raise N`. `Outer`
has `On Error GoTo OH` and calls one case.

```vb
Sub C1()
    On Error GoTo H
    Trace = Trace & "a"
    Boom 1001
    Trace = Trace & "b"
    Exit Sub
H:
    Trace = Trace & "H" & Err.Number
    Boom 1002
    Trace = Trace & "c" & Err.Number
End Sub
' C3: the handler first does On Error Resume Next, then Boom 1002.
' C4: the handler first does On Error GoTo H2, then Boom 1002.
' C8: the handler first does On Error GoTo 0, then Boom 1002.
' C5: the handler does On Error GoTo -1, then On Error GoTo H2, then Boom 1002.
' C6: the handler does On Error GoTo -1, then On Error Resume Next, then Boom 1002.
' C9: no failure in the handler; it ends with Resume Next. Boom 1001 and
'     Boom 1003 are both in the body.
```

Output, the same in native code and P-code:

```
C1: aH1001|outer-handler err=1002
C3: H1001|outer-handler err=1002
C4: H1001|outer-handler err=1002
C8: H1001|outer-handler err=1002
C9: H1001n0H1003m0|outer-next err=0
RN C1: aH1001|outerRN-next err=1002
C5: H1001e0H2:1002|main-next err=0
C6: H1001c1002|main-next err=1002
```

What this shows:

- While a handler runs, a failure leaves the procedure at once. The rest of
  the handler does not run. The error goes to the caller: the caller's
  handler gets 1002 (C1).
- `On Error Resume Next`, `On Error GoTo H2` and `On Error GoTo 0` written
  inside the running handler change nothing. The failure still goes to the
  caller (C3, C4, C8). H2 is not used.
- A caller with `On Error Resume Next` continues with its next statement,
  with `Err` = 1002 ("RN C1").
- Only `On Error GoTo -1` ends the running handler. After it, `On Error GoTo
  H2` catches the next failure (C5), and `On Error Resume Next` continues
  past it (C6).
- `Resume Next` also ends the handler. The next failure enters the handler
  again (C9).
- With no handler anywhere above, the program ends. The statements after the
  call do not run, and the exit code is 0 (C7 in `r12b`).

### 9.2 What UBE does today

The same cases C1, C3, C4 and C8 (`ur12`):

```
C1: aH1001c1002|outer-next err=1002
C3: H1001c1002|outer-next err=1002
C4: H1001c1002|outer-next err=1002
C8: H1001c1002|outer-next err=1002
```

The failed statement in the handler is abandoned and the handler goes on
with its next statement. The procedure returns normally, and the caller's
handler is not entered. `On Error GoTo H2` in the handler is not used either.
`On Error GoTo -1` and `Resume` are not in the compiler yet.

### 9.3 What UBE must do

The owner decided this on 2026-12-05 (`language-spec.md`, section 3.4, "A
failure while an error handler runs"): the handler continues with its next
statement. UBE does not follow VB6 here. An error is passed to the caller
only by `Err.Raise`. UBE's present behaviour for C1, C3 and C8 is therefore
right.

Still to decide when `On Error` inside a handler is built: in C4, should a
failure after `On Error GoTo H2` inside a running handler jump to H2? VB6
does not jump to H2, because it passes the failure to the caller. Today UBE
ignores H2 and continues in the handler.

## 10. Other things found on the way

- `Err` on leaving a procedure (not in the findings): in C5 VB6 showed
  `Err` = 0 in the caller after a procedure ended inside its `H2` handler. In
  C6 it showed `Err` = 1002 after `On Error Resume Next` reached `End Sub`.
  UBE does not clear `Err` on leaving a procedure (`language-spec.md`,
  section 8), so this is not to be copied. It is noted only for the record.
- `__chkstk`: an ordinary test procedure (`ur10`, `Run`) did not link at
  optimization level 0. See section 1.4.
