# UBE target design

**Status: design. Nothing in this document is built yet.** Third revision,
2026-12-06. It describes UBE as it should be: the minimal compiler, the
standard library that defines almost everything else, the build chain, the
tests, the speed targets and the order in which it is built.

How to read it:

- `lang-doc/language-spec.md` is the language definition and wins over this
  document. Where this document needs a VB6 fact, it cites a measurement
  (`compiler/vb6-measurements/` or Appendix A).
- Existing code and earlier decisions carry no weight here (owner,
  2026-12-05: "for this job you can entirely ignore the rule about not
  touching existing work"). The earlier compiler (removed in commit 76066fc, kept under the Git tag `old-compiler-final`) was read only to learn what went
  wrong (Appendix B).
- **Measured** means run with real VB6 or the pinned LLVM on the owner's
  machine; every measurement is in Appendix A with its label. **Estimate**
  means not measured. **Decided** means a technical choice made here on its
  merits. Where the owner decided something, his words and the date are in `language-spec.md`.
- Section 13 holds the only questions for the owner. Section 12 lists what
  must be measured before the part that depends on it is built.

Contents:

1. What UBE is built to do
2. The core and the library
3. Extensible native types
4. Inline assembly
5. The build chain, as a person experiences it
6. The compiler
7. Values and the runtime support
8. The library and the operating-system layer
9. Testing, including the VB6 comparison suite
10. Performance targets
11. The order in which it is built
12. To be measured before it is built
13. Questions for the owner
- Appendix A: measurements
- Appendix B: what the earlier compiler taught

---

## 1. What UBE is built to do

### 1.1 Requirements

UBE compiles VB6 source to fast, native, 64-bit programs. A valid VB6 source
file is a valid UBE source file and means the same, except where
`language-spec.md` says otherwise. The compiler is written in UBE and builds
itself. From the owner, the spec and the root `CLAUDE.md`:

1. VB6's meaning, measured with real VB6, plus the owner's additions:
   self-referencing types, `CallNew` and `SyncLock`, what the compiler needs
   (`LongLong`, `LongPtr`, `Intrinsic`), silent errors and `WasError`,
   extensible native types, inline assembly, `Exit Loop`, 64-bit whole-number
   arithmetic, `LongLong` bounds and "a program's own names win".
2. **A minimal compiler.** The owner, 2026-12-05: "imagine this compiler as
   being a C-compiler: It is architecturally minimal, and almost everything
   the language supports is in modules written in its own language." The
   compiler knows only the core (spec 3.5); `String`, `Variant`, arrays,
   object references, `Currency`, `Decimal` and `Date` are library code.
3. **Everything the compiler or the library uses is open to every program**
   (spec 3.3). Nothing is reserved for the library.
4. **No artificial limits** in compiled programs (spec 4): stack, strings,
   file positions, array dimensions and counts are limited only by the
   machine. Every bound is a `LongLong`; a length, position or count that
   VB6 gives as a `Long` is a `Long` when it fits and a `LongLong` otherwise
   (spec 4).
5. **Never crash.** Every failure in the compiler, the library and a
   generated program is a controlled error.
6. Native 64-bit code through LLVM, as fast as VB6 or faster;
   floating point is IEEE 754 with correct rounding (SSE2), not VB6's x87
   results (spec 4).
7. A multithreaded compiler whose self-build time is watched.
8. Source-level debugging from the start; later an IDE like VB6's.
9. Dependency-minimal: LLVM/Clang is the only prerequisite. No C runtime.
10. The owner's build vision: "anyone can load and compile the VB6-bootstrap
    in VB6, and then compile their way up to the final UBE compiler. Without
    having to run any scripts or assemble different modules together."

### 1.2 The design on one page

- **The core.** The compiler knows machine numbers, `Boolean`, `Enum`,
  records and inline fixed arrays, addresses, procedures and calls, control
  flow, the error machinery, atomic operations, inline assembly, and one
  mechanism by which a module defines a new native type (sections 2 to 4).
- **The library defines the rest** with that mechanism: `String`, `Variant`,
  arrays, object references, `Currency`, `Decimal`, `Date`, and all of VB6's
  functions and statements that are not control flow. The runtime support
  (allocator, reference counting, threads, process start) is library code in
  `std-lib\`, with its Windows parts in `std-lib\src\win-lib\`. The compiler
  holds no runtime code; it writes only glue made from declarations (type
  records, dispatch tables, one adapter per callback signature).
- **The chain.** The compiler's own source is valid VB6. VB6 builds it into
  the *seed*, a 32-bit copy of the real compiler. Run once, the seed builds
  generation 1, which builds generation 2, which builds generation 3; the
  seed checks that they are identical byte for byte. No script, nothing to
  assemble (section 5).
- **The compiler.** Thirteen passes, each run once: load, decode, `#If`, scan,
  parse, collect, declare, bind, whole-program facts, lower, emit LLVM text,
  Clang and lld-link. Parallel by file, procedure and module. A lowered
  control-flow form makes order of work, silent errors and cleanup explicit.
  CodeView and a PDB from the first build. Byte-identical output (section 6).
- **Values.** VB6's layouts where a program can see them, widened where spec 4
  removes a limit: UTF-16 `String` in the BSTR layout with a 64-bit length,
  16-byte `Variant` with VB6's tags, column-major arrays with 64-bit bounds
  and any number of dimensions, records in the x64 C layout. Objects are
  reference counted, so `Class_Terminate` runs at VB6's moment; cycles are
  found by a cycle collector. Errors travel as a bit in a register. A program
  that never starts a thread pays nothing for threads (section 7).
- **Tests.** The chain verifies itself; PowerShell gates test behaviour; the
  VB6 comparison suite runs each probe through VB6 and UBE and requires the
  same output except where the spec names a difference (section 9).

---

## 2. The core and the library

### 2.1 The test for the core

A thing is in the compiler only when one of these holds:

- **Machine.** It is one instruction or a short fixed sequence that LLVM must
  see as such to optimise: arithmetic, compares, loads, stores, atomics.
- **Flow.** It decides where execution goes or what happens on every path:
  control flow, calls, silent errors, cleanup, order of work.
- **Layout.** The compiler must know a size or an offset: records, inline
  arrays, the fields of a class.
- **Escape.** The library cannot express it in UBE without it: `Intrinsic`
  procedures, `Asm`, and the native-type mechanism itself.

Everything else is library code, written in UBE.

### 2.2 The core, item by item

| Item | Why it is core |
|---|---|
| `Byte`, `Integer`, `Long`, `LongLong`, `LongPtr` | Machine integers. 64-bit arithmetic with VB6's result kinds (spec 3.11) is a pattern of overflow intrinsics and range checks LLVM must see whole (6.8). Whole numbers of a native type with `Option Bits n` are core arithmetic on LLVM `iN` too (3.16). |
| `Single`, `Double` | Machine floating point, IEEE with correct rounding, with VB6's infinity/NaN errors after each operation (7.2). |
| `Boolean` (16 bits, `True` = -1) | Every condition ends in a branch on it. |
| `Enum` | Named whole numbers. |
| `Type` records | Field offsets, size, alignment (x64 C layout, 7.6); the compiler makes a record's copy and end routines from its fields' hooks. |
| Inline fixed arrays, `String * n` | Elements or characters stored in place with constant size; API structures and VB6 fixed fields need them. Indexing with error 9 is core. |
| Addresses | `LongPtr` is the address type; there is no typed pointer. `VarPtr`, `StrPtr`, `ObjPtr`, `AddressOf` give addresses; memory is read and written through intrinsics (2.5). |
| Procedures and calls | `Sub`, `Function`, `Property`, `ByRef`, `ByVal`, `Optional`, `ParamArray`, `Static`; the UBE calling convention with the hidden thread context and the failed bit (6.13); the stack check and error 28. |
| `Declare` | A call with the platform convention, lazy binding, and each argument's boundary hooks (3.9). |
| Control flow | `If`, `Select Case`, `For`, `For Each` (through hooks), `Do`, `While`, `GoTo`, `GoSub`, `On … GoTo`, every `Exit`, `Exit Loop`, `With`, `SyncLock` (through library procedures), `CallNew` (packs arguments, calls the library's thread start). |
| Errors | Failure edges, `On Error` (including `GoTo -1`), `Resume`, `Err.Raise`'s dispatch to the nearest active handler, `Erl`. Recording an error and `WasError`'s flag live in the thread context; the library's procedures read and write them. |
| Classes | Layout of fields after the object header, dispatch tables, the generated `Invoke`, destroy and trace routines. Counting, `New`, `Is` and `Class_Terminate` timing are library code. |
| `Intrinsic` procedures, `Asm`, native types | The escapes (2.5, 4, 3). |
| Constant folding | Folding uses the shared library sources `OperatorRules` and `SoftFloat` (6.9), so the knowledge stays in library source. |

### 2.3 What is library code

- `String`, `Variant` with `Decimal`, arrays, object references, `Currency`,
  `Date`: native types in `std-lib\src\portable\` (section 7 gives their
  behaviour).
- Every VB6 function and statement form that is not control flow: `Mid$`,
  `Mid$ =`, `LSet`, `Print #`, `Open`, conversions, formatting, `Err`,
  `Collection`, and the rest.
- The runtime support: allocator, reference-count slow paths, the release
  work list, the cycle collector, deferred freeing, polls and the stop
  handshake, thread start, `SyncLock`'s lock, process start and end, the
  callback entry duties, `memcpy` and its kin, `__chkstk`, `_fltused`. The
  OS-specific parts are in `std-lib\src\win-lib\` (later `lin-lib`,
  `mac-lib`); the few that cannot be plain UBE are written with `Asm` (4.2)
  in the same folder.

What the compiler still writes is **glue made from declarations**, never
runtime logic: a `TypeInfo` record per type (3.12), class dispatch tables and
`Invoke` routines, record copy and end routines (calls of the fields' hooks),
and for each signature used with `AddressOf` one small adapter that calls the
library's `CallbackEnter` and `CallbackLeave` (8.2).

### 2.4 How VB6 keywords find library types

VB6 names these types by keyword or suffix, so the compiler binds each
keyword directly to a library type. The binding goes to the standard
library's type itself, not through a lookup of its name, so a program's own
type or class named `Link` or `Array` (spec 3.14) never collides with it:

| Keyword | Library type | Used for |
|---|---|---|
| `String` | `String` | `As String`, `$`, `DefStr`, text literals, conversions of `String * n` |
| `Variant` | `Variant` | `As Variant`, undeclared types, `DefVar`, `ParamArray`, a missing `Optional`, late-bound arguments |
| `Object`, class names | `Object` (with the class as element) | `As Object`, `As Class1`, `Set`, `New`, `Nothing`, `Is`, `TypeOf`, member calls, `WithEvents` |
| `()` | `Array` (with the element) | dynamic and parameter arrays, `ReDim`, `Erase`, `For Each` over arrays |
| `Currency`, `@` | `Currency` | `As Currency`, `DefCur`, `1.5@` |
| `Date`, `#…#` | `Date` | `As Date`, `DefDate`, date literals |
| a self-referencing field | `Link` (with the record as element) | spec 3.1 |

The compiler also calls library procedures by fixed name, all in the module
`CompilerSupport` (`std-lib\src\portable\`, with OS parts forwarded to
`win-lib`). The complete list:

- errors: record an error in `Err` (`RecordError`), raise a run-time error
  found by a check (9, 6, 11, 91, 5, 13), check the number given to
  `Err.Raise` (RUNTIME-ERRORS-FILES.md 7), test and clear the release-failure
  bit (6.13);
- memory: allocate and free a block (locals and temporaries moved to the heap,
  `GoSub` stacks, `CallNew` cells); retiring is the allocator's own work in
  many-thread mode (7.10), never a call the compiler emits;
- threads: start a `CallNew` thread, `SyncLock` enter and leave, `EnterNative`
  and `LeaveNative` around a `Declare` call in many-thread mode, the
  stack-check slow path (stack growth, error 28, polls, pending Terminates),
  create an `As New` object in a shared place (7.7), lock and unlock a stripe
  for a large value in a shared place (3.3);
- callbacks: `CallbackEnter` and `CallbackLeave` (8.2);
- the thread context's layout: the record `ThreadContext` (7.1).

P6 finds each and checks its signature; a missing or wrong one is a clear
diagnostic ("the standard library lacks CompilerSupport.RecordError"), never
a crash or an LLVM error.

### 2.5 Everything is open to programs

The owner, 2026-12-06 (spec 3.3): "If the compiler needs it, then it needs to
be part of the language that is also available to the end user." So:

- Any program may define native types (section 3), with every hook, option,
  operator, conversion and element type the library uses.
- Any program may declare `Intrinsic` procedures (below) and write `Asm`
  (section 4).
- The module and procedure attributes the library uses (`UBE_RuntimeCore`,
  `UBE_Foreign`, `UBE_Export`, `UBE_BindAtLoad`, `UBE_QuiescentCalls`;
  sections 2.6, 7.9, 8.1) are accepted in every program, with the same
  checks.
- `CompilerSupport`, `TypeInfo` and the other support modules are ordinary
  `Public` library modules.

The only fixed points are the keyword bindings of 2.4: `String` means the
library's `String`, because that is what it means in VB6. A program's own
type has the same powers under its own name. Visibility inside the library is
VB6's: `Private` is the block or module, `Friend` is the project (the library
is its own project, `std-lib\UBECore.UBE`), `Public` is everyone.

**Intrinsic procedures.** A procedure declared with `Intrinsic` has no
statements; its `Attribute Name.UBE_Primitive = "Operation"` line names the
operation, and P7 binds it to what the compiler emits directly
(`lang-doc/language-details.md` section 4: the operation decides, not the
procedure's name). The library declares them in
`std-lib\src\portable\Machine.bas`; a program may declare its own, under any
name. The operations:

- Memory: `MemByte`, `MemInteger`, `MemLong`, `MemLongLong`, `MemLongPtr`,
  `MemSingle`, `MemDouble` (as `Property Get`/`Let` on an address),
  `MemCopy`, `MemMove`, `MemZero`, `MemEqual`.
- Atomics (sequentially consistent unless named): `AtomicLoad`,
  `AtomicStore`, `AtomicAdd`, `AtomicExchange`, `AtomicCompareExchange`,
  `AtomicCompareExchange16`, `AtomicOr`, `AtomicAnd`, `Fence`, `SpinPause`,
  and `LoadRelaxed` (LLVM `monotonic`, for the stack-limit and poll words).
- Whole numbers with no VB6 operator: `WrapAdd`, `WrapSub`, `WrapMul`,
  `MulOverflows`, `MulHigh`, `Div128`, `UnsignedLess`, `ShiftLeft`,
  `ShiftRight`.
- The thread and machine: `ThreadContext`, `StackPointer`,
  `EnterWithContext(Context, Address)` (calls a UBE procedure from a
  procedure that has no context, 2.6).
- Calls through the addresses in a `TypeInfo` record: `CallCopy`, `CallEnd`,
  `TryCall` (`False` when the routine failed; `Err` keeps its error),
  `PassFailure` (leave this procedure as failed without changing `Err`).

Three more compiler-supplied forms: `ByAddress(Address)` as a `ByRef`
argument passes that address as the argument's address (so library code can
treat "the `ObjectHeader` record at this address" with field syntax);
`TypeInfoOf(TypeName)` gives the address of a type's `TypeInfo`; and two
constants, `ManyThreads` (6.12) and `OptionCompare` (3.6). All are names a
program's own declarations hide (spec 3.14).

What intrinsics do with raw addresses is outside the never-crash guarantee,
as `CopyMemory` is in VB6.

### 2.6 Procedures outside the UBE convention

Some library code runs where no thread context exists yet, or is called by
fixed names that LLVM, lld-link or Windows choose. Two procedure attributes,
written as VB6 writes `Attribute` lines (hidden in the editor), serve it and
are open to every program:

- `Attribute P.UBE_Export = "name"`: the procedure gets this linker name. The
  same attribute on a module-level variable or `Public Const` exports it as a
  data symbol (`_fltused`). An exported procedure reachable from the
  program can be called on any thread, so it puts the program in many-thread
  mode, as `AddressOf` and `EnterWithContext` do (6.12 says which uses
  count). A module that exports a name LLVM itself may
  call (`memcpy`, `memset`,
  `memmove`, `memcmp`, `__chkstk`) is compiled to a plain object, never to
  LTO bitcode, and with `"no-builtins"`, so LLVM can neither drop it nor turn
  its loops back into calls of itself.
- `Attribute P.UBE_Foreign = True`: the procedure has the platform calling
  convention, no hidden context and no failed bit. It cannot fail. The
  compiler checks that it uses only core kinds, records of them, intrinsics,
  `Asm`, `Declare` procedures marked `UBE_BindAtLoad` (8.4), and other foreign
  procedures; it reaches UBE code only through `EnterWithContext`. These are
  the runtime support's needs: without a context there is no `Err`, no
  allocator heap and no stack limit.

The process entry (`UbeStart`), the thread entry, `CallbackEnter` and
`CallbackLeave` are foreign procedures in `std-lib\src\win-lib\` (8.2). A
procedure written entirely in assembly is an `Asm Sub` (4.2).

---

## 3. Extensible native types

Spec 3.5: a programmer defines a native type, "what it looks like in memory,
and what happens when a value of it is created, read, written and destroyed",
"as a block inside the module" (owner, 2026-12-06). The library defines VB6's
types with the same means. The syntax is decided: Claude proposed it, and the
owner accepted it on 2026-12-06 ("I accept your recommendation, yet I think
you should see how I have tried to imagine it"; his sketch is in spec 3.5).
Three things are taken from his sketch: `Option Bits n` (his `Bits`),
`Option Size n` (his `Size`), and the hooks `Value_Read` and `Value_Write`
(his `OnRead` and `OnWrite`), beside `Value_Terminate` (his `OnDestroy`)
(3.2, 3.3, 3.16). His `OnCreate` is not adopted: a new value is always all
zero bits (3.2 rule 6), which keeps `Dim`, `ReDim` and `New` a plain memory
clear that can never fail.

### 3.1 What is taken from other languages

| Language | How a type defines its life | What UBE takes |
|---|---|---|
| C++ | constructors, copy, destructor, operator and conversion overloading, many rules | named hooks for copy and end; operators; not the rules |
| Rust | `Drop`, `Clone`; moves are always a copy of bytes | **a move is a copy of the bytes**, so returns, temporaries and `ReDim Preserve` call no hook |
| Swift | `String` and `Array` are library structs over compiler builtins | the shape: the library defines the basic types |
| Nim | hooks `=copy`, `=destroy` called at fixed places | **named hooks at fixed places** |

UBE writes the hooks the way VB6 writes event procedures (`Class_Initialize`):
`Value_Copy`, `Value_Terminate`.

### 3.2 The block

```vb
' Any module: a .bas, .cls or .frm.
Public Native Type Money
    Private Cents As LongLong       ' fields: the value's memory

    Public Convert FromWhole(ByVal Value As LongLong) As Money
        FromWhole.Cents = Value * 100           ' overflow is error 6, as any arithmetic
    End Convert

    Public Convert ToText(ByRef Value As Money) As String
        Dim Units As LongLong
        Units = Abs(Value.Cents)
        ToText = CStr(Units \ 100) & "." & Right$("0" & CStr(Units Mod 100), 2)
        If Value.Cents < 0 Then ToText = "-" & ToText
    End Convert

    Public Operator + Add(ByVal A As Money, ByVal B As Money) As Money
        Add.Cents = A.Cents + B.Cents
    End Operator
End Type
```

```vb
Dim Price As Money, Total As Money
Price = 12                 ' Convert FromWhole: 12.00
Total = Price + Price      ' Operator +
Debug.Print Total          ' Convert ToText: 24.00
```

Rules:

1. **Header.** `[Public | Private] Native Type Name` … `End Type`, at module
   level, where VB6 allows a `Type`.
2. **Fields** are declared as in a `Type`, with `Private` (the default:
   visible to the block's own procedures, for every value of the type, as
   `A.Cents` above) or `Public` (reachable as `p.X` from outside, as a
   record field). Fields may be core kinds, records, inline arrays or other
   native types.
3. **Procedures inside the block**: `Sub`, `Function`, `Property`, and two new
   kinds, `Operator` and `Convert`, each with its `End` line and `Exit`
   (`Exit Operator`, `Exit Convert`). `Sub`, `Function` and `Property` have a
   hidden `Me`, the value they work on, passed `ByRef`; an unqualified field
   name means `Me`'s field. `Operator` and `Convert` have no `Me`; their
   parameters and result say everything, and the result is assigned to the
   procedure's name. A `Public` procedure is a member callable as `p.Name`;
   `Private` ones serve the block; `Friend` ones the project.
4. **Options**, as the first lines of the block:
   - `Option Set`: values are assigned with `Set`, and `Nothing` is the zero
     value (object references, links).
   - `Option Element`: the type takes an element type where it is used
     (3.8).
   - `Option Align 16`: values are aligned to 16 bytes (`Variant`, for the
     16-byte atomic store).
   - `Option Bits n`: the value is a signed whole number of exactly n bits
     and the block has no fields (3.16).
   - `Option Size n`: the value is exactly n bytes of storage, never more or
     less, reached by the block's own code through `VarPtr(Me)` and the
     memory intrinsics; the block has no fields and no `Option Bits` (3.16).
5. **Default member**: `Attribute Item.VB_UserMemId = 0` makes a member the
   default, as in a VB6 class; `x(3)` and `x(3) = 5` then call it.
6. **A new value is all zero bits**, always, and zero is the empty value.
   There is no initialise hook. Every VB6 type already works this way (a null
   `String`, `Empty`, `Nothing`, no array, 0), so `Dim`, `ReDim` and `New` are
   one memory clear, a declaration never fails, and ending a value that was
   never filled is safe. A type that wants a different empty value chooses a
   representation where zero means it.

### 3.3 The hooks

A hook is a procedure with a fixed name inside the block. The compiler calls
it at a fixed place (3.4). Every hook is optional.

| Hook | Called when | Without it |
|---|---|---|
| `Value_Copy(ByRef Source As T)` | a value must be duplicated: `a = b`, a `ByVal` argument that is not borrowed, copying a record, array or `Variant` that holds one. `Me` is new (all zero). | the bytes are copied |
| `Value_Terminate()` (the owner's `OnDestroy`) | a value ends: its scope ends, a new value replaced it, `Erase`, a temporary ends. Must not fail. | nothing |
| `Value_Read() As T` (the owner's `OnRead`) | a value is read from a variable, field or element; the result is the value read (3.16) | the bytes are read |
| `Value_Write(ByVal NewValue As T)` (the owner's `OnWrite`) | instead of the plain store into a variable, field or element; it alone writes; an error it raises makes the statement fail, which is UBE's form of "Returns False on failed write" (3.16) | the plain store |
| `Value_Lock()`, `Value_Unlock()` | around `For Each`, `With` on an element, an element passed `ByRef`. `Value_Unlock` must not fail. | nothing |
| `Value_Target(ByVal ForWrite As Boolean) As LongPtr` | before a member is reached through the value (`o.Ping`, `Head.Next.Value`): the address of what the value refers to | the type has no members to reach through it |
| `Value_New(ByVal Element As ElementInfo)` | `New`, and the first use of an `As New` variable | `New` is refused at build time |
| `Value_Index1` … `Value_Index3`, `Value_IndexN(ByVal Indexes As LongPtr, ByVal Count As Long)`, each `As LongPtr` | `A(i)`, `A(i, j)`, …: the address of the element | not indexable (unless it has a default member) |
| `Value_EnumFirst(ByRef State As S) As LongPtr`, `Value_EnumNext(ByRef State As S) As LongPtr` | `For Each`: the address of the next item, or 0 at the end; `S` is any record the block declares | `For Each` over it is refused |
| `Value_ReDim(…)`, `Value_Erase()` | `ReDim`, `ReDim Preserve`, `Erase` | refused |
| `Value_ForeignIn`, `Value_ForeignOut`, `Value_ForeignResult` | at a `Declare` call (3.9) | the bytes are passed |
| `Value_Trace(ByVal Visit As LongPtr)` | the cycle collector asks which objects the value refers to | it holds none |
| `Value_Invoke(…)` | a late-bound member call | — |
| `Value_Display() As String` | a debugger shows the value (3.15) | the fields are shown |

**A hook leaves `Me` in a state `Value_Terminate` accepts**, even when it
fails half-way. Because `Me` starts at zero and zero is accepted, a hook that
fills fields one by one and stops on a failure is correct.

**No size limit.** A type with hooks may have fields of any size. In
many-thread mode another thread must never see half of one value and half of
another in a shared place (7.10), because its `Value_Terminate` could then
free a pointer twice. A value of 8 or 16 bytes is stored and loaded with one
atomic instruction. A larger one is stored and copied out under one of 64
small locks the compiler picks by hashing the place's address (a striped
lock, `CompilerSupport`), never held while a hook runs: lock, swap the bytes
with a temporary, unlock, then end the old value. Single-thread mode uses
plain stores for every size.

### 3.4 The fixed places

The compiler calls hooks at the places the lowering already defines (6.13,
6.14); nothing about the order of work changes:

- **Assignment `a = b`** (`Let`, or `Set` for `Option Set` types): work out
  the place, then the value into a temporary that owns it (a copy if `b` is a
  variable, nothing if it is already a temporary), then store the
  temporary's bytes, then end the old value. This is VB6's measured order:
  the new value exists before the old one ends (V6, `I; I; T1`). If a step
  fails, nothing is stored and the temporary is ended.
- **Moves.** A temporary given to a variable, a function result, elements
  kept by `ReDim Preserve`: a copy of the bytes, no hook. A type must
  therefore never keep a pointer to its own fields. (A type with
  `Value_Write` is the exception for stores into a place: there the
  temporary goes through the hook, 3.16.)
- **`ByRef`**: the address, no hook. **`ByVal`**: a copy the callee owns,
  unless borrowed (7.3, 7.7): when the argument is a temporary or a plain
  local of the caller that is not `Static`, not a `CallNew` cell, not a
  `ByRef` parameter of the caller and not also passed `ByRef` in the same
  call, and the callee never assigns the parameter, passes it `ByRef`, or
  takes its `StrPtr` or `VarPtr`, the caller's bytes are passed and no hook
  runs.
- **Operand ownership** (6.14) applies to every type with `Value_Copy`.
- **Cleanup**: each owning temporary is ended on every path out of its
  statement, and each local at the procedure's end in reverse order of
  declaration (V6). P7 checks that `Value_Terminate` and `Value_Unlock`
  cannot fail (no reachable `Err.Raise`, no call that can fail, no stack
  check: they run from the reserved part of the stack margin, 7.9); the build
  stops with a clear message otherwise. The one exemption is a call through
  `TryCall`: it cannot fail, because it reports instead. That is how
  `Object`'s `Value_Terminate` runs `Class_Terminate`, which is ordinary user
  code with its own stack check. When such user code fails, the hook records
  the error (40040, or 28 if it could not start) and sets the context's
  **release-failure bit**. After each release inside a statement whose type
  can report (its `TypeInfo` flag `MayReport`: objects, links, `Variant`,
  arrays and records that can hold them), the lowering tests and clears the
  bit (one load and a test) and, if it was set, the statement fails after
  the release. In the cleanup at a procedure's end the bit is cleared and
  `Err` keeps the error; the procedure returns normally (6.13, 7.7).
- **Records** with fields that have hooks get a copy and an end routine made
  by the compiler: each field's hook in turn, plain fields as bytes.

### 3.5 Conversions

A `Convert` is used wherever a conversion is needed, implicit or explicit
(spec 3.6); `CStr`, `CLng`, `CCur` and the rest are library functions whose
parameter has the target type. To convert a value of type `S` to `T`:

1. Both are core kinds: the core conversion (VB6's rules, range checks,
   round-to-even).
2. A `Convert` from exactly `S` to exactly `T`, in `S`'s block or in `T`'s.
   Two such conversions are a build error.
3. `S` is a core whole number (`Byte`, `Integer`, `Long`, `LongLong`,
   `LongPtr`, `Enum`): a `Convert` from `LongLong` to `T`. `T` is a core
   whole number: a `Convert` from `S` to `LongLong`, then the core range check
   into `T` (error 6). Floating-point kinds have no such step, because VB6
   formats a `Single` differently from the same value as a `Double`.
4. Otherwise: "Type mismatch: no conversion from S to T" at build time.

A conversion never chains two library conversions. One that fails at run
time raises its error (13 for text that is not a number) inside the
`Convert`, and the statement fails (spec 3.4). `Variant` declares a
conversion from and to every VB6 type.

### 3.6 Operators and `Option Compare`

`Public Operator + Add(ByVal A As Currency, ByVal B As Currency) As Currency`
declares `+` for two `Currency` values. Any VB6 operator may be declared
(`+ - * / \ Mod ^ & = <> < <= > >= Like Is And Or Xor Eqv Imp`, unary `-`
and `Not`), plus the compound hooks `&=` and `+=` used for `p = p & x` when
`p` is the same plain place on both sides (a local, a field, `Me`'s field)
**and** the result is the same as the left-to-right order of spec 3.13 gives:
`p` is a local not passed `ByRef` anywhere in the statement, or the lowering
proves that no user code runs while `x` is worked out (no call, property,
default member, or release that could run a `Class_Terminate`). Otherwise
`mBuf = mBuf & F()`, where `F` changes `mBuf`, must join the old `mBuf` with
`F()`'s result, so the ordinary `&` is used.

Which operator is used:

1. Both operands core kinds: the core operator.
2. Both VB6 types: the shared rule table `OperatorRules` (6.9) gives VB6's
   answer, the kind both operands are converted to or a mixed operator
   (`Currency * Double` is `Double`; `Currency + Double` and `Currency + Long`
   use `Currency`'s `+`, as measured in `NUMBERS.md` "Operators on every
   kind").
3. A program's type: an operator whose parameter types match exactly; else
   the operator of that symbol in the type's block with both parameters of
   that type, the other operand converted (3.5); else "Operator + is not
   defined for Money and Date".
4. `<>`, `>`, `<=`, `>=` not declared are made from `=` and `<` on the
   already worked-out operands.

An exact mixed operator wins over a conversion; that is how fast paths such
as `Variant + Long` are plain library code. `=`, `<`, `Like` and the text
functions depend on the `Option Compare` of the module where they are
*used*: an operator or function declares its last parameter
`Optional ByVal Compare As VbCompareMethod = OptionCompare`, and an
`Optional` default is worked out at the call site.

### 3.7 Indexing, `For Each`, statement forms

Indexing calls `Value_Index…`, which returns an address; the compiler treats
the memory there as an element of the element type. Returning an address is
what lets an element be passed `ByRef`, used in `With`, written by `Mid$ =`
and assigned in place. Order (spec 3.13, V3): in `A(i) = G()` the index is
worked out first, then the value, then the hook is called, so the element is
found in the array as it is after `G` ran.

`For Each x In c`: `Value_Lock`, a zeroed state record, `Value_EnumFirst`,
then the body and `Value_EnumNext` until 0, then `Value_Unlock` and the end
of the state on every way out of the loop. Items are converted to `x`'s type.

`Mid$(s, 2, 1) = "x"` has the shape of a `Property Let` call, which VB6
allows in standard modules, so the binder resolves `Mid$ … =` to a library
`Property Let Mid`. Its target must be changed in place whatever its type: a
`String`, a `String * n` (a record field in VB6 file code), or a `Variant`
holding a string. A `ByRef … As String` parameter would hand a `String * n`
or a `Variant` a temporary and lose the write. So the target is passed as an
address plus its type, filled in by the compiler:

```vb
Public Property Let Mid(ByRef Target As Any, ByVal TargetType As ElementInfo, _
        ByVal Start As LongLong, Optional ByVal Length As LongLong = MissingLength, _
        ByVal Value As String)
```

The procedure works on the `String`, on the n characters of a `String * n`
(its `TypeInfo` gives n), or on the string inside a `Variant` (another kind
in a `Variant` is handled as VB6 does, probed first). `LSet` and `RSet` keep
their statement grammar and bind to library procedures of the same form
(`LSet Target = Value`, target as an address and its type; between two
records, 7.6). `ByRef … As Any` with an `ElementInfo` parameter is open to
every program. The strings gate checks each target kind against VB6.

### 3.8 Element types

`Option Element` lets a type take an element type where it is used. The
library needs it from the first code generation step: `Dim A() As Long` is
`Array` with element `Long`, `Dim O As Class1` is `Object` with element
`Class1`. By spec 3.3 programs get the same power, so element types are in
the language from the start (the owner left the timing to Claude,
2026-12-06: "You decide when to do that."). For a program's own types the
use is written `Dim Items As List Of Customer`.

A hook parameter of the core type `ElementInfo` is not written at the call:
the compiler passes the address of the element type's `TypeInfo` (3.12).
Inside the hook it reads like that record (`Element.Size`,
`Element.ClassTable`). After inlining the element size is a constant.

### 3.9 `ByRef`, `ByVal` and the `Declare` boundary

At a `Declare` call, for each argument whose type has boundary hooks:

1. Before the call, `Passed = Value_ForeignIn(IsByRef)` (for `String`, the
   ANSI copy of 7.3).
2. The call, with `Passed` in the argument's place.
3. After it, in argument order, `Value_ForeignOut(Passed, IsByRef, True)`.
4. A returned value: `Value_ForeignResult(Returned)`.

If the call cannot be made (errors 48, 53, 453 from lazy binding, or 28),
every `Passed` is still released with `Value_ForeignOut(Passed, IsByRef,
False)`: the variable is left unchanged and only the copy is freed. A type
without boundary hooks passes its bytes: a `Currency` is 8 bytes, a `Date` a
`Double`, as in VB6.

### 3.10 In a `Variant`

Each VB6 type has its tag (7.4). For a program's own type, `Variant` declares
one conversion that accepts any type, which stores the value in a heap box
(`[TypeInfo][value]`) with tag 36 (`vbUserDefinedType`, the number VBA uses).
`TypeName` gives the type's name; converting back to the same type copies it
out; anything else is error 13. Operators on a boxed value are error 13. A VB6
Standard EXE cannot put a `Type` in a `Variant`, so no VB6 program sees this.

### 3.11 Errors, order and threads

Hooks, operators and conversions are ordinary UBE procedures, so spec 3.4
applies unchanged: a hook that raises with no handler of its own leaves; its
failure reaches the statement that caused the call, which is abandoned
(nothing stored, its temporaries ended). `s = a & b` where the allocation
fails: `&` raises error 14 and `s` keeps its old value. A hook call is one
step of the lowered form at the place the language rules give it; operands
are worked out left to right, each with its conversion, before the operator
is called; nothing reorders.

In many-thread mode, generic rules mean no type has to know about threads
except where it changes shared memory itself: storing a value of a type with
hooks into a shared place is one atomic exchange (8 bytes), one 16-byte
compare-and-exchange (`Option Align 16`), or a swap under a striped lock
(larger, 3.3); then the old value is ended **at once**, exactly as in
single-thread mode, so `Class_Terminate` keeps VB6's timing in every mode.
What makes this safe is the allocator: in many-thread mode its `Free` does
not free a block but retires it, and the block is reclaimed only after every
thread has reported (7.10). A reader that loaded the old pointer therefore
still reads valid memory, and an object whose count reached 0 meanwhile is
seen as `Nothing` by its "count up only if not 0". A load of an 8-byte value
from a shared place is `load atomic unordered`.

**The contract for a hook author** (the library's types keep it): in
many-thread mode `Value_Copy` may run on bytes copied out of a shared place
while another thread has already ended that value. So a type's memory must
come from the allocator (whose `Free` retires it), and a count the type keeps
itself goes up only with "increment only if not 0" (`AtomicCompareExchange`
in a loop), treating 0 as "already ended". A type that breaks this, for
example by incrementing its own count unconditionally through `Mem…`
intrinsics, is outside the never-crash guarantee, as raw addresses are. Hooks that change
shared memory themselves (an array's lock count, an object's count) test the
constant `ManyThreads` and use atomics; in single-thread mode the test folds
away.

### 3.12 `TypeInfo` and literals

The compiler writes one read-only record per type used as an element, in a
`Variant`, behind a link or in a class:

```vb
Public Type TypeInfo               ' std-lib\src\portable\TypeInfo.bas
    Size As LongLong               ' LenB of one value
    Align As Long
    Flags As Long                  ' 1 plain (no Copy, no Terminate), 2 Set, 4 class
    Copy As LongPtr                ' Value_Copy, or 0: copy the bytes
    Terminate As LongPtr           ' Value_Terminate, or 0
    Trace As LongPtr               ' Value_Trace, or 0
    Element As LongPtr             ' TypeInfo of the element, or 0
    VarTypeTag As Long             ' tag inside a Variant (36 for a program's type)
    Reserved As Long
    Name As LongPtr                ' a String literal
    ClassTable As LongPtr          ' a class's dispatch table (7.7)
End Type
```

For a record, `Copy` and `Terminate` are the routines the compiler made from
its fields.

**Literals.** Number literals are core. A `Currency` literal (`1.5@`) and a
date literal (`#1/2/2000#`) are folded by the shared exact routines (6.9)
into the single field of `Currency` or `Date`; those two types promise to
have exactly that field. A text literal must be static data, never an
allocation at run time, so a native type with a single `LongPtr` field may
declare the header the compiler writes before each literal's text:

```vb
    Literal
        Capacity As LongLong = LiteralBytes
        Length As LongLong = LiteralBytes
        Flags As Long = FlagLiteral
        Reserved1 As Long = 0
        Reserved2 As Long = 0
        BstrLength As Long = LiteralBytes
    End Literal
```

Each field is a constant expression in which `LiteralBytes` (the text's
length in bytes) is the only extra name; the UTF-16 text and a 16-bit zero
follow, 16-byte aligned, and the value is the address of the text. The data
is writable (7.3) and identical literals share one block.

### 3.13 Why no valid VB6 program changes meaning

- `Native Type`, procedures inside a `Type` block, `Operator`, `Convert`,
  `Literal`, `Option Set`, `Option Element`, `Option Align`, `Option Bits`,
  `Option Size`, `Exit Operator`, `Exit Convert`, `As … Of …` and `ByRef … As
  Any` outside a `Declare` are all invalid VB6, so no valid VB6 program
  contains them. Inside a native-type block the `Value_…` names are hooks;
  everywhere else a procedure of that name is ordinary.
- `Native`, `Operator`, `Convert`, `Literal` and `Of` stay ordinary names
  everywhere outside the block forms (spec 3.14).
- The VB6 types keep exactly the behaviour section 7 gives them; only where
  the code lives changes.
- `Mid$ =` binding to a `Property Let` is a reading of VB6 grammar, not new
  grammar.

### 3.14 Speed

Hooks are small ordinary procedures; at the optimised levels ThinLTO inlines
them (6.16), and cold parts (allocation, the last release, slow `Variant`
cases) are separate procedures. Estimates after inlining, single-thread mode:

| Statement | Instructions (estimate) |
|---|---|
| `Len(s)` | 3 |
| `s = a & b` | about 15, plus the allocator's fast path (about 10), two copies and the old value's end (about 8) |
| `s = s & x` with room | about 10 plus the copy |
| `arr(i)` read, `Long` | about 9 (loads hoisted out of loops when `arr` cannot change) |
| `Set o = Nothing` | 5 |
| `o.Ping` direct | 2 plus the call |
| `v = v + 1` (`Variant`) | 12-15 |
| `c = c + 1` (`Currency`) | 3 |

At level 0 each hook is a real call, 5 to 10 instructions more per operation;
VB6's own code calls its runtime DLL for each string and `Variant` operation,
so level 0 stays near VB6. **Checked, not only estimated:** the code-shape
gate (9.3) builds probe procedures at level 2 and reads their machine code
with `llvm-objdump`: `s = a & b` contains no call but the allocator and the
copy; `Set o = Nothing` has no call where the count stays above zero;
`c = c + 1` is an add and an overflow branch. If a hook is not inlined, the
fix is an `alwaysinline` mark on that hook, not a design change.

### 3.15 Debugging and messages

- CodeView describes each native type as a structure with its fields;
  `String`'s field is a pointer to 16-bit characters, so outside debuggers
  show the text.
- The UBE IDE shows a value through `Value_Display`. It does not run the hook
  inside the stopped program (that could change it or take a lock a stopped
  thread holds); the IDE has the same front end and **interprets** the hook
  against memory it reads from the program. The compiler checks that
  `Value_Display` stays in a small subset: locals, fields, `Mem…` reads,
  building a `String`, `If`, `For`, and calls of other procedures in the
  subset. `Date`'s display is locale-free for that reason.
- Library code carries line information but is marked as library in the
  `.ubd` side file (6.18); the IDE steps over it by default, as VB6 never
  stepped into its runtime.
- Build messages, VB6's wording first:

```text
Main.bas(12,9): error UBE3013: Type mismatch: no conversion from Point to String.
Main.bas(15,14): error UBE3014: Operator + is not defined for Point and Date.
Geometry.bas(40,5): error UBE3031: Value_Terminate must not fail, but it can reach Err.Raise at Geometry.bas(52,9).
Geometry.bas(3,1): error UBE3032: Value_Copy of Point keeps the address of its own field Origin; a value may move (3.4).
```

- At run time a failed `Convert` raises VB6's error 13 with VB6's
  `Err.Source` (the project name), never the library module's name.

### 3.16 `Option Bits`, `Option Size`, `Value_Read` and `Value_Write`

These come from the owner's sketch (spec 3.5).

**`Option Bits n`: a whole number of exactly n bits.** The value is a signed
two's-complement whole number of n bits, for any n LLVM's `iN` type allows;
UBE adds no limit of its own. The block has no fields.
- **Storage** is rounded up internally to whole bytes and then to the next
  power of two, at most 16 bytes per step (`Option Bits 24` takes 4 bytes,
  `Option Bits 100` takes 16, `Option Bits 300` takes 48); `LenB` gives the
  storage size.
- **Core operations.** `+`, `-`, `*`, unary `-`, the comparisons, `And`,
  `Or`, `Xor`, `Not` and the shift intrinsics are core. As spec 3.11 requires
  for every whole number (the owner, 2026-12-05: "Any operation that can be
  done in 64bit, must not fail regardless of the receiving datatype.
  Assigning the value will the fail in that case."), they are worked out in
  max(64, n) bits: an operation fails with error 6 only when its result does
  not fit max(64, n) bits, and the range check of n bits comes at the store
  into an n-bit place (error 6). Where no place gives the result a kind (in a
  `Variant`), the result keeps the `Bits n` type when it fits n bits, as 3.11
  keeps VB6's kind when the result fits; otherwise, for n under 64, it
  becomes a `LongLong`. (For n over 64, max(64, n) is n, so a result that
  does not fit n bits has already failed with error 6.)
- **Library operations.** For n up to 64, `\`, `Mod` and the conversions are
  core too (through `LongLong`). For n over 64 they are library code built
  from 64-bit pieces (`MulHigh`, `Div128`, shifts), and so is the overflow
  check of `*` (`llvm.smul.with.overflow` on a type wider than 64 bits becomes
  a C-library call, 6.16); the compiler never emits an LLVM operation that
  becomes one.
- **Mixing kinds.** Mixed with another whole number, the narrower operand is
  widened to the wider kind; the result has the wider kind; storing into a
  narrower variable checks the range (error 6).
- **In a `Variant`** the value is boxed as a program type (tag 36, 3.10),
  keeping its type: `TypeName` gives its name, converting back is exact, and
  conversion to a core whole number or to `Double` is core for n up to 64
  and goes through the block's or the library's conversions beyond.
  Operators on the boxed value are error 13.
- **To a `Declare`.** `ByRef` passes the address of the storage. `ByVal`
  with storage of 8 bytes or less passes the value as a C integer of that
  width; larger storage is passed as a pointer to a copy, which is the
  Windows x64 rule for arguments over 8 bytes.
- **Constants** of the type are folded exactly: through `Whole` up to 64
  bits, and through the multi-precision routines of 6.9 beyond.

**`Option Size n`: exactly n bytes.** The value is n bytes of storage that
only the block's code interprets (through `VarPtr(Me)` and the memory
intrinsics), never larger or smaller. Its alignment is the largest power of
two that divides n, at most 16, so `LenB` and the stride in an array are
exactly n. It is zero when new and copied as bytes unless the block has
`Value_Copy`. It goes to a `Declare` like a record: `ByRef` as its address,
`ByVal` by the Windows x64 rule (in a register when n is 1, 2, 4 or 8,
otherwise as a pointer to a copy). The block has no fields and no `Option
Bits`.

**`Value_Read` and `Value_Write`: the owner's `OnRead` and `OnWrite`.**

| Situation | What happens |
|---|---|
| A value of the type is read from a variable, field, element or the target of a `ByRef` parameter (as an operand, an assignment's source, a `ByVal` argument, a conversion's input) | the compiler calls `Value_Read` with `Me` as that place, and uses its result, a temporary the statement owns, instead of the stored bytes. It is called when the operand is worked out, in the left-to-right order of spec 3.13. |
| A new value is stored into such a place (`Let`/`Set`, including a store through a `ByRef` parameter) | the place and the value are worked out first (E14 order), then `Value_Write(NewValue)` is called with `Me` as the place and the new value moved in. The hook alone writes: the compiler stores nothing and ends nothing; replacing and ending the old value is the hook's work. If it raises an error, the statement fails and the hook's `NewValue` is ended by its own cleanup. |
| Passing the place `ByRef`, `VarPtr`, `Value_Copy`, `Value_Terminate`, the return of a function result to its caller, `ReDim Preserve` relocating elements, `Dim`, `ReDim`, `New` | no `Value_Read` or `Value_Write`: these work on storage. The callee of a `ByRef` call calls the hooks when it reads or writes through the parameter. A function result (or any temporary) that is then stored into a place of the type, as in `x = F()`, goes through `Value_Write` like any store: the hook-free move of 3.4 applies only where the type has no `Value_Write`. |
| A typed variable of the type passed to a `ByRef … As Variant` parameter (the reference tag, 7.4) | every read through the reference calls `Value_Read` and every write `Value_Write`, as reads and writes of the variable itself. |
| Giving a `ByVal` argument to its parameter, and assigning to a function's own name inside the function | plain storage, no `Value_Write`: the parameter and the result are the procedure's own storage, not places of the program. Only a store into a variable, field, element or the target of a `ByRef` parameter calls `Value_Write`, so `x = F()` calls it once, at the store into `x`. A store into the `ByVal` parameter later, inside the callee, is a store into a variable and calls it. |
| Borrowing (3.4) | a `ByVal` argument read from a place of such a type is the result of `Value_Read`, a temporary; the stored bytes are never borrowed. |
| Inside the type's own block | values of the type are read and written as storage, without these hooks, so the hooks cannot call themselves by accident. |
| A `Variant` | putting the value into a `Variant` reads it (`Value_Read`); the box is storage. Taking it out converts the boxed value; storing the result into a place of the type calls `Value_Write`. |
| A record holding the type | reading or writing that field calls the hooks. Copying the whole record (`R1 = R2`) copies storage: each field with its `Value_Copy`, without `Value_Read` or `Value_Write`. This is deliberate: a record copy is one value copy, as in VB6, and a program that needs the hooks per field assigns the fields. |
| Threads | the hooks run without any lock the compiler adds; they replace the atomic or striped store of 3.11, so a hook on a shared place does its own synchronisation (the atomic intrinsics, 2.5). Stores to fields inside the hook still follow 3.11 each, so without its own synchronisation a reader may see a value half-updated: a wrong answer, never a crash, as for any race (7.1). |
| Constant folding | never runs a hook. A `Const` of a type with `Value_Read` is refused at build time. |
| Cost when the type has neither hook | none: P6 records for each type which hooks exist, and the compiler emits the plain load and store. |

The native-types gate (9.3) covers both options and both hooks in every row
above.

---

## 4. Inline assembly

Spec 3.7: "as much low-level freedom as possible within the sole limitation
that the Basic runtime-support needs to function. If it means that some more
needs to go into the compiler, then so be it." The dialect, the naming of
variables and the exact list of runtime needs are left open by the spec;
the design below was proposed by Claude and approved by the owner on 2026-12-06 ("I approve your other recommendations"; spec 3.7). The list in 4.3 is the
complete set of rules.

### 4.1 Blocks

```vb
Public Function TimeStamp() As LongLong
    Dim T As LongLong
    Asm
        rdtsc
        shl rdx, 32
        or rax, rdx
        mov {T}, rax
    End Asm
    TimeStamp = T
End Function
```

- **Dialect**: Intel syntax on x86-64 (LLVM's `inteldialect`); on ARM64,
  LLVM's AArch64 syntax. A program chooses with `#If` on a target constant
  (`Win64` as in VBA7, plus `TargetX64`, `TargetArm64`). `;` starts a comment.
- `{Name}` names anything the lookup of 6.6 finds from the block: a local, a
  parameter (for `ByRef`, the variable it refers to), a field of `Me`, any
  module's or the library's `Public` variable as a memory operand (LLVM
  constraint `*m`); a constant as an immediate; a procedure as a call target
  (`call {Total}`, with the UBE convention) or, as `{AddressOf Total}`, its
  address. `{Context}` is the thread context's address. `{Label}` names a line
  label of the same procedure.
- **Jumps**: inside the block freely; to a line label of the same procedure
  through `{Label}` (lowered with LLVM's `callbr`, "asm goto"). The jump target
  is a statement start; a block is a statement of its own, so no temporaries
  are alive at either end.
- **Calls**: any address. A foreign function is called with the platform
  convention. A UBE procedure is called with the UBE convention (6.13): the
  context first, the failed bit returned in a register for a procedure that
  can fail; the block decides what to do with it.
- **Registers**: the compiler declares every register, the flags and memory
  as changed, so LLVM saves and reloads what it needs; the block may use any
  of them (`RBX`, `RSI`, `RDI`, `R12`-`R15`, `XMM6`-`XMM15` included).
- **Stack**: the block may move `RSP` and use the stack within the rules of
  4.3.
- A block cannot fail. To report an error, the procedure calls `Err.Raise`
  after the block on a value the block set, or the block jumps to a label
  that does.

### 4.2 Whole-assembly procedures

`Asm Sub Name(…)` … `End Sub` and `Asm Function` hold only assembly text: no
prologue, no epilogue, the platform's C convention, no hidden context
(`UBE_Foreign` implied, 2.6). `Attribute Name.UBE_Export = "symbol"` gives a
fixed name. They become LLVM `naked` functions. This is how the library
supplies what LLVM calls by fixed name:

```vb
' std-lib\src\win-lib\StackProbe.bas
' LLVM calls __chkstk before a frame of more than 4 KiB, with RAX = frame size.
' It touches each page from the caller's stack pointer down, so Windows commits
' the stack in order. It keeps every register but R10 and R11.
Public Asm Sub ProbeStack()
Attribute ProbeStack.UBE_Export = "__chkstk"
        push rcx
        push rax
        lea rcx, [rsp + 24]          ; the caller's stack pointer
        cmp rax, 4096
        jb last_page
    next_page:
        sub rcx, 4096
        test qword ptr [rcx], rcx    ; touch the page
        sub rax, 4096
        cmp rax, 4096
        ja next_page
    last_page:
        sub rcx, rax
        test qword ptr [rcx], rcx
        pop rax
        pop rcx
        ret
End Sub
```

(Written from the Windows x64 contract; not yet assembled or run. The same
text as a `.s` file assembles with `clang -c` and links, SC-R1; whether LLVM
accepts it as a `naked` function with Intel inline assembly is measured
before S3, section 12. LLVM's `"probe-stack"="inline-asm"` only renames the
call on Windows, SC-R1, so `__chkstk` cannot be avoided. If the probe fails,
the same text goes into one `.s` file in `std-lib\src\win-lib\`, listed in
`UBECore.UBE` with a project entry kind for assembly files (`Assembly=`,
added to `lang-doc/project-files.md`), which the compiler assembles with
`clang -c` and links as a plain object; owner decision 3 allows such small
files in the OS sub-library. Nothing else changes.)

`memcpy`, `memmove`, `memset` and `memcmp` are `Asm Sub`s with `rep movsb`,
`rep stosb` and a short vector path. `_fltused` is
`Public Const FloatUsed As Long = 0` with
`Attribute FloatUsed.UBE_Export = "_fltused"` (2.6).

### 4.3 What the runtime support needs: the complete list of rules

These are the only limits on assembly. Each exists because a part of the
runtime support named beside it would otherwise stop working. They apply to
blocks and whole-assembly procedures alike unless marked.

| Rule | Needed by |
|---|---|
| At the end of a block, `RSP` and `RBP` hold the values they had at its start. Everything else may differ. | The compiler's frame: locals and the context are addressed through them. |
| Memory below `RSP` is not preserved (Windows has no red zone): move `RSP` before using it. Stack use beyond 4 KiB below the current `RSP` touches each page in order. | Windows grows a stack one guard page at a time. |
| A block may use at most 16 KiB of stack below its starting `RSP` without checking; for more, it compares with the thread's stack limit (`[{Context}+0]`, read with a relaxed load) and does not go below it. | The stack margin (7.9): it is what guarantees clean error 28 and failure-free cleanup. |
| `DF` (the direction flag) is clear, and `MXCSR` and the x87 control word hold their values from the start, at the end of the block and at every call it makes. Inside the block they may be changed freely. | `memcpy` and its kin (`rep movs`); the Windows ABI. For `MXCSR`: spec 4 makes every `Single` and `Double` operation correctly rounded to nearest, and the compiler folds constants and the library computes on that basis; a mode left changed would make the UBE code after the block give other answers than its own folded constants. |
| A call follows the convention of its target: 16-byte stack alignment and 32 bytes of shadow space on Windows x64; the context first for a UBE procedure. | Every callee. |
| A whole-assembly procedure keeps the platform's callee-saved registers, and one that calls another procedure or allocates stack with `sub rsp` describes its frame with the assembler's unwind directives (`.seh_proc`, `.seh_pushreg`, `.seh_stackalloc`, `.seh_endprologue`). A leaf that moves `RSP` only by `push` and `pop` and calls nothing (`__chkstk` above) needs none: nothing can be on top of it when a debugger walks, and a fault inside it ends the program anyway (7.1). | Stack walks: debuggers, the IDE, Windows fault reporting. |
| Managed values (strings, objects, arrays, `Variant`s, links) the block writes directly keep the library's invariants at block end: a pointer to a live block of the right kind or null, counts that match the references. In many-thread mode a value replaced in a shared place is replaced with the atomic or striped store of 3.11 and its memory released with `Allocator.Free`, which retires it (7.10). | Reference counting, the allocator and deferred freeing (7.1, 7.10). |
| In many-thread mode a block that may run long (waits, long loops) either reaches a poll, by calling a UBE procedure, or switches the thread to "in native code" with the library procedures `EnterNative`/`LeaveNative` and touches no managed value until it switches back. | The stop handshake (7.10): the cycle collector and the IDE's Break wait for every thread. |
| `Err` and the `WasError` flag are changed only through the library (`Err.Raise`, `CompilerSupport.RecordError`). | The error model (spec 3.4): the context's error fields belong together. |
| No exception or `longjmp` may cross a UBE frame. A hardware fault in a block ends the program in the controlled way of a fault in foreign code (7.1). | No unwinding exists (6.13). |

Code that breaks a rule is outside the never-crash guarantee, as a wrong
`CopyMemory` is in VB6. The compiler checks what it can see: an `RSP` or
`RBP` write without a restore in straight-line block text is a warning, a
missing `.seh_proc` in a whole-assembly procedure that calls or uses
`sub rsp` is a warning.

---

## 5. The build chain, as a person experiences it

### 5.1 What a person needs, and the steps

- VB6 with Service Pack 6 (the recorded builds used 6.00.9782).
- LLVM for Windows x64, by default in `C:\Program Files\LLVM` (the recorded
  builds used Clang 23.1.3).
- Nothing else: no script, no Windows SDK, no C runtime.

1. Clone the repository.
2. Open `bootstrap\UBE-Bootstrap.vbp` in VB6.
3. Choose **File > Make UBE-Bootstrap.exe…** and pick the folder
   `bootstrap\bin\` of the clone. (The IDE suggests the folder it used last,
   not the project's `Path32`, RB4. From a command prompt, `VB6.EXE /make
   bootstrap\UBE-Bootstrap.vbp` uses `Path32`, M7.) Do not save the project
   when VB6 asks.
4. Run `bootstrap\bin\UBE-Bootstrap.exe`, by double-click or from a command
   prompt with no arguments.

Step 4 opens a console (the seed is a console program, M8) and prints:

```text
UBE bootstrap
Root:     C:\src\UBE
LLVM:     C:\Program Files\LLVM\bin (clang 23.1.3)
Step 1 of 3: the seed builds generation 1 ...     ok   75 s
Step 2 of 3: generation 1 builds generation 2 ... ok   45 s
Step 3 of 3: generation 2 builds generation 3 ... ok   45 s
Check: generation 2 and generation 3 are identical ... ok
Check: generation 1 and generation 2 are identical ... ok
The compiler is bootstrap\bin\UBE.exe
Press Enter to close this window.
```

(Times are estimates, 10.2. The last line appears only when the seed has its
own console, found with `GetConsoleProcessList`; from a prompt it ends with
exit code 0.) On failure the seed prints what failed, where the log is
(`bootstrap\bin\bootstrap.log`) and what to do, and exits non-zero.
`bootstrap\bin\UBE.exe` is written only after the checks pass.

### 5.2 What the steps leave behind

```text
bootstrap\bin\README.md                 checked in, so the folder exists (M7)
bootstrap\bin\UBE-Bootstrap.exe         the seed (32-bit, built by VB6)
bootstrap\bin\generation-1\UBE.exe      built by the seed (+ UBE.pdb)
bootstrap\bin\generation-2\UBE.exe      built by generation 1 (+ UBE.pdb)
bootstrap\bin\generation-3\UBE.exe      built by generation 2 (+ UBE.pdb)
bootstrap\bin\UBE.exe                   a copy of generation 2, the compiler to use (+ UBE.pdb)
bootstrap\bin\bootstrap.log             every command, its output and its time
```

Everything there but `README.md` is ignored by Git, as is `*.vbw`. The `.vbp`
sets `Path32="bin"` and, in `[VBCompiler]`,
`LinkSwitches=/SUBSYSTEM:CONSOLE /LARGEADDRESSAWARE` (M8). It is checked in
exactly as the VB6 IDE writes it, with every key the IDE adds when it saves
(about 20, RB5) and an explicit `VersionCompanyName=""`, so saving it changes
nothing. One save from the IDE on the owner's machine (with vbAdvance) wrote
the file exactly as checked in except that it dropped `VersionCompanyName=""`;
whether a clean VB6 keeps that line is checked in S1a (section 12). Whether a clean VB6 SP6 (without the vbAdvance add-in on the owner's
machine) honours and keeps `[VBCompiler]` is tested on a clean virtual
machine in step S1a; if not, the seed is a GUI program that attaches to its
parent's console or makes its own (`AttachConsole`, `AllocConsole`, M10).

The folder is `bootstrap\bin\` because the root `CLAUDE.md` keeps the
repository root clean. If the seed is saved elsewhere, the root search
(5.9) says so: "put UBE-Bootstrap.exe in bootstrap\bin of the clone, or run
it with /root <clone folder>". A second run replaces only what the first run
wrote.

With a project, the seed is simply the compiler, with `UBE.exe`'s command
line (5.11). Without one (no arguments, or only `/root <folder>` and `/llvm
<folder>`) it runs the chain; any other argument makes it the compiler. The
chain checks that `compiler\Compiler.UBE` exists, runs generations 1 to 3 as
child processes (each under a 900-second limit), compares them and only then
copies generation 2 to `bootstrap\bin\UBE.exe`. Once `bootstrap\bin\UBE.exe` exists, the compiler is rebuilt
with itself (`UBE.exe compiler\Compiler.UBE /out <folder>\UBE.exe`; it
refuses to overwrite the executable it runs from). VB6 is needed only to
start from nothing; any earlier `UBE.exe` can start the chain too.

### 5.3 The generations and the checks

| Name | Built by | From |
|---|---|---|
| seed | VB6 | shared source + VB6 host + the shared library files `OperatorRules`, `SoftFloat` |
| generation 1 | the seed | shared source + UBE host + the standard library |
| generation 2 | generation 1 | the same (first self-build) |
| generation 3 | generation 2 | the same (second self-build) |

All are built from `compiler\Compiler.UBE` at optimisation level 2 with the
same LLVM. Each generation runs as a child process under `HostProcess`'s time
limit, so a generation that hangs is stopped and reported.

1. **Generation 2 equals generation 3**, `.exe` and `.pdb`, byte for byte:
   the fixed point. Required.
2. **Generation 1 equals generation 2.** Generation 1 was made by the
   compiler's code compiled by VB6, generation 2 by the same code compiled by
   UBE: equal bytes show UBE ran the source as VB6 does. Required in the test
   gates; in a person's chain a difference is a warning asking for a bug
   report, as long as check 1 passes.
3. A negative control in the chain gate changes one byte of a copy of
   generation 3 and checks that the comparison reports it.

### 5.4 Why VB6 builds the real compiler

On a machine with only VB6 and LLVM, something must build the compiler the
first time. Spec 2: a valid VB6 file is a valid UBE file, so a compiler
written in the part of UBE that VB6 shares is also a VB6 program. The owner,
2026-12-05: "If we need to make 2 or 3 bootstrap-level compilers, that is
okay. As long as they 'just work' as in my vision."

| Option | Verdict |
|---|---|
| A. A separate small compiler in VB6 (the earlier bootstrap: 14,752 lines) | Its subset is either cramped (the earlier bootstrap: no `String`, `Enum`, `Select Case` or classes; text packed into numbers) or it grows into a second full compiler with its own code generator and runtime, checkable only by behaviour. Rejected. |
| **B. VB6 builds the real compiler** | The compiler's source is valid VB6. No second compiler: the bootstrap is a project file and host modules. The seed runs the same source as the final compiler, so its output must be the same bytes; the compiler's own source becomes the largest VB6 conformance test. Price: the shared source keeps to the profile of 5.7. **Chosen.** |
| C. An interpreter in VB6 | Implements every feature as A does, 30-100 times slower (estimate). Rejected. |
| D. Two or three staged bootstrap compilers | Allowed by the owner; gains only that the real compiler could use `LongLong` and `CallNew` directly, at the cost of two more compilers that can be checked only by behaviour. Rejected on merit. B is itself a chain of stages in the owner's sense: VB6, then three generations, every stage the same compiler. |
| E. A tiny core language for the compiler | A with a fixed subset; it produced the earlier compiler's unreadable source. Rejected. |
| F. A checked-in seed (IR or executable) | A large generated artifact nobody can review, against the vision that the chain starts from source in VB6. Rejected. |

Risks: the first self-build needs every VB6 feature the compiler's source
uses (it decides *when*, not *whether*: the seed works all along). VB6 limits
do not bind at the profile's sizes (65,534 lines per module, M17; slow builds
of huge procedures, M16; about 32,000 unique public names, RB9: the earlier
compiler had 3,099, the new one is projected at 8,000-12,000). The seed is
32-bit (M4, M8).

### 5.5 What the bootstrap folder holds

| File | Lines (estimate) | Changes when |
|---|---|---|
| `UBE-Bootstrap.vbp` | 100 | a shared compiler file is added, renamed or removed |
| `host\HostEntry.bas` | 150 | practically never |
| `host\HostConsole.bas` | 100 | never |
| `host\HostFiles.bas` | 300 | the compiler needs a new file operation |
| `host\HostProcess.bas` | 300 | rarely |
| `host\HostText.bas` | 100 | never |
| `host\HostWork.bas` | 30 | never |
| `host\Whole.bas` | 400 | never |
| `host\HostLimits.bas` | 20 | never |
| `host\HostClock.bas` | 20 | never |
| `host\BootstrapChain.bas` | 200 | never |
| `README.md`, `bin\README.md` | | |

About 1,700 lines of VB6. It stays frozen while the language grows, because
the language grows in what the compiler *accepts*, not in what its own source
*uses*. The bootstrap has no code generator, no runtime and no parser.

### 5.6 The host modules

The compiler is shared source plus one *host*: modules with the same public
names and signatures in both builds. VB6 host in `bootstrap\host\` (listed
only in the `.vbp`), UBE host in `compiler\host\` (listed only in
`Compiler.UBE`, may use all of UBE). No `#If` in shared source (M5 shows it
would work; separate files are clearer and make a missing host procedure a
build error in both builds).

| Host module | Shared code calls | VB6 host | UBE host |
|---|---|---|---|
| `HostEntry` | nothing; it calls `CompilerCommand.Run(Arguments() As String) As Long` | `Sub Main`; `GetCommandLineW`, split as Windows does; an `On Error GoTo` handler turns any VB6 error into an internal compiler error (5.8); `ExitProcess` (M9) | `Function Main() As Long`; checks `Err.Number` after `Run` |
| `HostConsole` | `WriteOut`, `WriteError` | `WriteConsoleW` to a console (M10), UTF-8 `WriteFile` to a pipe or file | the library's standard streams |
| `HostFiles` | `ReadAllBytes(Path, Bytes, Count, Message)`, `WriteNewFile`, `ReplaceFile`, `FileExists`, `FolderExists`, `CreateFolder`, `FullPath`, `ExecutablePath`, `DeleteOwnFile`, `SameFile` (two paths name one file: volume serial and file index), `SystemMessage`; each returns `Boolean`, with a message on failure | `CreateFileW` and friends | the library's file procedures |
| `HostProcess` | `StartTool`, `WaitTools`: run `clang`, `lld-link`, `llvm-dlltool` or a generation, up to N at once, with a time limit, collecting exit codes and output; `EnvironmentValue` | `CreateProcessW`, a job object, `WaitForMultipleObjects` | the library's process procedures |
| `HostText` | `DecodeBytes(Bytes, First, Count, CodePage)` (code pages other than UTF-8, which shared source decodes itself), `CodePageAvailable(CodePage)`, `EncodeUtf8`, `SystemCodePage`, `RegionalSettings` (read once per build) | `MultiByteToWideChar`, `IsValidCodePage`, `GetACP`, `GetLocaleInfoW` | the library |
| `HostWork` | `RunWork(Job, Count) As Boolean` calling the shared `CompilerWork.DoWork(Job, Index)` for each index; `CancelRequested`; `PhaseSucceeded(Phase)`; `Heartbeat`; `CurrentPhase`, `CurrentItem` (for the internal-error message) | a plain `For` loop on the calling thread (M15); `PhaseSucceeded` returns `True` | a plain loop until S7, then workers started with `CallNew` taking indexes from a shared counter with an atomic add; checks `Err.Number` after each item (5.8) |
| `WholeArithmetic` (file `Whole.bas`) | the type `Whole` and its operations (below) | `bootstrap\host\Whole.bas`: `Type Whole: Value As Variant: End Type`, always a `Decimal` | none: the library's `WholeArithmetic` (`Value As LongLong`) |
| `HostLimits` | `MaxNesting` for every recursive walk (5.8, rule 5) | 256 blocks, 512 expression levels, set from the seed's measured stack use per level (section 12) | the largest `Long`: the depth is limited by the stack, which is limited by the machine |
| `HostClock` | `Milliseconds()` | `GetTickCount` | the library's clock |

`HostWork` is a host service because VB6-built code crashes when a run-time
error happens on a second thread (M15). The shared source never knows how
many threads run it. `RunWork` and `CompilerWork.DoWork` arrive together with
the first parallel job (S2's scanning): VB6 cannot build a call to a
procedure that does not exist yet, and a stub module is not allowed.
`HostConsole` also has `WaitIfOwnConsole` (the "Press Enter" of 5.1). Byte
arrays always travel with an explicit count, because VB6 has no empty array;
the UBE host has the same signatures.

**`Whole`.** The compiler needs exact 64-bit whole numbers for constants,
folding with error 6 detection (spec 3.10, 3.11), sizes and offsets (64-bit,
spec 4), bounds and the `i64` constants it writes. Shared code works on
`Whole` only through `WholeFromLong`, `WholeFromText` (decimal, hex, octal),
`WholeToLong` (checked), `WholeToText`, `WholeToHex`; `WholeAdd`,
`WholeSubtract`, `WholeMultiply`, `WholeDivide`, `WholeModulo`, `WholeNegate`
(each `As Boolean`, `False` when the result does not fit 64 bits);
`WholeAnd`, `WholeOr`, `WholeXor`, `WholeNot`, `WholeShiftLeft`,
`WholeShiftRight`; `WholeCompare`.

`Whole` is defined in a library module, `WholeArithmetic`
(`std-lib\src\portable\Whole.bas`: `Type Whole: Value As LongLong: End
Type`, each operation one or two lines, inlined), because the library's
`SoftFloat` (6.9) is written on it and every program gets the library. The
module cannot be named `Whole`: VB6 refuses a module and a type of the same
name ("A module is not a valid type", measured by the bootstrap on VB6
6.00.9782), and UBE accepts VB6 source, so the same holds there. The UBE
build of the compiler uses the library's module; only the seed needs a
different one, `bootstrap\host\Whole.bas`, also named `WholeArithmetic`, with
the same public names. In it `+`, `-` and compare use `Decimal`, which
is exact for 64-bit values (M11); `*` multiplies 32-bit halves, so that no
`Decimal` intermediate exceeds its 96 bits (a full product of two 64-bit
values reaches 2^126) and an overflow is detected and returned as `False`
before it could raise error 6; text is converted digit by digit,
never with `CDec` or `CStr`, which follow the regional settings (RB10); `\`
and `Mod` use `Fix(a / b)` and correct the remainder (M13); the bit
operations split the value into two 32-bit halves, because VB6's `\`, `Mod`
and `And` on a `Decimal` above `Long` fail with error 6 (M12). Floating-point
values are never held in a `Double` (5.7), so `Whole` needs no
bit-reinterpretation of a `Double`. Measured speed of the `Decimal` design: add
and multiply 78 ns, divide 204 ns, `And` 609 ns (RB-Whole; the split multiply
is measured again in S2).

### 5.7 What the compiler's own source may use

"Shared source" is every module of the compiler except the hosts. **The
rule:** shared source is valid VB6 and uses only the part of VB6 whose
meaning is the same in VB6 and in UBE; where UBE deliberately differs (spec 3
and 4), it stays on ground where the difference cannot show.

**Allowed:** standard and class modules, early bound; `Class_Initialize`;
`Type` records with fixed and dynamic arrays and nested records; `Enum`;
`Const`; `Long`, `Boolean`, `Byte`, `String`, and `Integer` for storage;
dynamic and fixed arrays of these, records and objects, with any number of
dimensions; `If`, `Select Case`, `For`, `Do … Loop`, `While … Wend`, `With`,
`Exit For`, `Exit Do`, `Exit Sub`, `Exit Function`; `Sub`, `Function`,
`Property Get/Let/Set`, `ByVal`, `ByRef`, `Optional` with a default,
`Private`, `Public`, `Friend`; the string functions `Len`, `Mid$`, `Left$`,
`Right$`, `InStr` (binary), `AscW`, `ChrW$`, `String$`, `Space$`, `Replace`
(binary), `Split`, `Join`, `StrComp` with `vbBinaryCompare`, `LCase$` and
`UCase$` on ASCII; `Mid$ =`; `&` between strings and `Long`s; `Hex$`, `CLng`
on whole numbers, `Abs`, `Sgn`, `LBound`, `UBound`, `ReDim`, `ReDim
Preserve`, `Erase`; `Is Nothing`, `Set … = Nothing`.

Records are passed `ByRef` only (VB6 refuses `ByVal`, RB6); a class member
with a record parameter or result is `Friend` (RB6). Large text is built with
`TextBuffer`, a record plus the module procedures that grow a `String` by
doubling and fill it with `Mid$ =` (text built with `&` in a loop is
quadratic in VB6, RB7: 1.06 MB in 5,625 ms; the buffer made 11 MB in 31 ms).
Floating-point values are IEEE bits in a `Whole`, worked on only by
`SoftFloat` (6.9).

**Not allowed:**

| Not allowed | Why | Instead |
|---|---|---|
| `LongLong`, `LongPtr`, `&&` | VB6 has none | `Whole` |
| `CallNew`, `SyncLock` | VB6 cannot run threads (M15) | `HostWork`; each work item writes only its own result slot |
| `Exit Loop`, `WasError`, `Intrinsic`, `Asm`, native types, self-referencing types | VB6 has none | ordinary VB6; arrays of records with `Long` indexes |
| `On Error`, `Resume`, `Err.Raise`, `Err.Clear`, any use of `Err` | VB6 stops on an unhandled error, UBE continues silently; an `On Error` clears `Err` in UBE | test before failing; host procedures that return `Boolean`; the host catches the rest (5.8) |
| Arithmetic leaving the `Long` range; `Integer` or `Byte` arithmetic past their range | VB6 gives error 6, UBE works in 64 bits | `Long`; `Whole` beyond |
| A call in an expression that also reads, elsewhere in the statement, state the call changes (`x = a + F()` where `F` changes `a`), or two such calls | VB6's order differs between its builds (floating point works out the leftmost operand last); UBE's is left to right | one such call per statement, its result in a variable first |
| `Class_Terminate` | cycles and errors inside it behave differently (7.7) | explicit release calls |
| `Variant`, `Object`, late binding, `Currency`, `Date`, `Decimal` | conversion and locale risks | typed variables |
| `Single`, `Double`, and every implicit floating-point operation: `/`, `^`, a literal with a point or exponent, the `!` and `#` suffixes, `CDbl`, `CSng`, `Int`, `Fix` on non-whole values, `Sqr`, `Rnd`, `Val` | VB6 rounds `Double` results twice (x87, RB1) and stops with error 6 or 11 | `SoftFloat` on bits in a `Whole`; `\` for division |
| `For Each` | VB6 requires a `Variant` control variable over arrays (RB2) | `For` with `LBound`/`UBound` |
| Text accumulated with `&` in a loop | quadratic in VB6 (RB7) | `TextBuffer` |
| `ByVal` record parameters; records in `Public` class members | VB6 refuses them (RB6) | `ByRef`; `Friend` |
| `Collection`, `Dictionary`, references, components | speed and case rules | the compiler's own hash tables |
| `CStr`, `Str`, `Format`, `Val`, `vbTextCompare`, `Date`, `Now` | output must not depend on the machine | exact scanning and formatting; `HostText` |
| VB6 file statements, `Shell`, `Command$`, `App`, `DoEvents`, `Declare` | ANSI paths, different failures, 32/64-bit forms | `HostFiles`, `HostProcess`, `HostEntry` |
| `LenB`, `VarPtr`, `StrPtr`, `ObjPtr`, `LSet` between different records | they show the host's 32-bit layout | the compiler's target description |
| `GoSub`, `On … GoTo`, line numbers, `Static`, `As New`, `Implements`, events, default members, forms | not needed; a small profile brings the first self-build early | ordinary procedures and classes |
| Non-ASCII source text; LF-only line ends | VB6 reads ANSI; fails on LF-only files | `ChrW$`; CRLF, enforced by `.gitattributes` |

**Speed rules for many threads** (from 7.10): hot paths do not move
`String`s (tables hold `NameId`s and text spans); they read shared frozen
tables by index and do not pass an element of a shared array `ByRef` or use
`With` on it (each changes the array's lock count atomically); work items do
not copy references to shared objects in loops.

**Cross-compiling.** The seed is 32-bit and writes 64-bit code. Shared source
never takes a size, alignment or pointer width from the program it runs in;
every target fact comes from the target description.

**Sizes.** Modules below 5,000 lines, procedures below 300.

**Enforced by** VB6 itself (gate "seed builds"); the comparison of
generation 1 with generation 2; and gate "shared source profile", which scans
for the forbidden words and forms above (including every implicit
floating-point form), non-ASCII bytes and LF-only lines, and reports file and
line.

### 5.8 Errors inside the compiler

1. **Shared source never names `Err`**, `On Error`, `Resume` or `WasError`.
   Expected failures are tested first or go through host procedures that
   return `Boolean`. So any run-time error in shared source is a compiler bug.
2. **VB6 build:** the error travels up to `HostEntry`'s handler, which prints
   "internal compiler error", the number, description and phase, and exits
   with code 3. Error 7 is reported as "the compiler ran out of memory".
3. **UBE build:** the error is silent (spec 3.4): the statement is abandoned
   and `Err.Number` stays set, because nothing in shared source clears it and
   library procedures never clear a caller's `Err` (8.1). The UBE host checks
   `Err.Number` in `HostWork` after every work item (and clears it on that
   worker, recording the job and item), in `HostWork.PhaseSucceeded` at the
   end of every sequential phase, and in `HostEntry` after `Run`. Any recorded
   error stops the build with "internal compiler error" and exit code 3.
   Error 28 and error 7 are reported as "out of stack" and "out of memory",
   not as bugs. Nothing is published.
4. **A hang.** A silent failure can leave a loop that never ends (a failed
   `i = i + 1`). The UBE host runs one watchdog thread (from S7; until then
   the chain's per-generation time limit, 5.3, guards). Shared code calls
   `HostWork.Heartbeat` at the start of every phase and work item; if none
   comes within the limit (default 300 s, option `/timelimit`), the watchdog
   reports an internal error naming the phase and items and ends the process
   with code 3.
5. **Deep nesting.** Every recursive walk of the compiler (parser, binder,
   constant folder, lowering, emission) checks its depth against
   `HostLimits.MaxNesting`. The seed's limits keep its 1 MiB VB6 stack from
   overflowing into error 28; they are set from the measured stack use per
   level of each walk (section 12), and a gate builds sources at the limit and
   one past it through the seed. A source beyond them gets "nesting too deep
   for the bootstrap compiler"; that matters only to the seed, whose one job
   is to build the compiler. The UBE build has no such limit: its stack grows
   with the machine (7.9), and running out is reported as "out of stack".
6. **A host procedure that expects an error** (`FileExists` may use `On
   Error` inside) first copies any pending `Err.Number` into the host's
   internal-error record, and uses `On Error GoTo 0` before any `Err.Raise` of
   its own (8.1), so it neither erases an earlier bug nor hides its own
   report.

**Tests.** A test option `/testfault:<phase>` (test builds of the host only;
the production seed refuses it) raises error 5 inside a chosen phase, and
`/testfault:<phase>:outofmemory` causes a real error 7 (a huge `ReDim` that
fails at once). Phase names are the phase's name without spaces
(`optioncheck`, `rootsearch`, `llvmsearch` so far). The gate checks exit
code 3 and the message ("out of memory" for 7 and 14, "out of stack" for 28),
and that no output was written, for both builds.

### 5.9 How the compiler finds the library and LLVM

Options were: embed everything in the compiler (needs a generating script or a
resource the VB6 seed cannot make, and drifts from the files people edit);
copy it next to each project (rejected); or find files from the compiler's own
location, as Go does. **Decided: the last.**

- **The UBE root** is the nearest folder, from the running compiler's folder
  up at most three levels, that contains `std-lib\UBECore.UBE`. `/root
  <folder>` overrides it. No environment variable, no registry. If none is
  found, the message names every folder tried; the search also tries the
  current folder and its parents.
- **The standard library** is `std-lib\UBECore.UBE` and the sources it lists,
  `std-lib\src\portable\` and the OS sub-library `std-lib\src\win-lib\`. Every
  program gets it without listing it. The runtime support is part of it
  (2.3). Nothing is joined by a script.
- **Import libraries** are made during each build only for the `Declare`
  procedures marked `UBE_BindAtLoad` (8.4): the compiler writes a `.def` per
  DLL in the build folder and runs `llvm-dlltool`, cached by a hash of its
  text. Every other `Declare`, the program's and the library's, is bound when
  first called, as in VB6, and needs no import library. No Windows SDK.
- **LLVM** is found by `/llvm <folder>`; `llvm\bin` under the UBE root;
  `%ProgramW6432%\LLVM\bin`, then `%ProgramFiles%\LLVM\bin` (in the 32-bit
  seed `%ProgramFiles%` names `Program Files (x86)`; `ProgramW6432` names the
  64-bit `Program Files` in both kinds of process); then `PATH`. `clang.exe`,
  `lld-link.exe` and `llvm-dlltool.exe` come from one folder. The version is
  read by running `clang.exe --version` through `HostProcess` with a
  15-second limit and taking the major number from "clang version
  <major>."; a major version other than the one the compiler is tested with
  is refused, naming both (`Dependencies.md`).

**Tests:** a compiler copied where no root is above it; `/root`; LLVM
missing; a fake `clang.exe` of another major version (an executable, since
`HostProcess` starts `clang.exe` itself, not a `.cmd`), one that prints no
version, fails or hangs; a `Declare` of a
function in a second DLL is bound at its first call and needs no import
library, and the program starts when that DLL is missing.

### 5.10 Project files

- `compiler\Compiler.UBE` lists the shared source and the UBE host only. It
  gets the standard library like any program, and with it `OperatorRules`,
  `SoftFloat` and `WholeArithmetic`, which the compiler uses too (6.9). (A
  file a project lists that is also part of the library would be one module:
  files are identified by their resolved path.)
- `std-lib\UBECore.UBE` is a `Library` project. `lang-doc/project-files.md`
  requires at least one `Source` line, so it becomes a valid project with the
  library's first module (S2); until then nothing reads it.
- `bootstrap\UBE-Bootstrap.vbp` lists the same shared files (outside its
  folder, M6), the library's `OperatorRules.bas` and `SoftFloat.bas`, and the
  VB6 host with its own `Whole.bas` (module `WholeArithmetic`). Native code,
  "optimize for fast code", every advanced optimisation off, so bounds and
  overflow checks stay on and a bug in the seed is an internal error, not
  memory corruption.
- Gate "project lists agree" checks the two lists name the same shared files
  in the same order; it ignores the IDE-only keys.

Sources outside a project's folder (spec 4): a relative path is relative to
the project file; a file is identified by its full resolved path; messages
show the path as written; debug records hold the path relative to the project
folder.

### 5.11 The command line

`UBE.exe <project.UBE> [options]`, in VB6's own option style:

| Option | Meaning |
|---|---|
| `/out <file>` | the executable to write |
| `/opt:0`, `/opt:2`, `/opt:s` | optimisation level (6.16) |
| `/jobs <n>` | worker threads (default: the processor's threads) |
| `/root <folder>`, `/llvm <folder>` | 5.9 |
| `/timings` | the time of each pass |
| `/dump:tokens`, `/dump:syntax`, `/dump:symbols`, `/dump:bound`, `/dump:lowered` | a pass's result as text (`symbols`: after P6, each symbol with its type, a record's size and alignment, a field's offset, a constant's value and bits; `bound`: after P7, each procedure's tree, a node a line) |
| `/nocache` | no object cache (6.16) |
| `/timelimit <s>` | the watchdog's heartbeat limit (5.8) |
| `/maxerrors <n>` | stop after n errors (default 100) |

Exit codes: 0 built; 1 the program has errors; 2 the build could not run (a
tool or file problem, with its cause, or a wrong command line); 3 internal
compiler error. A command-line error is printed as `error: <message>`; an
error in an option is followed by the usage text. (The `UBEnnnn` codes of
6.20 do not cover the command line yet.)

---

## 6. The compiler

### 6.1 The decisions in short

| # | Question | Decision |
|---|---|---|
| D1 | Passes | Load, decode, directives, scan, parse, collect, declare, bind, whole-program facts, lower, emit, Clang, lld-link: each runs once per build. |
| D2 | Syntax tree | A full tree per file, never rewritten; every node keeps its tokens. |
| D3 | Forms between tree and LLVM | The **bound tree** (names resolved, values typed, conversions explicit) and the **lowered form** (a control-flow graph with explicit order of work and a failure edge on every operation that can fail). |
| D4 | Types and symbols | One type table and one symbol table, complete and frozen before any body is bound. |
| D5 | Rules for kinds and conversions | One rule module, `OperatorRules`, shared by compiler and library; constant values by exact software routines shared the same way (`SoftFloat`). |
| D6 | Build-time errors | Only in `Const`, an `Optional` default, an `Enum` value and `#If`/`#Const`, as VB6. Elsewhere a failing constant operation is a run-time error with a warning. |
| D7 | LLVM | LLVM text, one module per source module, compiled by parallel `clang.exe` processes, linked by `lld-link.exe`; ThinLTO at the optimised levels. |
| D8 | Silent errors | A procedure that can fail returns its value plus a failed bit in a register; each operation that can fail branches to its statement's failure block. |
| D9 | Debug information | CodeView and a PDB from the first build, at every level. |
| D10 | Threads | Numbered work items run by `HostWork`; each writes only its own slot; results merged in project order. |
| D11 | Determinism | Nothing in the output depends on timing, hash order, addresses, time or the build folder (6.17). |
| D12 | Diagnostics | `file(line,column): error UBEnnnn: text`, VB6's wording where VB6 has one; many errors per build. |
| D13 | IDE | The same front end in the IDE's process; the parser never gives up; re-parsing and re-binding by procedure. |
| D14 | Speed | Front end at most 4 s for compiler plus library (about 100,000 lines) on 32 threads; self-build at level 2 at most 60 s (10.2). |

### 6.2 The passes

```
project file (.UBE)
[P0  Load]        read the project, list source files, read their bytes    per file, parallel
[P1  Decode]      UTF-16 text, line table                                   per file, parallel
[P2  Directives]  #If/#Const lines, the live line ranges                    per file, parallel
[P3  Scan]        tokens of the live lines, file-local name table           per file, parallel
[P4  Parse]       syntax tree                                               per file, parallel
[P5  Collect]     the file's declarations, locals included                  per file, parallel
   barrier
[P6  Declare]     names, symbols, types (native types and records laid      sequential, project order
                  out), Const and Enum values, Declare/Implements checks,
                  class graph, CompilerSupport and keyword types found
   barrier: tables frozen
[P7  Bind]        bound tree of one procedure and its local facts           per procedure, parallel
   barrier
[P7b Facts]       reachability, thread mode, which procedures can fail,     sequential
                  borrowed parameters, member numbers
   barrier
[P8  Lower]       lowered form of one procedure, cleanup inserted           per procedure, parallel
   barrier
[P9  Emit]        LLVM text of one source module                            per module, parallel
[P10 Backend]     clang per module (separate processes, object cache)       per module, parallel
[P11 Link]        lld-link: executable + PDB                                one process
```

Thirteen passes (P0-P11 and P7b). Every pass reads only what earlier passes
produced; none runs twice. After P6 the tables and trees are read-only, which
makes P7-P9 safe on many threads without locks. P7b exists because three
things P8 needs depend on other procedures' bodies: whether a callee can
fail, whether a callee keeps a `ByVal` argument without a copy, and whether
the program can ever have a second thread.

### 6.3 Source text and scanning

**Reading a file (P1).** VB6 reads the Windows code page; spec 4 adds UTF-8.
A UTF-8 byte-order mark means UTF-8. Otherwise a code page the project
declares (the project key `CodePage`, `lang-doc/project-files.md`) wins.
UTF-8 is decoded by shared source, the same on every system; only other code
pages go through `HostText.DecodeBytes`. Only when the project declares none: a whole
file that is valid UTF-8 is UTF-8, else the system's ANSI code page
(`HostText.SystemCodePage`). (A code-page file whose accented bytes happen to
form valid UTF-8 is thus read as VB6 reads it once the project names its code
page.) The text is decoded once into UTF-16 (the
program's and the IDE's `String` form, so positions need no conversion) with a
line-start table; a position is (file, UTF-16 offset); line and column are
worked out only for messages and debug records.

**Logical lines.** ` _` at the end of a line joins it to the next; a comment
ending in ` _` continues too (S2); a comment after the `_` is an error (S3).
`:` is a token, so `If c Then a: b` keeps its VB6 meaning.

**Tokens**: one array per file, 12 bytes each (`Kind` 2, `Flags` 2, `Start`
4, `Length` 4). A name's spelling is read from the text when needed. Rules,
each a scanner test: operator words need no space next to a bracket, number
or name (E8); `D` is an exponent letter (S11); names up to 255 characters,
letters outside ASCII allowed (S6, S7); `&H`, `&O`, `% & ! # @ $`, `&&` (spec
3.3); `#` starts a date literal only if the text to the next `#` on the line
reads as a date (`Put #1, , #1/1/2000#`). **Keywords are not reserved by the
scanner**: every word is `Word` plus a keyword number, and the parser decides
from position (S4: VB6 allows `Name`, `Line`, `Error`, `Step` and more as
names; spec 3.14).

**`#If` and `#Const` (P2)** work on whole lines, in the scan job of each file:
the ordinary scanner's tokens of a `#` line are parsed with the ordinary
expression parser and folded with the ordinary constant folder over
`Variant`-like constants, so `#If` has exactly the operators and conversions
of code. Numbers, text and dates written in the line are constants; `#Const`
names, project constants (`ConditionalConstants`) and supplied names are held
as in a `Variant`, and an undefined name is the `Integer` 0 held so (measured,
probe `directives`: `UNDEF & "x"` is `"0x"`, `UNDEF = "0"` True, `UNDEF = ""`
False; S8 only showed it is no error). Each directive line becomes one
`Directive` token and each dead range one `InactiveText` token, so the IDE can
grey them; the parser passes over both, and the scanner's faults inside dead
ranges are dropped. Every `#If`, `#ElseIf` and `#Const` is worked out, also in
a dead range, as VB6 does. Details: `lang-doc/language-details.md` section 6.

**Words that are new forms and may also be a program's own names** (spec
3.14). A valid VB6 program may declare `Sub Asm`, `Sub SyncLock`, `Sub
CallNew`, a variable `Native` or `Operator`. Each new form is recognised only
where no valid VB6 program can contain it:

- `Asm` on a line of its own inside a procedure starts a block only if a
  later line of the same procedure is `End Asm` (not valid VB6); the lines
  between become one `AsmText` token. Otherwise it is an ordinary statement.
- `SyncLock expr` starts a block only if a matching `End SyncLock` follows in
  the procedure; otherwise it is a call of a procedure named `SyncLock`.
- `CallNew P(args)` is parsed as one node; the binder decides: if a procedure
  named `CallNew` is visible by the lookup of 6.6, it is a call of it with
  the argument `P(args)`; otherwise it starts a thread.
- `Native Type`, `Operator … End Operator`, `Convert … End Convert`,
  `Literal … End Literal` and procedures inside a `Type` block are forms VB6
  cannot contain at all (3.13).

### 6.4 Parsing

The earlier parser rewrote `Select Case` into `If` chains, `With` into a hidden
variable and file statements into calls before types are known, which made
VB6's `Case` conversion impossible (30 of 68 measured `Select Case` tests
differ, C1). **Decided:** the tree says only what was written. One tree per
file in one array of 20-byte nodes (`Kind`, `Flags`, `FirstToken`,
`LastToken`, `FirstChild`, `ChildCount`), children in one `Long` array, made
bottom-up. Comments and continuation marks are tokens, so tree, tokens and
text reproduce the file exactly. Plain arrays of records cost nothing to
share once frozen; an object per node would cost an allocation and a count
each.

Expressions: a hand-written precedence parser with VB6's measured rules:
`^` is left-associative and a sign after `^` takes the rest of the `^` chain
(`2 ^ -1 ^ 2` is 0.5, E7); comparisons chain left to right (`1 = 1 = 1` is
False, E12); `Not` may follow any operator and takes everything to its right
that binds more tightly, stopping at `And`, `Or`, `Xor`, `Eqv`, `Imp` (E12);
`a(1)` is one `Index` node, resolved by the binder. Statements are
line-driven; blocks are matched with their closing lines; all VB6 forms are
accepted, including those listed as gaps in `compiler/Roadmap.md`.

**The parser never stops.** On an error it records a diagnostic, makes an
`Error` node for the rest of the logical line and goes on; a missing `End If`
is reported at the `If` and closed at the end of the procedure. The binder
treats `Error` as "type unknown" and reports nothing more about it.

### 6.5 Modules and names

A module is a symbol with its kind (`.bas`, `.cls`, `.frm`, `.ctl`), its
file, its options (`Option Base`, `Option Compare`, `Option Private Module`,
`DefType`) and its members; native types declared in it are members too.
Names are case-insensitive. Each file interns its names in P3 into a local
table; P6 merges them in project order into one `NameTable`, so `NameId`s are
the same in every build. ASCII case folding is plain; for other letters VB6's
exact rule is measured first (section 12) and kept as data in shared source,
never a locale call.

### 6.6 Symbols and lookup

One symbol table, 48-byte records: `Kind` (`Module`, `Class`, `Form`,
`Procedure`, `Property`, `Operator`, `Convert`, `Variable`, `Parameter`,
`Constant`, `EnumType`, `EnumMember`, `RecordType`, `NativeType`, `Field`,
`Declare`, `Event`, `Label`, `Library`), `Flags`, `Name`, `Type`, `Owner`,
`File`, `Node`, `Detail` (index into a kind-specific table), `NextInScope`.
Locals are collected in P5: in VB6 a local exists from the start of its
procedure and `Dim` does nothing when passed (S1), so the type table is
complete before P7 and a use before the `Dim` line is refused by position.

Lookup (VB6, S14, spec 3.14), first level that has the name wins:

1. the procedure (parameters, locals, labels, the function's own name);
2. the module (inside a native-type block, the block first);
3. the project (public members of its modules, then module names);
4. the standard library;
5. names the compiler supplies (`IS_IN_IDE`, `ManyThreads`,
   `OptionCompare`).

Level 3 before 4 and 5 makes spec 3.14 work. Each level is a hash index built
in P6 and frozen; a lookup is at most five probes. Two public names of the
same spelling in two modules are "Ambiguous name detected" when used
unqualified.

### 6.7 Types

One `TypeTable`; a type is a `TypeId` (`Long`), interned, so two values have
the same type exactly when their ids are equal. Record of 32 bytes:

| Field | Meaning |
|---|---|
| `Kind` | core kinds (`Boolean`, `Byte`, `Integer`, `Long`, `LongLong`, `LongPtr`, `Single`, `Double`), `Enum`, `Record`, `FixedText` (`String * n`), `InlineArray`, `Native` (a native type, with its block's symbol, and for `Option Bits n` its width n), `Class`, `Interface`, `Error` (unknown, after a reported error) |
| `Element` | element type of a native type with `Option Element` or an inline array |
| `Rank` (`Long`) | dimensions of an array; no limit but memory |
| `Symbol` | the declaring symbol |
| `Size` (`Whole`), `Align` | from the layout of 7.6; 64-bit, so a record or fixed array may exceed 4 GB (spec 4) |

`String`, `Variant`, arrays, objects, `Currency` and `Date` are `Native` with
the library's block. Every type a program can name is made in P5 and P6;
expressions make none, so the table is frozen before P7. Layout is done in P6
in dependency order; a field that contains its record again inline is found
by a depth-first walk and given the type `Link` with that record as element
(spec 3.1, 7.6). Until `Link` exists (S9) such a record is refused with
"self-referencing types are not supported yet".

### 6.8 The kind of whole-number arithmetic

`i + i` with two `Integer`s is worked out in 64 bits, but VB6's kind of the
result is `Integer`, and `Hex(i - 2)` must show `FFFF` (E9). The bound tree
gives such an operation the kind `Integer` with the flag `Wide64`. Given to a
variable or parameter of a declared type it is converted with a range check
(error 6); given to a `Variant`, or to a function whose answer depends on the
kind (`Hex`), it takes VB6's kind if the value fits, else the next wider of
`Byte`, `Integer`, `Long`, `LongLong` (`NarrowestKind`, a short chain of
compares, emitted only where the kind is used). A result beyond 64 bits in a
`Variant` becomes a `Double` (spec 3.11), not error 6.

**Intermediates between typed values** (spec 3.11, "Intermediate results
between typed values"; `OperatorRules` answers `OverflowExact128`): a
whole-number intermediate beyond 64 bits goes on exactly in 128 bits, and only
the final value must fit where it is stored (error 6 at the store). An
intermediate beyond 128 bits is error 6 when the final value goes into a
whole-number kind; when it goes into a `Single`, a `Double` or a `Variant`,
the 128-bit path converts it to the nearest `Double` and goes on in `Double`
(spec 3.11, "What still fails"). The binder knows the destination and passes
it to the lowering. So with `LongLong` variables
`r = (a * b) \ c` is right when `a * b` is beyond 64 bits but the quotient
fits `r`.

The lowering uses the narrowest width that gives the same answer (spec 3.11):
a single `Long` operation stored into a `Long` uses the 32-bit overflow
intrinsic, because if it overflows the 64-bit answer does not fit a `Long`
either; chains such as `L = I * 1000 + J` stay in 64 bits with one range
check at the store. Each 64-bit operation of a chain uses LLVM's overflow
intrinsic (`llvm.sadd/ssub/smul.with.overflow.i64`). Code whose values stay
within 64 bits runs the same instructions as before: the branch on the
overflow flag was there already for error 6.

**The 128-bit path.** Each overflow site branches to its own cold entry, which
carries in every value the expression has already worked out (operands, call
results, converted operands: they are never worked out again, spec 3.13), and
the overflowed operation's exact 128-bit result. From that site the rest of
the expression is emitted in its 128-bit form; an operand not yet worked out
at that point is worked out there, once, in the same left-to-right order. A
128-bit value is two `i64` halves. The path uses only the library's 64-bit
pieces (2.5), never an `i128` `sdiv`, `srem`, `mul` with overflow or a
conversion, which LLVM turns into C-library calls (6.16):

- `+` and `-`: add and subtract with carry; error 6 when the result does not
  fit 128 bits.
- `*`: on the magnitudes, the sign applied afterwards. The 64 × 64 → 128
  products of the halves use `MulHigh` (signed, one `imul`) with the sign
  correction that gives the unsigned high half (add the other factor when a
  factor's top bit is set), and `UnsignedLess` for the carries; a nonzero
  product of the two high halves, a carry out of the top, a magnitude above
  2^127, or 2^127 for a non-negative result is error 6 (2^127 is allowed
  only for a negative result).
- `\` and `Mod`: a long division on the magnitudes that never fails while the
  quotient fits 128 bits. With a divisor below 2^64: the high half is divided
  first, then the remainder and the low half, each step by `Div128` in its
  unsigned form (`div`), whose quotient always fits because the remainder is
  below the divisor; with a larger divisor: shift and subtract, at most 64
  steps (the quotient is below 2^64). The quotient takes the sign of the
  operands, the remainder that of the dividend (VB6's `Mod`); a divisor of 0
  is error 11; only -2^127 `\` -1 does not fit (error 6). `Div128`'s own
  in-range check (6.16) is not used here.
- The minus sign: two's complement on the halves; -(-2^127) is error 6.
- `\`, `Mod` and the logical operators on a `Single`, `Double`, `Currency`,
  `Decimal` or text operand (spec 3.11): the value is rounded to even into
  128 bits (a library routine from the IEEE bits: exponent, mantissa and a
  shift; `Currency`, `Decimal` and `Date` always fit). A `Single` or
  `Double` beyond 128 bits gives, for `Mod`, the exact remainder of the
  floating-point value (library code, no `frem`, 6.16) and, for `\`, the
  exact quotient cut towards zero, then rounded to the nearest `Double`
  (multi-precision library code on the IEEE bits); a divisor that rounds to
  0 is error 11; the logical operators give error 6
  (`OperatorRules`: `FloatWhenBeyond128`).

Where a 128-bit intermediate goes (spec 3.11, "Intermediate results between
typed values"):

- **another whole-number operation or a logical operator**: it goes on in 128
  bits (`And`, `Or`, `Xor`, `Eqv`, `Imp`, `Not` on the two halves);
- **a comparison**: it is compared exactly in 128 bits with the other operand
  (sign-extended, or converted as the comparison's kind says), and never
  fails: `If a * b > c` is not a store;
- **a `Single` or `Double` operand, `/`, `^`, or a conversion to `Single` or
  `Double`**: it is rounded once, correctly, to that kind (a library routine
  from the halves with a sticky bit; never `sitofp` on `i128`);
- **a `Currency` or `Decimal` operand**: the operation is done in `Decimal`
  when the value fits 96 bits, otherwise in `Double` (spec 3.11's table);
  **a `Date` operand**: in `Double`;
- **a conversion to a declared kind** (`CCur`, `CDate`, `CBool`, `CInt`, …):
  the conversion checks the range of that kind (error 6), as a store does;
- **a `Variant` operand** (`l * l2 + V`): it becomes the nearest `Double`
  first, as every result beyond 64 bits does beside a `Variant`;
- **a store**: into a variable, a field, an array element or a `ByVal`
  parameter of a whole-number kind, and the bounds of a `For`: one range
  check of the final value (error 6). Into a `Variant`, into a parameter of a
  kind-dependent function (`Hex`), or turned into text (`&`, `CStr`): the
  value takes `NarrowestKind`, and beyond 64 bits it is the nearest
  `Double`.

The folder (6.10) and the library's run-time routines give the same answers
on the same pieces; the gate "Whole agrees" grows a 128-bit part with them.

**In a `Variant` operation** (an operand held in a `Variant`, 7.4), each
operation is its own result: beyond 64 bits it becomes a `Double` (spec 3.11)
and nothing runs in 128 bits; `OperatorRules` answers `OverflowToDouble`. A
rounded operand (`V(1E+19) Mod 7`) is still carried in 128 bits, so the
operation itself does not fail.

**The other kinds** (spec 3.11, "The same rule for every kind"; the answers
`OverflowToDouble` and `OverflowToDecimal`). The same pattern, a test that
exists anyway and a cold path only after an overflow, in every form:

- **`Single`**: the SSE operation gives infinity on overflow, and the result
  is tested after each operation anyway (7.2: VB6 never produces infinity).
  The cold path redoes that one operation in `Double` from the same operands
  (already worked out, never again) and goes on in `Double`; a `Double` that
  overflows there is error 6. Stored into a `Single`, the final value is
  range-checked (NUMBERS.md N4's limit).
- **`Date`**: a `Date` result is tested against the range of years 100 to
  9999 after each operation (7.2); out of range it is kept as the `Double` it
  already is, and only a store into a `Date` checks the range.
- **`Currency`**: the 64-bit add, subtract or `MulHigh`/`Div128` multiply of
  7.2 already tests for overflow; on overflow the library's `Currency`
  operation redoes it in `Decimal` (96-bit integer and scale 4, exact) and
  the calculation goes on in `Decimal`; beyond 96 bits it becomes a `Double`.
  Stored into a `Currency`, the final value is range-checked.
- **`Decimal`**: the library's `Decimal` operations test the 96-bit limit
  already; beyond it the result becomes the nearest `Double`.
- **`Double`** and `^`: error 6, as in VB6; no larger kind exists.

These are library routines and the compiler's inline tests; none needs a
C-library call (6.16). The constant folder (6.10) gives the same answers with
`SoftFloat` and `Whole`.

### 6.9 One rule table, and exact constants

In the earlier compiler the rule "what kind does `a + b` have and how are the operands
converted" lives in five places that disagree. **Decided:** one module,
`OperatorRules` (`std-lib\src\portable\`), answers for each operator, pair of
kinds and compare mode: the result kind, the kind both operands are converted
to, the method (`IntegerChecked64`, `DoubleIEEE`, `TextJoin`, `TextCompare`,
`CurrencyScaled`, `DecimalExact`, `VariantDynamic`, …) and whether it widens
(spec 3.10, 3.11); and `ConversionRule(From, To)`: allowed, can fail, which
errors. It is written in the shared-source profile (only `Enum`s, records and
`Select Case`), is part of the library (and so of every program, the
compiler included), and is also listed in the `.vbp` for the seed. It
is read by the binder, the constant folder (declarations, statements, `#If`)
and the library's `Variant` operations.

**Its interface** (built in S2; gate `std-lib\tests\operator-rules`):

- `OperatorRule(Operation, LeftKind, LeftForm, RightKind, RightForm, Mode)
  As OperatorAnswer`. `LeftKind` is `KindNone` for `Not` and the minus sign.
  The kinds are VB6's types, `LongLong`, `LongPtr`, `Variant` (declared),
  `Empty`, `Null`, `Object`, `ErrorValue` (VB6's `CVErr` value) and `Error`
  (unknown, after a reported error, 6.7). **Each operand also has a form**,
  `FormTyped`, `FormConstant` or `FormInVariant`, because the pair of kinds
  does not decide the answer: a whole-number result beyond 64 bits becomes a
  `Double` only in a `Variant` (spec 3.11); a divisor of 0 held in a `Variant`
  is error 6, not 11 (N2); and a comparison of text with a number follows
  rule 1, 2, 3 or 5 of N3 by where each operand comes from.
- `OperatorAnswer`: `Allowed` and `BuildError` (refused when the program is
  built); `ResultKind`; `ConvertTo`, the kind both operands are converted to;
  `Method`; `Wide64` (6.8); `Overflow`, what a result that does not fit
  does: `OverflowError` (error 6 when the statement runs, a build error in a
  declaration, 6.10: a `Double` result), `OverflowToDouble` (it becomes a
  `Double`: a `Single`, `Date` or `Decimal` result in every form, typed,
  constant or in a `Variant`, and a whole result beyond 64 bits with an
  operand in a `Variant`), `OverflowToDecimal` (a `Currency` result becomes a
  `Decimal` while it fits 96 bits, then a `Double`) or `OverflowExact128` (a
  whole-number intermediate between typed values or constants goes on in 128
  bits, 6.8), all by spec 3.11 "The same rule for every kind";
  `FloatWhenBeyond128` (`\` and `Mod` with a `Single`, `Double` or text
  operand beyond 128 bits work on the floating-point value, 6.8; otherwise
  such an operand is error 6); `TextMode`, the compare mode the
  method uses for text; `ZeroDivisorError`; `AlwaysFails`, an error the
  operation always raises when it runs.
- `ConversionRule(FromKind, TargetKind) As ConversionAnswer`: `Allowed`,
  `BuildError`, `Method`, `Errors` (the set of run-time errors it can raise:
  6, 13, 91, 94, 424, 438) and `AlwaysFails`.
- `NarrowestKind(Value As Whole, Kind)`: the kind a widened whole-number
  result takes where no variable gives it one (6.8).

**The form travels with a `Variant` operation.** For an operand that is a
declared `Variant` the binder gets `MethodVariantDynamic`, and the answer is
found when the program runs, by the library asking `OperatorRule` with what
the `Variant` holds and `FormInVariant`. The other operand's form is known
only to the binder: `V = S` with `S` a declared `String` follows N3 rule 1,
`V = W` with two `Variant`s rule 3. So the binder passes the static form of
the operand that is not a `Variant` (typed or constant) to the library's
`Variant` operation, as an argument of its call or by choosing the exact
mixed operator of 3.6 (`Variant = String`), and the library passes it on to
`OperatorRule`.

**A Boolean beside text follows the regional words** (NUMBERS.md "A Boolean
beside text"). In N3 rule 1 VB6 writes a `Boolean` as the regional word for
True or False ("Sand" on a Danish machine) although `CStr(True)` is "True";
in rule 2 it reads the text with those words. The answers say so with their
own methods, `MethodTextCompareLocalBoolean` and
`MethodCompareTextAsLocalBoolean`, so the library's comparison does not turn
the `Boolean` into text through `ConversionRule(Boolean, String)` (which is
`CStr`'s "True"); it uses the regional words from
`HostText.RegionalSettings` in the compiler and the operating system's
locale at run time (8.4).

The *values* have two implementations: the compiler's exact routines and the
library's run-time code. The seed cannot link the library, and VB6's own
floating point rounds twice (x87, RB1: about 2 results in 10,000 differ from
SSE2 in the last bit; forcing 53-bit precision changed nothing) and stops
with error 6 or 11 where shared source cannot catch it. So:

**`SoftFloat`** (`std-lib\src\portable\SoftFloat.bas`, shared like
`OperatorRules`) works on IEEE `Single` and `Double` values held as bits in a
`Whole` (the library's `WholeArithmetic` in UBE builds, the VB6 host's in
the seed, 5.6), from integer mantissas and exponents, and gives the bits SSE2 gives
(spec 4: correct rounding, round to nearest even, subnormals kept: no
flush-to-zero, no denormals-are-zero):

- add, subtract, multiply, divide, compare, negate; `\`, `Mod` and the logical
  operators' rounding to whole numbers;
- conversions: whole number to and from `Single` and `Double` (round to
  even), `Single` to and from `Double`, `Double` to and from `Currency` (VB6's
  rounding of the scaled value), `Date` (a `Double`), `Decimal` (96-bit
  integer and scale, exact);
- decimal text to binary for literals and binary to decimal text for
  messages and `CStr` of constants, exact multi-precision on `Long` arrays
  with 15-bit limbs so no intermediate leaves the `Long` range. A decimal
  literal, and text converted at run time, give the nearest `Double`.
  VB6 does not always (`lang-doc/conversion-table.md`); spec 4's rule covers
  arithmetic, not this conversion, so it is a deliberate difference with its own line in spec 4;
- `^`: one algorithm, defined as a fixed sequence of IEEE basic operations
  (for a whole exponent, repeated squaring carried in double-double
  intermediates, each a pair of `Double`s built from the same basic
  operations, so the error stays within 1 unit in the last place even for
  large exponents; a fixed reduction and polynomial built from `+`, `-`, `*`,
  `/` and square root otherwise). The range is handled explicitly:
  - the binary exponent is kept apart: the base is scaled into [1, 2) and
    the power of 2 is carried as a separate whole number, applied once at the
    end. Each intermediate (the running square and the running product) is a
    double-double mantissa in [1, 2) plus its own whole binary exponent,
    which includes the base's exponent: after every squaring and every
    multiplication the mantissa is renormalised into [1, 2) and the
    exponents are added. A product such as `e·n` is never formed apart. Each
    intermediate is a power of the base, so for a base below 1 every
    exponent only falls and for a base above 1 it only rises, and the result
    is never further from 1 than any factor in it. An exponent is therefore
    saturated at ±4,096: past that the result is certain to overflow or to
    round to 0, and the counter never passes 64 bits. So no intermediate
    overflows or becomes subnormal, the Veltkamp
    split (multiplying by 2^27 + 1) never meets an operand above about 2^996,
    and the low halves keep their accuracy;
  - for a negative exponent the reciprocal of the scaled base is taken
    first, in double-double, and then raised to `|n|`, so a result that is a
    representable subnormal comes out as one (`10 ^ -310` is not 0);
  - the final scaling rounds once, correctly, into the normal or subnormal
    range, or gives VB6's error 6 on overflow.
  - three ranges are decided before the double-double steps, because the
    steps would leave the range where each basic operation is exact (the
    2^-500 and 2^64 rules were found by the floating-point gate, the 2^31
    rule by a prototype before it, 2026-12-07; record
    `std-lib\tests\soft-float\README.md`): a whole exponent of 2^31 or more
    in size goes the way of a fractional one (repeated squaring doubles the
    relative error with each squaring, about 2^-104 times 2^31 at most); an
    exponent below 2^-500 in size gives 1 (the intermediates would be
    subnormal); an exponent of 2^64 or more gives 1 when x is 1 and otherwise
    overflow or 0 by the signs of ln x and y (the Veltkamp split of y would
    overflow above about 2^996).

  The floating-point gate includes whole exponents up to ±1,100 and beyond,
  bases near 2^996 and above, and results in and near the subnormal range.
  Each basic operation is correctly rounded both in software and in SSE2, so
  the same sequence gives the same bits in both, provided neither side
  changes the sequence: these library routines, their `SoftFloat` twins and
  all code the compiler emits carry no fast-math flags and no
  floating-point contraction (LLVM `contract`, `-ffp-contract=off`), so LLVM
  never fuses a multiply and an add into an FMA (ARM64 has one) or
  reassociates. `SoftFloat.Power`
  runs it for the folder; the library's run-time `^` runs the same sequence
  on SSE2 at machine speed. VB6 folds `^` in a `Const`, so a `Const` and the
  same expression at run time must agree bit for bit; the agreement test
  checks it. `Exp`, `Log`, `Sin`, `Cos`, `Tan` and `Atn` are library code
  built the same way (VB6 does not fold them); `Sqr` is the `sqrtsd`
  instruction, correctly rounded. **Accuracy:** `^` and these functions are
  not correctly rounded (no IEEE rule requires it, and VB6's x87 versions are
  not either); UBE's algorithms are made accurate to within 1 unit in the
  last place, which the floating-point gate checks against an exact
  multi-precision evaluation (the 15-bit-limb routines above) on 100,000
  arguments per function. Their results may differ from VB6's by more than
  the last bit of an arithmetic operation; this is a difference that needs a
  line in spec 4 ("Deliberate differences") and has its own acceptance rule in the comparison suite
  (9.2);
- VB6's errors 6 and 11 reported as results, not raised.

`Currency` folding uses `Whole` (128-bit products through 64-bit halves).
The library's run-time `Single` and `Double` arithmetic is the SSE2
instructions, with `MXCSR` at its Windows default (round to nearest, no FTZ,
no DAZ), which the process start checks.

**The agreement test** (generated) covers every operator, every pair of
kinds and edge values (0, -1, the limits of each kind, NaN and infinities
where they can arise, ties at .5, subnormals) and compares three answers,
value and error number: the folded constant, the inline code the compiler
emits and the library routine; constant `CStr` must equal the library's
run-time `CStr` (`VarBstrFromR8` on Windows, 8.4). The oracle for single
operations is SSE2 itself: 64-bit PowerShell's `[double]` and `[single]`
arithmetic runs on SSE2, so the floating-point gate needs no UBE program and
runs from S2. 32-bit PowerShell runs .NET on the x87, so the gate checks
`[Environment]::Is64BitProcess` and refuses to run otherwise. Its budget: 1,000,000 random pairs per operation in at most 10 minutes
through the VB6 host's `Whole` (78-609 ns per `Whole` operation, RB-Whole).
Measured 2026-12-07 on the VB6 machine: 150-790 ns per `Whole` operation, 14
to 19 microseconds per case of `+ - * /`, so the budget holds; the whole gate
took 325 s (record `std-lib\tests\soft-float\README.md`).

### 6.10 Constant folding and build-time errors

VB6 refuses a wrong constant value only in a `Const`, an `Optional` default
and an `Enum` value; elsewhere the same expression fails when the statement
runs (`EXPRESSIONS.md`). **Decided:** the folder works on `ConstantValue`
records (a kind and a `Whole`, the IEEE bits in a `Whole`, or a `String`).

- **In a declaration** (`Const`, `Optional`, `Enum`, `#Const`, `#If`): a
  failure is a build error with VB6's message ("Overflow", "Division by zero",
  "Type mismatch", "Invalid procedure call or argument"). Spec 3.10 applies
  to `+`, `-`, `*`, `/`, `\`, `Mod` and the minus sign: an overflowing
  whole-number result widens (to `LongLong`, then `Double`), a `Single` to
  `Double` (`3E+38! / 0.1!`), and by spec 3.11's table a `Date` and a
  `Decimal` to `Double` and a `Currency` to `Decimal`, then `Double`. Only a
  `Double` result beyond the largest `Double` (`^` included) is "Overflow".
  The declared type still sets the limit.
- **128-bit intermediates** (spec 3.10, 3.11, `OverflowExact128`): the folder
  works a whole-number intermediate beyond 64 bits out exactly in 128 bits,
  in a declaration and in a statement alike, with the operations and
  consumers of 6.8 (comparisons exact, conversion to `Single` or `Double`
  rounded once). Only the final value is checked against its target; an
  untyped `Const` whose whole-number value is beyond `LongLong` becomes the
  nearest `Double` (3.10). An intermediate beyond 128 bits fails with error
  6 ("Overflow") when the target is a whole-number kind, and becomes the
  nearest `Double` when the target is a `Single`, a `Double`, a `Variant`
  or an untyped `Const`. A logical operator on a value beyond 128 bits
  always fails,
  while `\` and `Mod` on a `Single` or `Double` beyond 128 bits are worked
  out on the floating-point value with `SoftFloat` (6.9): a `Double` with
  `DoubleWholeDivide` and `DoubleWholeModulo`, a `Single` (from 2^127 in
  size, where `SingleToWholePair` gives error 6) first widened with
  `SingleToDouble`, which is exact. The seed's
  `Whole` holds a `Decimal` of 96 bits, the UBE build's a `LongLong`, so
  neither holds 128 bits: a 128-bit value is a record of two `Whole`s, the
  high half signed and the low half as 64 raw bits, with add, subtract,
  multiply (on 32-bit pieces, as `WholeMultiply`), divide and compare written
  in shared source on `Whole`'s operations and shifts. Both builds fold the
  same way, and the results are checked against PowerShell's `[bigint]` like
  `Whole` itself (gate "Whole agrees"). It is built with the constant folder
  (S2 work item 3).
- **In a statement**: a failing operation is not folded; the statement raises
  the error when it runs, and the compiler warns ("This statement always
  fails with error 6"). A warning changes nothing and can be switched off.
- **Text and regional settings** (E10, N1): in declarations, with the
  settings read once per build (`HostText.RegionalSettings`; whether VB6 uses
  the building machine's settings is measured, section 12); in statements
  never folded.

### 6.11 The bound tree (P7)

Every name points to a symbol; every value has a `TypeId`; every implicit
conversion is an explicit `Convert` node with its rule or its library
`Convert`; every operator on a native type points to the library or program
operator it uses; `a(1)` is resolved to `ArrayElement` (an index hook),
`Call`, `PropertyGet` or `DefaultMemberCall`; `Select Case`, `With`, `For`,
`For Each`, the file statements and `Print #` keep their own kinds. One tree
per procedure in an array of 32-byte records (`Kind`, `Flags` such as
`Wide64`, `MayFail`, `IsLValue`, `Type`, `Syntax`, three operands,
`Constant`, `Rule`). `Select Case` holds the tested value's type T; each
`Case` item has a `Convert` to T when T is not `Variant` (C1).

P7 also records each procedure's **local facts** for P7b: what it calls
(direct, interface, late by member number), its frame size, whether it uses
`CallNew` or `AddressOf`, for each `ByVal` parameter of a type with
`Value_Copy` whether the body assigns it, passes it `ByRef` or takes its
`StrPtr` or `VarPtr`, and **whether its own body can make it fail** (6.13):
the flow analysis of `On Error` states is done here, on the bound tree,
because P7b publishes it.

### 6.12 Whole-program facts (P7b)

1. **Reachability** from `Main`: direct calls; for an interface call, every
   class that implements it; for a class that can be created, its
   `Class_Initialize`, `Class_Terminate`, event handlers and, if any late call
   is reachable, all its public members. `AddressOf` and `CallNew` targets
   are roots.
2. **The thread mode** (7.10): many-thread mode if any reachable procedure
   uses `CallNew`, `AddressOf` or `EnterWithContext`, or is exported with
   `UBE_Export` (each is a way in from another thread, 2.6); otherwise
   single-thread mode. Reachability for this starts at `Main` and does not
   count the library's own entries: the process entry (`UbeStart`, whose
   `EnterWithContext` enters `Main`), the names LLVM calls by itself
   (`memcpy` and kin, `__chkstk`) and data exports (`_fltused`). Only an
   export or an `EnterWithContext` reachable from the program's code, or from
   library code the program calls, counts. The constant
   `ManyThreads` gives it to library and program code.
3. **Which procedures can fail** (6.13).
4. **Borrowed parameters** (3.4).
5. **Late-bound member numbers**: every public member name of every class
   gets a program-wide number, in `NameId` order.

The class graph and the cycle-capable classes depend only on declarations and
are made in P6. Unreachable procedures are still bound, lowered and emitted,
so a module's LLVM text does not depend on the program using it (the object
cache stays useful); the linker drops them (`/opt:ref`).

### 6.13 Silent errors, the calling convention and the error dispatch

Spec 3.4: a failure abandons the rest of its statement (nothing more worked
out, nothing stored, no later call made); execution continues with the next
statement or at an enabled `On Error GoTo` label; a failed condition is
False; a failed `While` or `Until` ends its loop; a block whose opening line
fails is skipped; `Err.Raise` goes to the nearest active handler; a failure
inside a running handler abandons the statement and the handler goes on.
Errors are the normal way to learn that `CLng(s)` did not work, so the
failure path must be cheap too.

#### The calling convention

Options were zero-cost exceptions (thousands of cycles per failure, a landing
pad per statement, unwinding through Windows frames in callbacks), a flag in
the context tested after every call (a load and a test per call), or a status
bit in a register. **Decided: the bit.**

- Every UBE procedure takes the thread context as a hidden first parameter
  (`RCX` on Windows x64), then `Me` for methods, then its parameters.
  `ByRef` parameters are addresses.
- A procedure that can fail returns `{ T, i1 }`, a `Sub` that can fail
  returns `i1`: the **failed** bit. Measured (L1): `{ i32, i1 }` returns in
  `EAX` and `DL`, `{ double, i1 }` in `XMM0` and `AL`. Larger results go
  through a hidden result pointer with the bit in `AL`. A procedure that
  cannot fail returns its result alone. Underneath is the platform
  convention (x64 Windows; System V elsewhere).
- **A procedure can fail** when it needs a stack check (it calls anything, or
  its frame is over 4 KiB: error 28), or when its body can reach `Err.Raise`
  or `Error n` in a state that leaves the procedure (below). A leaf without
  either cannot fail and its callers test nothing.
- **Every `Declare` call site has a failure edge**: binding can fail (48, 53,
  453), the stack check before it can fail (28), and a boundary hook can fail
  (14, or 5 for a damaged guard after an ANSI copy, 7.3). The callee itself
  never "fails" in the UBE sense; `Err.LastDllError` is saved after the call.
- `AddressOf` procedures are entered through a per-signature adapter (8.2).

#### Where a failure goes

Every instruction that can fail has a failure block:

```
  %r = call { i32, i1 } @Module.F(ptr %ctx, i32 %a)
  %failed = extractvalue { i32, i1 } %r, 1
  br i1 %failed, label %statement.17.failed, label %continue, !prof !cold
```

It releases the statement's temporaries alive at that point, then goes to the
statement's failure destination: for a condition (`If`, `ElseIf`, `While`,
`Until`, a `Case` item), where False goes; for a block's opening line (`For`,
`For Each`, `Select Case`, `SyncLock`, and `With`; spec 3.4),
after the block; for a failing `Next` (the counter's step overflows), after
the loop (VB6's behaviour is probed first, section 12); otherwise the next
statement. In a procedure with error slots (below) it first goes to the
dispatch.

#### The error state of a procedure

VB6 distinguishes an **enabled** handler (set by the latest `On Error`
statement) from an **active** one (running because it took an error).
Measured (RUNTIME-ERRORS-FILES.md section 9, cases C1-C9; SC-N1): inside a
running handler, `On Error Resume Next`, `On Error GoTo H2` and `On Error GoTo
0` change nothing about where the next raise goes (it leaves the procedure);
only `On Error GoTo -1`, `Resume` or the end of the procedure ends the active
state; after `On Error GoTo -1`, `On Error GoTo H2` catches the next error.

**Decided.** A procedure that contains any `On Error` or `Resume` statement
has two frame slots: **Setting** (`None`, `ResumeNext`, or `Handler` with the
label's number) and **Active** (a handler is running), plus the failed
statement's number for `Resume`. A procedure without any such statement has
neither: its failures continue with the next statement, and `Err.Raise` leaves
it.

| Event | Active | Setting `Handler` | Setting `ResumeNext` | Setting `None` |
|---|---|---|---|---|
| A statement fails | the handler goes on with its next statement (spec 3.4) | store the statement number, set Active, reset the `WasError` flag, jump to the label | next statement (or False, or skip the block) | the same |
| `Err.Raise n`, `Error n` (after recording) | leave the procedure | as a failed statement: to the handler | next statement | leave the procedure |

| Statement | Effect |
|---|---|
| `On Error GoTo label`, `On Error Resume Next`, `On Error GoTo 0` | clear `Err` and the flag; set Setting. Active is unchanged: inside a running handler the new setting waits until the handler ends. |
| `On Error GoTo -1` | clear `Err` and the flag; clear Active. Setting is unchanged, so a setting made earlier inside the handler now applies. |
| `Resume`, `Resume Next`, `Resume label` | clear `Err`; clear Active; jump through a `switch` on the stored statement number (only statements that can fail are cases). Outside a running handler: VB6's error (documented as 20, "Resume without error"; probed, section 12). |
| leaving the procedure (`Exit`, `End Sub`) | ends everything; `Err` is not cleared (spec 8) |

"Leave the procedure" runs its cleanup and returns with the failed bit set;
the return value is undefined and never read. This is how a handler that
cleans up under `On Error Resume Next` and then raises passes the error on:
the raise happens while Active, so it leaves, as in VB6 (C3).

Where the lowering can see the state at a statement by following the flow,
it branches directly; elsewhere it reads the slots. P7's flow analysis
(6.11) decides "can fail": an `Err.Raise` or `Error` reachable where Active
may be set, or where Setting may be `None`, makes the procedure able to fail.

**The rest:** `WasError` loads the flag and clears it (two instructions).
`Erl`: in a procedure with line numbers each failure block stores its line.
`Err.Raise n` checks `n` as VB6 does (error 5 for 0 and for 65536 to
2147483647, error 6 outside a `Long`; RUNTIME-ERRORS-FILES.md 7). Recording
an error stores only the number (and `Erl`), never allocates;
`Err.Description` makes VB6's text when read.

**Special places:**

| Where | What happens |
|---|---|
| `Class_Initialize` | `New` fails with its error; the object is freed without `Class_Terminate` (V7) |
| `Class_Terminate` | the statement that released the object fails with error 40040, after the release, which stays done (V6, by rule 1); the release reports it through the context's release-failure bit, tested after the release (3.4, 7.7) |
| an event handler | the `RaiseEvent` statement fails with the handler's error; later handlers are not called (VB6 ends the process, RF13; a deliberate difference, spec 4) |
| a `Property Get` in an expression | the statement fails |
| an `AddressOf` callback | the adapter drops the failure; foreign code sees 0; `Err` keeps the error |
| a worker's entry procedure | `lang-doc/threading.md`, "When a worker fails" |

Cost on success: one test and an untaken branch after each call that can fail
and each check VB6 also makes; no tables, no unwinding.

### 6.14 Order of work, operand ownership and cleanup

**Order** (spec 3.13). The lowering visits operands strictly left to right,
each once, into a temporary; converting an operand is part of working it out
(E6: `t + F(1)` with `t = "abc"` fails before `F` is called; recorded for the
spec in section 4). Exceptions, each one place in the lowering: `For` works out end,
step, start, then sets the counter; a member call works out the arguments,
then reads the object and checks `Nothing` (error 91; E4, E5); `Select Case`
works out its value once and stops at the first matching line, items left to
right, both ends of a `To` lower first (C1). An assignment works out the
place, then the value, then checks the place again and stores (E14, V3:
`A(1) = G()` where `G` does `ReDim A(5)` stores into the new array). Nothing
later moves a call or a visible store.

**Operand ownership.** An operand of a type with `Value_Copy` (strings,
objects, `Variant`s, arrays, links) is read into a temporary that owns it (a
copy or a count), unless the lowering proves no user code runs between the
read and the operand's last use (no call, property, default member, or
release that could run a `Class_Terminate`). Without this, `s & F(s)` where
`F` assigns its `ByRef` parameter would use a freed block (RS3). A method
called on an object **holds a count on it for the call** when the object is
read from a global, a module variable, a `Static`, a field, an element, a
`ByRef` parameter, a `CallNew` cell, or a local that is also passed `ByRef`
in the same statement (`x.M x`, where `M` does `Set p = Nothing`, would free
the object while `M` runs). VB6 keeps such an object alive until the
statement ends (RS3). Only a call on `Me`, on a temporary, or on a plain local
that the statement does not also pass `ByRef` needs no count.

**Cleanup.** Owning temporaries (values with hooks, array locks, `With`
references, `SyncLock`s) are released on every path out of their statement:
success, failure, `Exit`, `GoTo`, `Resume`. Each procedure has one cleanup
block for its locals, used by every return path including `Err.Raise`: it
ends values with hooks in reverse order of declaration (V6), releases array
locks and `SyncLock`s still held, and returns. Cleanup never fails: the
procedures it calls cannot fail (3.4) and run from the reserved part of the
stack margin (7.9).

**Tests.** The probes of `ORDER-AND-CALLS.md` (E3, E4, E5, E14) and C1 with
tracing functions; one probe per silent-error rule and per row of the two
tables above, including C1-C9 of RUNTIME-ERRORS-FILES.md 9 with UBE's expected
lines (the silent-failure rows differ from VB6 by spec 3.4); the ownership
cases; `Resume`, `Erl` and the special places; all at levels 0 and 2 with
identical output.

### 6.15 The lowered form (P8)

Options were bound tree straight to LLVM text (the earlier compiler: a 650-line failure
dispatcher and checks spread over ten emitter modules) or a control-flow form
where VB6's meaning becomes plain steps once. **Decided: the control-flow
form.** Per procedure: temporaries and locals (`TypeId`, kind, needs
cleanup); blocks of 32-byte instructions (`Op`, `Flags`, `Type`, `Result`,
three operands, `FailBlock`, `Statement`) each ending in one jump, branch or
return; and a statement table (span, first block, next-statement block,
line). Not SSA: locals and temporaries are memory slots, which LLVM's `mem2reg`
turns into registers.

The ops are core operations (`Load`, `Store`, `AddChecked64`, `Convert`,
`CallUbe`, `CallForeign`, `Poll`, `Raise`, …) plus `CallHook(type, hook)`
for every native-type hook and the generic `StoreShared` of 3.11 (the atomic
or striped store into a shared place; the memory a hook then frees is retired
by the allocator, not by the lowering). What happens here and only here: order of evaluation; silent errors and
failure edges; `Select Case`; `For` (end, step, start); `For Each` and `With`
locks; `Exit` forms including `Exit Loop` (to after the outermost loop of the
procedure, spec 3.12); `GoTo`, `GoSub`/`Return` (7.9), `On … GoTo`; `On
Error`, `Resume`, `Erl`; `SyncLock` enter and leave on every exit; in
many-thread mode a poll at every backward jump (loop back-edges and backward
`GoTo`, `Resume`, `GoSub`/`Return`, `On … GoTo`); moving large locals and
temporaries to the heap (7.9); cleanup. Then two small passes: removing
unreachable blocks and failure edges of instructions proven not to fail.
`/dump:lowered` prints it for tests.

### 6.16 LLVM emission

**LLVM text, run out of process.** LLVM's C interface in process would need
hundreds of foreign declarations per LLVM version, and any LLVM fault would
kill the compiler (never crash); bitcode is a complex changing format.
**Decided:** LLVM text compiled by `clang.exe`. A Clang crash is a failed
child process, reported with its message. Measured (L4): 30 MB of text takes
3.7 s at level 0 in one process, almost all code generation. All text is
written by one module, `LlvmText`.

**One LLVM module per source module**, library modules included: Clang runs
on all of them at once; debug information is per compile unit; numbering
inside a module is written by one thread. An object cache, keyed by a hash of
the `.ll` text, the Clang arguments and the Clang version, can make a build
faster, never different; it lives in the build folder, is never required, and
the chain and the time measurement run with `/nocache`. Modules that export a
fixed name LLVM may call are always plain objects with `"no-builtins"` (2.6).

**Optimisation.** At levels 2 and s the modules are ThinLTO bitcode
(`-flto=thin`) and lld-link optimises across them in parallel, so library
hooks inline into the program (L5). At level 0, plain objects.

| VB6 project option | UBE `Optimization` | Clang |
|---|---|---|
| No Optimization | `0` | `-O0`, no LTO |
| Optimize for Fast Code | `2` (release default; the chain's level) | `-O2 -flto=thin` |
| Optimize for Small Code | `s` | `-Os -flto=thin` |

VB6's "Advanced Optimizations" (no bounds checks, no overflow checks, no
floating-point checks, no aliasing, unrounded floating point) change what a
program does. They are read from a project and not applied, with a warning
saying what that means: code relying on whole numbers wrapping (hashes, CRCs)
gets error 6 where it wrapped, so those statements do nothing; the library's
`WrapAdd` and its kin (2.5) are the way to write such code. Removing bounds
checks is never offered (never crash). This is a difference from VB6 and
has its line in spec 4.

**Every function** gets `uwtable`, the hidden context parameter, `!dbg`
locations, `"inline-max-stacksize"="16384"` and `"warn-stack-size"="65536"`
(7.9); procedures are `internal` where private, `dso_local` across modules.
Every module is compiled with fixed target features, `+cx16` and no AVX, so
the output never depends on the building machine (7.4).

**Linking.** The compiler runs `lld-link.exe` itself:

```
lld-link <objects> <import libraries> /entry:UbeStart /subsystem:console|windows
         /nodefaultlib /stack:<reserve>,<commit> /debug /pdb:out.pdb
         /pdbaltpath:<name>.pdb /pdbsourcepath:<fixed placeholder> /Brepro /opt:ref
         [/opt:lldlto=2 /opt:lldltojobs=all] /out:out.exe
```

`/nodefaultlib`: no C runtime; the library supplies `memcpy`, `memmove`,
`memset`, `memcmp`, `__chkstk` and `_fltused` (L2) (4.2). `/stack` sets the
main thread's reservation (7.9). Clang and lld-link run in the build folder
(`<output folder>\<program>.ube-build\`) with relative paths and fixed names
(`out.exe`, `out.pdb`, `<module>.ll`); the results are copied to `<name>.exe`
and `<name>.pdb` only after the link and the host's checks pass.

**Calls LLVM makes by fixed name.** With no C runtime, an LLVM operation that
the fixed target (x86-64, `+cx16`, no AVX, no SSE4.1) turns into a call of a
C-library function would not link. The rule: P9 emits LLVM operations only
from one table in `LlvmText`, and every operation that can become such a call
is either never emitted or supplied by the library under that name:

| LLVM operation | Becomes | Handled by |
|---|---|---|
| block copy, move, fill and compare (also loops LLVM recognises) | `memcpy`, `memmove`, `memset`, `memcmp` | supplied: `Asm Sub`s in `win-lib` (4.2) |
| a frame over 4 KiB | `__chkstk` | supplied (4.2) |
| any floating-point use | the symbol `_fltused` (L2) | supplied (4.2) |
| `llvm.floor`, `ceil`, `trunc`, `round`, `rint`, `nearbyint` (no `roundsd` without SSE4.1) | `floor`, `ceil`, `trunc`, `round`, `rint` | never emitted: `Int`, `Fix`, `Round`, `CLng` and the other roundings are library code on `cvtsd2si`/`cvtss2si` with explicit range tests (7.2) |
| `frem` | `fmod` | never emitted: VB6's `Mod` rounds floating operands to whole numbers first (7.2) |
| `sdiv`, `udiv`, `srem`, `urem` on `i128`; `llvm.smul.with.overflow.i128` | `__divti3`, `__udivti3`, `__modti3`, `__umodti3`, `__muloti4` | never emitted: the `Div128` intrinsic is the `idiv`/`div` instruction through inline assembly after explicit checks (divisor 0, quotient in range: error 6 or 11); `MulHigh` is an `i64` × `i64` → `i128` multiply, which is one `imul`. The 128-bit path of typed intermediates (6.8) is built only from these, add and subtract with carry, and shifts: the unsigned high half of a product is `MulHigh` with a sign correction, and its long division uses `Div128`'s unsigned `div` only with a remainder below the divisor, so the quotient always fits and the in-range check never fails |
| atomics wider than 8 bytes | `__atomic_load_16` and kin | only the 16-byte intrinsic, emitted with `+cx16` and `align 16`, which is `lock cmpxchg16b` (RS12) |
| `llvm.pow`, `exp`, `log`, `sin`, `cos` and the other math intrinsics | `pow`, `exp`, `log`, … | never emitted: VB6's `^`, `Exp`, `Log`, `Sin`, `Cos`, `Tan`, `Atn` are library code (6.9); `Sqr` is `llvm.sqrt`, which is the `sqrtsd` instruction |
| conversions between floating point and `i128`, half precision | `__fixdfti` and kin | never emitted |
| `sdiv`, `udiv`, `srem`, `urem` and conversions on `iN` wider than 64 bits (`Option Bits`, 3.16) | `__divti3` and kin, or no function at all beyond 128 bits | never emitted: the library does them from 64-bit pieces (3.16) |

UBE procedures are named `Module.Procedure` in the object files, never a
C-library name, so LLVM never takes one for a known library function. **The
link gate** ("no libcalls") builds a probe of every row above, every intrinsic
and every library math function at levels 0 and 2, links it with
`/nodefaultlib` and only the library, and requires zero unresolved symbols;
`llvm-nm` on every object lists no undefined symbol outside the library and
the import libraries.

### 6.17 Determinism

`.exe` and `.pdb` must be byte-identical between builds of the same input:
between generations, and between two build folders.

| Source of difference | Removed by |
|---|---|
| Thread timing | each work item writes its own slot; results merged in project order |
| Hash order | nothing is emitted by walking a hash table; output in declaration order |
| `NameId`/`TypeId` numbering | assigned in P6 in project order |
| Addresses | never written |
| Time | `/Brepro` (the earlier compiler's self-builds differed at byte 128, the COFF time stamp) |
| Build folder and tool paths in objects | Clang in the build folder with relative names, `-ffile-compilation-dir=.` (covers the debug and the coverage compilation directory) and `-gno-codeview-command-line` (Clang's path, `-resource-dir` and the `-cc1` line otherwise go into the object): identical objects even from a copied Clang (SC-N6) |
| Paths in the link | relative paths; `/opt:lldltojobs=all`; `/pdbaltpath:<name>.pdb`; `/pdbsourcepath:<placeholder>`; ThinLTO with these gives identical output (RB3, SC-N6) |
| Regional settings, system code page | read once per build; used only for declaration constants and for decoding a source file that is not UTF-8; the compiler's own source uses neither |
| The machine running the compiler | the profile of 5.7; the generation-1/generation-2 check |
| Object cache | keyed by content |

**Inputs that remain** and are stated, not removed: the LLVM installation
folder, because lld-link writes its own path into the PDB, which changes the
`/Brepro` hash (SC-N6), so builds compare equal only with LLVM in the same
folder; and the system code page and regional settings, where a project uses
them. The PDB's source paths are a fixed placeholder plus paths relative to
the project, so outside debuggers find sources by file name (accepted; the
IDE knows the project).

**Tests:** the chain; a schedule test (`HostWork` in reverse order, one
worker); the same project built in two differently named folders at levels 0
and 2, compared byte for byte.

### 6.18 Debug information

From the first build, at every level: `!{i32 2, !"CodeView", i32 1}` in each
module, so lld-link `/debug` writes a PDB; one `DICompileUnit` per module;
one `DISubprogram` per procedure named `Module.Procedure`; a `DILocation` on
every instruction from its statement, a new line record per statement, so a
debugger steps statement by statement; a `DILocalVariable` and
`llvm.dbg.declare` for every local and parameter (at level 0 all stay in
memory). Types: numbers as base types with their VB names, `Boolean` as a
16-bit `Boolean`, native types, records and classes as structures with their
fields (3.15). Which DWARF language code gives the best CodeView result is
tried when built. The IDE's debugger also needs the statement table and the
scopes of `With` and `For Each` temporaries: the compiler writes them to
`<program>.ubd`, a side file designed with the IDE, which also marks library
code (3.15).

**Tests:** `llvm-pdbutil` shows every procedure, local and one line record per
statement; `lldb.exe` sets a breakpoint by file and line and reads a `Long`, a
`String` and a record field.

### 6.19 Threads inside the compiler

| Pass | Unit of work |
|---|---|
| P0-P5 | one source file |
| P6, P7b | sequential |
| P7, P8 | one procedure (module sizes vary from 100 to 3,000 lines) |
| P9, P10 | one module (P10: separate Clang processes) |
| P11 | one lld-link process, itself running ThinLTO on many threads |

The shared driver sizes a results array for a job and calls
`HostWork.RunWork(Job, Count)`; the host calls `CompilerWork.DoWork(Job,
Index)` for each index, which writes only slot `Index`. In the VB6 build and
in the UBE build until S7, `RunWork` is a loop on the calling thread; from S7
the UBE host starts `/jobs` workers with `CallNew`, each taking the next
index with an atomic add, and the main thread waits for all (the wait is the
barrier). The only shared mutable value is the counter. Diagnostics are
collected per item and sorted at the end. A cancel request is read between
items. Because the result is the same on one thread, the single-threaded seed
produces the same bytes. From S7 the compiler runs in many-thread mode, and
its allocator's per-thread heaps (8.3) matter for its speed.

### 6.20 Diagnostics

A diagnostic is a record: severity, a `DiagnosticCode`, file, start and
length, up to three text arguments. All texts are in one module,
`DiagnosticText`, in VB6's words where VB6 has a message ("Variable not
defined", "Expected: End If", "Ambiguous name detected: Foo"). Output:
`Module1.bas(12,9): error UBE3203: Variable not defined: Countr`. Codes are
stable: `UBE1xxx` text and syntax, `UBE2xxx` declarations, `UBE3xxx` binding
and types, `UBE4xxx` constant values, `UBE5xxx` back end and tools, `UBE9xxx`
internal errors. Tests assert codes and positions, not wording. A build
reports all errors up to `/maxerrors`. A failing tool is reported with its
name, exit code and first lines of output; Clang failing on text the compiler
wrote is an internal error.

### 6.21 The IDE uses the same front end

P1-P8 are shared modules behind one entry object, `Workspace`. The batch
compiler and the IDE (its own process and host) are two drivers. The parser
always gives a tree, the binder types where it can; after an edit the IDE
re-parses the changed procedure and re-binds it, or re-runs P6 and re-binds
what can see a changed declaration, in parallel, cancelling older work. The
IDE gets VB6's line-by-line syntax check, re-casing of names, member lists,
quick information, go to definition and the same diagnostics as the build.
It builds with the batch driver and debugs in a separate process with the PDB
and the `.ubd` file. VB6's edit-and-continue (possible there because its IDE
runs P-code) is a topic for the IDE design; procedures compile independently
up to P8, so nothing here blocks it.

---

## 7. Values and the runtime support

How every kind of value is stored, copied, freed and checked. Numbers,
`Boolean` and records are core; everything else here is library code, written
with the mechanism of section 3, so this section is the specification of
those library types. VB6 facts are from `compiler/vb6-measurements/` and
Appendix A (VB6 pointer facts are 32-bit).

### 7.1 Ground rules

**Sizes and alignment.** Pointers, handles, `LongPtr` and references are 8
bytes. Every value is aligned to its size, at most 8 (the x64 C layout), except
`Variant`, aligned to 16 for its atomic store.

**The thread context.** Every UBE procedure gets one hidden first parameter, a
pointer to its thread's context: one register, kept by LLVM, each field one
load. (Windows thread-local storage costs four dependent loads per access and
a TLS directory a C runtime normally supplies; a global is wrong with two
threads. Go and OCaml do the same for the same reason.) Code entered from
outside (process entry, thread entry, callbacks) finds the context once, in
the library's entry procedures (8.2). The context is a library record,
`ThreadContext` in `CompilerSupport`; the compiler reads its layout in P6 and
emits the loads with those offsets, so the library may reorder it freely.
Only one offset is fixed: the stack limit is at offset 0, because assembly
reads it there (4.3). Fields:

| Field | Use |
|---|---|
| stack limit | the lowest address a UBE frame may reach (7.9); also set high to ask the thread to come to the slow path (polls, pending Terminates); read with a relaxed atomic load |
| committed stack end, reservation end, real limit | stack growth (7.9) |
| `Err.Number`, flags (bit 0: the `WasError` flag; bit 1: description set), `Err.Description`, `Err.Source`, `Err.HelpFile`, `Err.HelpContext`, `Err.LastDllError`, `Erl` | errors (6.13) |
| thread state, request word | the stop handshake (7.10) |
| allocator heap | 8.3 |
| pending-release list, release depth | 7.7 |
| local epoch, retired list | 7.10 |
| candidate list, pending Terminates | 7.7 |
| thread number, scratch | |

**What never crash means for values.** The library keeps these invariants;
each is tested:

1. A reference (to a string, array block, object or link box) held anywhere
   points to live memory of the right kind, or is null.
2. A pointer into a value (an element passed `ByRef`, under `With`, under
   `For Each`) stays valid while it is used: arrays by their lock count,
   objects by a held count.
3. No library operation recurses without a bound: long chains of objects,
   nested `Variant` arrays and the cycle collector use work lists.
4. A length is never larger than the memory behind it.
5. In many-thread mode a race without a lock gives a wrong answer, never a
   crash (`lang-doc/threading.md`).

The boundary: what a program does with raw addresses (`VarPtr`, `StrPtr`,
`ObjPtr`, `CopyMemory`, intrinsics, `Asm` against 4.3, a `Declare` that
writes where it should not) is outside these guarantees, as in every
language. A hardware fault inside foreign code ends the program in the
controlled way of `lang-doc/error-handling.md` ("When the program cannot
continue safely"): a diagnostic and an exit, because the foreign code may hold
its own locks.

### 7.2 Numbers

| Type | Bytes | Form | Where |
|---|---|---|---|
| `Byte` | 1 | unsigned 8-bit | core |
| `Boolean` | 2 | 0 or -1 (`True` is `&HFFFF`, V4) | core |
| `Integer` | 2 | signed 16-bit | core |
| `Long` | 4 | signed 32-bit | core |
| `LongLong`, `LongPtr` | 8 | signed 64-bit | core |
| `Single`, `Double` | 4, 8 | IEEE binary32, binary64 | core |
| `Currency` | 8 | value × 10,000 (`CCur(1.5)` = 15000, V4) | library |
| `Date` | 8 | binary64, days since 1899-12-30 | library |
| `Decimal` | 16 | VB6's DECIMAL, only inside a `Variant` | library |

These are VB6's forms, so `Put`/`Get`, `CopyMemory` and APIs see VB6's bytes.

**Arithmetic** (spec 3.10, 3.11; 6.8). Typed `Long` arithmetic stored into a
`Long`: a 32-bit `add` and a jump on overflow. Chains: 64 bits and one range
check at the store; an intermediate beyond 64 bits goes on in 128 bits on
the cold path of 6.8. Where the kind is visible, `NarrowestKind`; beyond 64
bits in a `Variant`, a `Double`.

- **`\`, `Mod` and the logical operators on `Single`, `Double`, `Currency`,
  `Decimal`**: rounded to even into 64 bits, error 6 if it does not fit. The
  range and NaN are tested *before* the conversion; then `cvtsd2si`
  (`Double`) or `cvtss2si` (`Single`), whose result LLVM defines, rounds to
  even. LLVM's `fptosi` is poison out of range and `llvm.lrint` is not
  specified there, so neither is used.
- **Whole-number `\` and `Mod`**: a divisor of 0 is error 11. The smallest
  value `\ -1` is 2^63: between typed values it goes on in 128 bits (6.8),
  in a `Variant` it is a `Double`; the smallest value `Mod -1` is 0. Both are
  tested before the divide, because LLVM's `sdiv` and `srem` are undefined
  there and x86's `idiv` faults.
- **Floating point**: IEEE, correctly rounded (spec 4). VB6 never produces
  infinity or NaN: after each operation the result is tested (2-3
  instructions); `0 / 0` is error 6, `x / 0` error 11 (N2). Per operation,
  because an overflow in the middle can vanish later. A `Single` that
  overflows is redone in `Double` on a cold path and the calculation goes on
  in `Double` (spec 3.11, 6.8); a `Double` that overflows is error 6.
- **`Currency`** (library): add and subtract 64-bit with overflow check;
  multiply is `MulHigh`/`Div128` by 10,000 with VB6's rounding (about 15
  instructions); divide uses a 128-bit intermediate. On overflow the library
  redoes the operation in `Decimal` and the result is a `Decimal`, beyond 96
  bits a `Double` (spec 3.11). **`Decimal`**: 96-bit integer and scale, VB6's
  scale rules, banker's rounding, inside `Variant`; beyond 96 bits a
  `Double`. **`Date`**: a `Double` with VB6's range (years 100 to 9999) and
  its sign rule for times before 1899-12-30; a result outside that range is
  kept as a `Double` (spec 3.11), and only a store into a `Date` fails.
- Conversions to whole numbers round to even, as VB6.

**Floating-point results differ from VB6 in the last bit in about 2 of
10,000 cases** (RB1), because VB6 rounds twice on the x87. Spec 4: UBE does
not copy that. Gates that compare with VB6 (numbers, constants, the
comparison suite) accept a last-bit difference only where UBE's result equals
the SSE2 result for the same operands (9.2).

**Tests.** NUMBERS.md E9, N2, N4, N6; a generated probe of every operator ×
every pair of kinds × small and large values, built by VB6 and UBE.

### 7.3 Strings

**What VB6 does** (V2): a `String` holds a pointer to UTF-16 text with its
byte length in the 4 bytes before it and two zero bytes after it (the COM
BSTR). Never given a value: null (`StrPtr` 0); `vbNullString` is null; `""`
in the program is a real empty string; both compare equal to `""`.
Assignment copies. `Mid$(s, 2, 1) = "x"` changes the text in place with the
same `StrPtr` and never changes the length (`Mid$(s, 1) = "QQQQQQ"` on
`"abcd"` gives `"QQQQ"`). `s = s & "d"` makes a new string. `Len` counts
UTF-16 units; the byte length may be odd (`LeftB$("A", 1)`). A `Declare`
`ByVal … As String` gets an ANSI copy converted back in place after the call
(V2). `String$(1100000000, "a")` is error 5 in VB6.

**Layout** (decided): UTF-16 in the BSTR layout from UBE's own allocator.
(UTF-8 would make `Len`, `Mid`, `StrPtr` and every `Declare` scan or convert;
`SysAllocStringLen` would put a global lock and a DLL call in every
allocation, has no capacity, and does not exist on Linux or macOS.)

```
block + 0    LongLong  capacity in bytes (without the final zero)
block + 8    LongLong  length in bytes: no 2 GB or 4 GB limit (spec 4)
block + 16   Long      flags: bit 0 STATIC (a literal in the program's data)
block + 20   Long      reserved
block + 24   Long      reserved
block + 28   Long      BSTR length: the length when below 4 GB, else &HFFFFFFFF   <- text - 4
block + 32   ...       UTF-16 text, 16-byte aligned       <- the pointer a variable holds
             Integer   0 after the text
```

So `StrPtr`, `lstrlenW(StrPtr(s))`, `CopyMemory` tricks and the length at
pointer - 4 work as in VB6 for every string below 4 GB. `Len`, `LenB`,
`InStr`, `InStrRev` and the counts and positions of `Mid`, `Left`, `Right`,
`Space`, `String` are a `Long` when they fit and a `LongLong` otherwise
(spec 4). How the library does this (Claude's reading of spec 4 and 3.11): it
works them out in 64 bits and returns them as `LongLong`; given to a `Long`
the value is stored as usual (error 6 only if it really does not fit), and in
a `Variant` it takes the kind `Long` when it fits, by `NarrowestKind`. A string of 4 GB or more that crosses a
`Declare` or an `oleaut32` call is error 5 at that call (a BSTR cannot hold
its length); nowhere else does a length limit exist. A failed allocation is
error 14 ("Out of string space", VB6's number; VB6's exact numbers for huge
strings are probed, section 12).

**Ownership** (decided: one owner, copy on assignment, as VB6). Shared
counted text would make every change (`Mid$ =`, `StrPtr`, a `ByRef` string to
a `Declare`) copy first and every count atomic in many-thread mode; immutable
text breaks `Mid$ =` in place. Copies no program can see are avoided:

- **Moves.** A temporary (the result of `&`, a function, a conversion) is
  moved into its destination: `s = a & b` allocates once.
- **Literals** are string blocks in the program's writable data with STATIC
  set. `s = "abc"` stores the literal's pointer. Every change in place
  (`Mid$ =`, `LSet`, `RSet`, in-place append, `StrPtr`, `ByRef` to a
  `Declare`) first copies a STATIC string; freeing skips it. Because `StrPtr`
  makes the string its own first, `StrPtr(a) <> StrPtr(b)` after `a = "x": b =
  "x"`, as VB6.
- **Borrowed `ByVal`** under the rule of 3.4.
- **Append in place.** `s = s & x` (the `&=` hook) appends in place when the
  block has room, else allocates with room to grow (at least 1.5 times). The
  200,000-append loop becomes linear. The pointer may stay the same where VB6
  makes a new block; a program can see this only through `StrPtr`, so it is
  listed in spec 4. The hook is used only where it keeps spec 3.13's
  order (3.6); in many-thread mode, only for places no other thread can reach.
- **Chains** `a & b & c` are one allocation and three copies.
- **The same string on both sides** (`s = s & s`, `Mid$(s, 2) = s`): the copy
  uses `MemMove`, and an old block is freed only after the copy.

Costs (estimates): `Len` 3 instructions; a copy: allocator fast path (about
10) + the copy + the old value's free (about 8); a move: the free and one
store; a literal: the free and one store.

**The `Declare` boundary** (the `String` type's boundary hooks), VB6's
behaviour:

| Parameter | What UBE passes | After the call |
|---|---|---|
| `ByVal s As String` | a pointer to an ANSI copy (system code page, `WideCharToMultiByte` with default flags, so best-fit mapping as VB6: `Asc` of `Ω` is 79, SC-B8; unmappable characters become `?`), with a BSTR-style length before it and a zero after it; `vbNullString` passes null | converted back into `s`, in place when the length in characters is unchanged (V2), else into a new block |
| `ByRef s As String` | a pointer to a cell holding a real ANSI BSTR made with `SysAllocStringByteLen` (the API may free or reallocate it) | if the cell is unchanged, convert back as above; if the API put another BSTR there, convert it and free it with `SysFreeString` |
| a `String` result | | the returned ANSI BSTR is converted and freed with `SysFreeString` |
| a record with `String` or `String * n` fields | a temporary ANSI image of the record, laid out with C rules | converted back field by field |
| `ByVal StrPtr(s)` as `LongPtr` | the text pointer itself | nothing |
| `As Any` with a `String` | as VB6; probed first (section 12) | |

The ANSI copy for `ByVal` is never on the stack (VB6 code often sizes buffers
one too small, which VB6's heap slack hides): it comes from the allocator with
at least 16 bytes of slack and a guard word after it, checked after the call.
A damaged guard is error 5 for the statement and the block is not reused (a
difference VB6 cannot have, listed in spec 4). A string foreign code
allocated is never kept: it is converted into a UBE block.

**Functions with and without `$`** (spec 3.8). `Left`, `Right`, `Mid`,
`Trim`, `LTrim`, `RTrim`, `LCase`, `UCase` and the others VB6 has in both
forms have one implementation, the `$` form, returning a `String`. The name
without `$` is a small library function returning a `Variant`: `Null` in
gives `Null` out (VB6, RF11), anything else calls the `$` form. After
inlining, a call with a typed `String` argument costs nothing more.

**ANSI functions.** `Asc`, `Chr`, `StrConv` (`vbFromUnicode`, `vbUnicode`)
and the file statements convert through the system's ANSI code page with
`WideCharToMultiByte` / `MultiByteToWideChar` and default flags (best fit), as
VB6. `AscB` and `ChrB` do **not** convert: `AscB` is the first byte of the
UTF-16 text (`AscB(ChrW$(&H20AC))` is 172, the low byte of U+20AC, SC-B8);
`AscW` and `ChrW` do not convert.

**`String * n`** (core): 2n bytes of UTF-16 in place, alignment 2, no header;
new: n zero characters (S1); assignment cuts or pads with spaces; `Len` is n;
passed where a `String` is expected it becomes a temporary `String` (the
`String` type's `LoadFixed` and `StoreFixed`).

**Threads.** A `String` in a shared place (7.10) is stored by building the
new value, swapping the pointer atomically and retiring the old block. A
reader copies, compares or appends right after loading the pointer, with no
poll between. `Mid$ =` on a shared string writes into the shared block; a
concurrent reader may see half-changed text, never a crash, because the
length never exceeds the capacity and a block's capacity never shrinks.

**Tests.** V2 line for line in VB6 and UBE; the `lstrcpyA`/`lstrlenA` round
trip; `Asc`, `AscB`, `StrConv` with characters from the upper half of code
page 1252 and with no ANSI form; file images written by VB6 and UBE compared
byte for byte; a string beyond 4 GB built and measured (64-bit, where memory
allows); the benchmarks of 10.1.

### 7.4 `Variant`

**What VB6 does** (V4): 16 bytes; bytes 0-1 the tag (`VarType`), 8-15 the
value or a pointer; `Empty` and `Null` leave the other bytes as they were;
`CVErr(5)` is tag 10 with `&H800A0005`; a missing `Optional` is tag 10 with
`&H80020004`; `CDec("1.5")` fills all 16 bytes. Copying a `Variant` copies
its string or array and counts its object. Assigning a value to a `Variant`
holding an object replaces the object, with or without a default member
(RF12).

**Layout** (decided): 16 bytes, VB6's layout and tags, plus `vbLongLong` = 20
(the number 64-bit VBA uses). The 24-byte Windows `VARIANT` exists only for
`VT_RECORD`, which VB6 does not allow in a Standard EXE; COM binary
compatibility is not promised (spec 4). 16 bytes fit one atomic instruction.

| Tag | Name | Bytes 8-15 | Owns |
|---|---|---|---|
| 0, 1 | `vbEmpty`, `vbNull` | nothing | |
| 2, 3, 4, 5 | `vbInteger`, `vbLong`, `vbSingle`, `vbDouble` | the value | |
| 6, 7 | `vbCurrency`, `vbDate` | the value | |
| 8 | `vbString` | string pointer (may be null) | the string |
| 9 | `vbObject` | object pointer (null is `Nothing`) | one count |
| 10 | `vbError` | `&H800A0000` + number; missing argument `&H80020004` | |
| 11 | `vbBoolean` | 0 or -1 | |
| 14 | `vbDecimal` | all 16 bytes (tag in bytes 0-1) | |
| 17, 20 | `vbByte`, `vbLongLong` | the value | |
| 36 | a program's own type (3.10) | box pointer | the box |
| `&H2000` + tag | `vbArray` | array block pointer | the array |
| `&H4000` + tag | reference | address of the typed storage | nothing |

When a `Variant` becomes `Empty` or `Null`, UBE clears bytes 2-15 (VB6 leaves
them; only `CopyMemory` can tell; listed in spec 4).

**The reference tag** exists for one purpose: VB6 passes a typed variable to
a `ByRef … As Variant` parameter as a reference, so the callee reads and
writes the caller's variable directly, converting on each write (text that is
not a number written through it into a `Long` is error 13 in the callee). It
lives only for the call: in a `ByRef … As Variant` parameter, in a late-bound
call's argument array and in a `ParamArray`. Copying it copies the value it
refers to. **Late-bound and `ParamArray` arguments write back** (RF3): every
argument that is a variable, an array element or a field of a record variable
is passed as a reference `Variant`; an object's field written with a
qualifier, or a property, is passed as a temporary, as in early calls (V7).
(Which of these VB6 treats as references beyond plain variables is probed,
section 12.) Copying a `ParamArray` copies values, never references.

**Operations.** Copy: one mask test for tags that own nothing (2
instructions), else the owned value's copy through its `TypeInfo`.
Arithmetic: exact mixed operators (`Variant + Long`) test both tags and do
the 64-bit operation with `NarrowestKind`, about 12-15 instructions; a result
beyond 64 bits becomes a `Double` (spec 3.11). Comparison follows the five
rules of NUMBERS.md N3; the compiler picks rule 1, 2 or 3 at build time from
the declared type of the other side. Default members are used beside
operators (7.7).

**Threads and the machine.** In many-thread mode a `Variant` in a shared place
is written with one 16-byte atomic exchange and read with one 16-byte atomic
load, both `lock cmpxchg16b`, so a reader never sees one value's tag with
another's payload (about 20-30 cycles; single-thread mode uses plain loads
and stores). Measured (RS12): with LLVM's default target an atomic `i128`
becomes a call to `__atomic_load_16`, which only a C runtime supplies; with
`+cx16` and `align 16` it is `lock cmpxchg16b`; with `align 8` a call again.
So every module is compiled with `+cx16` (64-bit Windows 8.1 and later
require it) and no AVX; every `Variant` place carries `align 16`; no `Variant`
is placed in read-only data, because `cmpxchg16b` writes even when it reads.

**Tests.** V4 bytes (except bytes 2-15 of `Empty`/`Null` and pointers); E9 and
N3; the `Put`/`Get` images of RUNTIME-ERRORS-FILES.md 3; a `ByRef … As
Variant` write seen by the caller before the call returns, and a bad write
failing with 13 in the callee.

### 7.5 Arrays

**What VB6 does** (V3, C2): a dynamic array variable holds a pointer to a
SAFEARRAY, null before the first `ReDim` and after `Erase`; a fixed array
inside a `Type` has no descriptor. Elements are column-major. During `For
Each` the lock count is 1. `ReDim`, `ReDim Preserve`, `Erase` and assignment
of a locked array are error 10 and change nothing; passing an element (or a
field of one, or a `String` element) `ByRef` and `With A(i)` lock the array
too; a `Variant` holding the array a `For Each` walks cannot be reassigned
(10). `A(1) = G()`, where `G` does `ReDim A(5)`, stores into the new array.
`ReDim Preserve` may change only the upper bound of the last dimension (else
error 9). `Erase` of a fixed array empties its elements.

**The block** (library `Array` type). A SAFEARRAY has 32-bit bounds and
counts; spec 4 requires 64-bit bounds and no limit on dimensions, so the
descriptor is UBE's own:

```
+0    Long      number of dimensions (any; limited only by memory)
+4    Long      flags: FIXED (size cannot change), INLINE (data not in this block)
+8    LongLong  lock count; bit 62 DEAD (being replaced), bit 61 ORPHANED (freed while locked)
+16   LongPtr   data, 16-byte aligned
+24   LongPtr   TypeInfo of the element (its size is a LongLong: elements may exceed 4 GB)
+32   per dimension, first first: LongLong lower bound, LongLong element count
```

A descriptor is 32 + 16 × dimensions bytes. A dynamic array is one block:
descriptor, then data. A fixed array variable (local, module, `Static`) is a
core inline array the compiler indexes directly; when it is passed to a `()`
parameter or walked, the compiler builds a FIXED + INLINE descriptor for it
(at procedure entry, or in module data). A fixed array inside a record or
class gets a temporary descriptor on the stack for such a use. Inside a
`Variant`: tag `&H2000` + element tag. The compiler's own `Rank` is a `Long`.

**Element access** `A(i)`: load the descriptor (null: 9), check the
dimension count, `k = i - lower` in 64 bits, `if unsigned k >= count: 9`,
`data + k * size`: about 9 instructions, loads hoisted out of loops when the
array cannot change. Column-major order is kept because VB6 programs hand
`A(0, 0)` to APIs that read the whole block, because `ReDim Preserve` of the
last dimension then keeps elements as a prefix, and because the measured
strides are VB6's.

**`ReDim`, `Erase`, assignment.** Bounds are `LongLong`. `ReDim` of a locked
array is 10; a total size that does not fit 63 bits is error 7 before any
allocation; the new block is zeroed. `ReDim Preserve` moves kept elements
(bytes, no hooks) and grows in place when the allocator's block has room
(sizes round up to a size class), where VB6 copies every time; in many-thread
mode, on an array in a shared place, it *copies* (strings copied, objects
counted) and never grows in place, because another thread may still write an
element of the old block. `ReDim` of a FIXED array is 10 (refused at build
time where visible, as VB6). `A = B` copies element by element. `LBound` and
`UBound` return `LongLong`. Freeing walks the elements of types with hooks; a
`Variant` element holding another array goes on a work list.

**Locks.** The lock count gives VB6's error 10 and keeps element pointers
valid. It is raised for the whole of a `For Each` over the array (also over a
`Variant` variable holding it), a `With` on an element or a field of one, and
a call that receives an element or a field of one `ByRef`; lowered on every
way out, in the cleanup of each exit. **Every array on the access path is
locked**, outermost first (VB6: `ReDim V(5)` while `V(1)(2)` is passed `ByRef`
is 10, RS6). `For Each` over an array that is an element of another array or
inside a `Variant` element iterates a copy, as VB6 (RS6).

**A locked array is never freed.** Copying or clearing a record, destroying
an object and assigning a `Variant` free arrays held in fields; if such an
array is locked, the operation fails with error 10 before anything changes
(VB6 gives error 0 there and writes into freed memory, RS6: a deliberate
difference, spec 4). An object destroyed while one of its arrays is locked cannot
fail (the release already happened): the array's block gets ORPHANED instead
of being freed, and the unlock that brings its count to 0 with ORPHANED set
ends its elements and frees it.

**Threads.** The count changes with `lock xadd`. `ReDim`, `Erase` and
assignment take a shared array by a compare-and-exchange of the count from 0
to DEAD; failing that, error 10. A locker increments, and if DEAD is set it
decrements, reloads the pointer and retries. When an old block is taken out
of a shared place (`Erase`, `ReDim`, assignment, a `Variant` holding it
replaced), its elements are ended **at once**, as in single-thread mode: each
element is exchanged with 0 (the atomic or striped store of 3.11) and the old
value is ended, so a `Class_Terminate` runs when VB6 runs it. Only the block's
memory is retired. Another thread that had already found an element's address
in the old block may still store into it afterwards: that late value is lost
for the program (a wrong answer), never a use of freed memory. When the block
is reclaimed, the reclaiming code ends nothing itself: if any element is
non-zero (a late write), it keeps the whole block instead of freeing it and
links the block onto the thread's queue of pending ends through the block's
own header (an intrusive list, so queuing never allocates, even inside the
allocator). The queue runs at that thread's next poll in user code: it ends
the non-zero elements, with `Err`, the `WasError` flag and the
release-failure bit saved and restored, like the collector's Terminates
(7.7), then frees the block. Who else runs it: a `CallNew` thread that ends
runs its own queue in its thread-end code, before the FLS exit callback (user
code may run there, the loader lock is not yet held). A foreign thread that
ran callbacks has no UBE thread-end code: its FLS exit callback runs under the
loader lock, where no user code may run, so it hands the queue over **unrun**
to the global list together with its retired list (8.2), and the next thread
to take that list runs the queue at its next poll. A list handed over by a
dying thread is reclaimed by the thread that takes it, onto that thread's
own queue;
at program end the main thread runs its queue, and those handed to it, before
end step 7 (7.11). Pointers
loaded from elements use `load atomic unordered` (LLVM may otherwise load a
racing plain load twice, RS13). Every element and every `ByRef` target is a
possibly shared place in many-thread mode. The count is 64-bit: it cannot
wrap into DEAD.

**Tests.** V3 and C2 (lock errors for every way listed, `ReDim Preserve` error
9 cases, `Erase`, strides, `A(1) = G()`); bounds beyond 2^31; 100 dimensions;
a stress test where one thread `ReDim`s a shared array while others pass its
elements `ByRef` (some error 10s, never a crash).

### 7.6 `Type` records

**What VB6 does** (V1): fields aligned to their size but never more than 4
bytes; `LenB` of (`Byte`, `Double`) is 12; `Len` is the sum of field sizes
without padding (`String`, `Object`, a dynamic array count 4, `String * n`
counts n, `Variant` 16).

**Layout** (spec 4; the owner, 2026-12-06: "As for record layouts and such,
that will break VB6-compatibility. The syntax is the same, but addresses and
memoryspaces etc are now 64bit."): each field at a multiple of its natural
alignment (at most 8; `Variant` 16), in declaration order, the size rounded
up to the largest alignment: the x64 C layout, which 64-bit Windows API
records use and 64-bit VBA follows. A record without strings is handed to a
`Declare` in place. `String * n` is aligned to 2 (VB6: 1). Sizes and offsets
are 64-bit. `Len` and `Put`/`Get` keep VB6's behaviour (spec 4: Claude's
decision, approved by the owner on 2026-12-06), so VB6 data files stay
readable:

- `LenB` is the real size (`Byte`, `Double` is 16).
- `Len` keeps VB6's numbers (pointers counted as 4, `LongPtr` as 8), so
  `Open … Len = Len(R)` reads files the VB6 build wrote. API size fields need
  `LenB`, as in 64-bit VBA.

**Copying and freeing.** A record of plain fields is one block copy;
otherwise the compiler makes copy and end routines from the fields' hooks
(3.4). `R1 = R2` copies field by field. No `=` on whole records (spec 6). A
copy or clear that would free a locked array fails with 10 first (7.5).
`LSet R1 = R2` between different record types copies raw bytes (RS17: a
`Double` 1.5 into three `Long`s gave 0, 1073217536, 0); if either record has
fields with hooks (strings, objects, `Variant`s, arrays, links), it is refused
at build time: VB6 refuses `String` fields (RS17) but copies object and array
pointers without counting them, which can crash (a deliberate difference,
spec 4).

**`Put` and `Get` of a record** write VB6's packed image field by field, never
the memory image (RF6): numbers at their declared size; a `String` as a
2-byte length then ANSI bytes; `String * n` as n ANSI bytes; a `Variant` as
its 2-byte tag then its value; a dynamic array with VB6's descriptor header;
nested records as their own image; `LongLong` and `LongPtr` as 8 bytes. A
length that cannot fit its field in VB6's format (a string longer than 65,535
characters, a count beyond a `Long`) is error 59, "Bad record length", or 6
where VB6 has no record error; the header bytes are probed first (section
12).

**Passing**: `ByRef` only (VB6). To a `Declare`: the address when there are no
text fields; otherwise the ANSI image (7.3). A record element passed `ByRef`
locks its array. A field of a record that is itself a local, module or
`Static` variable is passed by address; a field of a record that is a class
field written without a qualifier (`mRec.X` inside the class) is passed by
address too, with a count held on `Me` for the call (7.7).

**Self-referencing types** (spec 3.1, approved by the owner on 2026-12-06). Only a field that
contains the record again *inline* (directly, through a nested record or a
fixed array) needs anything; a field that reaches it through a dynamic array
(`Children() As Node`) is already finite and keeps value semantics (RF19).
Such a field gets the library type `Link` with the record as element (P6 sees
the cycle). Decided semantics (spec 3.1): a counted link (8 bytes, a pointer
to a box `[count][TypeInfo][record]`, or null), used with `Set`, `New`,
`Nothing` and `Is`; `Let` on a link copies a record value into the box
(making the box first if it is `Nothing`); reading through `Nothing` is error
91; copying a record copies its links, so the copies share boxes; boxes are
found by the cycle collector (a doubly linked list is a cycle); a record with
links cannot go to a `Declare`.

```vb
Type Node
    Value As Long
    Next As Node                    ' a Link with element Node
End Type
Dim Head As Node
Set Head.Next = New Node
Head.Next.Value = 5
If Head.Next.Next Is Nothing Then ...
```

**Tests.** V1 (`Len` equal to VB6's); `LenB` and offsets against Clang's C
layout of the same structure (`_Static_assert(offsetof(…))` with
`-fsyntax-only`, a test oracle only); records passed to `GetVersionExW`- and
`GetWindowPlacement`-style APIs.

### 7.7 Objects and classes

**What VB6 does** (V6, V7; `I` = Initialize, `T` = Terminate):

| Case | VB6 |
|---|---|
| `Set o = New C`, then `Set o = Nothing` | `I; made; T1; after`: Terminate runs inside the `Set` |
| `o` holds 1; `Set o = MakeOne(2)` | `I; I; T1`: new first, old ends at the store |
| `MakeOne(3).Ping` | `I; P3; T3; next`: a temporary ends with its statement |
| two objects referring to each other, both dropped; an object referring to itself | no Terminate: VB6 leaks cycles |
| locals `x, y, z` at the end of a procedure | `T` for `z`, `y`, `x` |
| `Erase` of an array of two objects | first element first |
| a Terminate that takes and drops a reference to `Me` | not freed under its own Terminate (RS1): VB6 holds a count |
| a method of global `G` does `Set G = Nothing` | the object lives until the statement ends (RS3) |
| Terminate does `Set Keep = Me` | Terminate runs once; `Keep` stays valid |
| Terminate raises 1234 | the releasing statement sees error 40040 |
| Initialize raises 777 | `New` fails with 777; no Terminate; the variable stays `Nothing` |
| `Static n` in a method | one per object |
| a public field passed `ByRef` as `obj.Field` | a copy; the write does not reach the field |
| three `WithEvents` listeners | called in the order they started listening |
| speed (V5) | `New` + free 1.05 µs; early call 23 ns; late call 0.9 µs |

**Layout** (the `Object` type's `ObjectHeader`; the class's fields follow,
laid out as a `Type`, then hidden fields: method `Static`s, the
event-listener list):

```
+0   LongPtr   dispatch table of the class
+8   LongLong  reference count
+16  Long      flags: TERMINATED, BUFFERED, colour (2 bits), UNLOADED, PINNED;
               changed with atomic or/and in many-thread mode
+20  Long      reserved
+24  LongPtr   SyncLock lock, null until first used; the pending-release link once freeing
+32  LongLong  creation number (program-wide, for the order at program end, 7.11)
+40  the class's fields
```

**`New`**: allocate header plus fields, zeroed; table; count 1; creation
number; `Class_Initialize` through `TryCall`; if it fails, free the object
without `Class_Terminate` and fail with its error (V7). `Dim o As New C`: the
variable starts null; each use tests it and runs `New` when null; after `Set o
= Nothing` the next use makes a new object (S1). In a shared place in
many-thread mode, creation is per variable: the first test is an acquire
load; a creator changes the variable from 0 to a CREATING mark (its thread
number, odd) by compare-and-exchange and runs `New` with no lock held; others
seeing the mark wait in a quiescent wait (7.10) until it changes; if `New`
fails the creator puts 0 back and the waiters retry; the creator's own thread
seeing its own mark (its `Class_Initialize` uses the same variable) creates
again, as VB6 recurses.

**Counting and `Class_Terminate`.** A count changes where VB6 makes one:
`Set`, copying a `Variant` or array holding objects, `ByVal`, and the end of a
temporary, local, field or element. At 0:

1. Set TERMINATED and the count to 1 (the release holds one reference while
   Terminate runs; VB6 does too, RS1). Run `Class_Terminate` at once, on the
   releasing thread, inside the releasing statement, through `TryCall` (3.4).
   This is the same in both thread modes: in many-thread mode the count goes
   down with `lock dec` at the moment the reference is dropped, never later.
2. Drop the held count. If above 0 (Terminate stored `Me`), stop: the object
   lives on, Terminate never runs again for it.
3. At 0, end the fields (the destroy routine) and free the memory; if
   BUFFERED, the cycle collector frees it later instead. In many-thread mode
   "free" retires the memory (3.11, 7.10): only the memory waits for the
   epoch, never the Terminate.

If Terminate cannot even start (error 28), the release completes without it,
and error 28 is the releasing statement's failure. Order: a temporary at the
end of its statement; a replaced reference after the new one is stored;
locals in reverse declaration order; elements first to last; fields in
declaration order. `End` runs no `Class_Terminate` (VB6's documentation;
probed, section 12). Count changes no program can see are removed (borrowed
`ByVal` arguments, 3.4; a local that only passes a reference on). Costs:
`inc` or `dec` and a branch; `lock` forms in many-thread mode (about 20
cycles).

**An error inside `Class_Terminate`** (V6): the releasing statement fails
with error 40040, "Application-defined or object-defined error", as VB6 shows
it there (rule 1); what the release did stays done; an `On Error GoTo`
handler of the releasing procedure receives it as any failed statement, `On
Error Resume Next` continues. The mechanism is the release-failure bit of 3.4:
`Value_Terminate` itself cannot fail, it records 40040 and sets the bit, and
the lowering tests the bit after the release. When the release happens in a procedure's
cleanup at its end, `Err` and the `WasError` flag get 40040 and the procedure
returns normally (VB6's behaviour there is probed, section 12). Terminates run
by the cycle collector, and queued ends of late-written elements (7.5),
belong to no statement: `Err`, the `WasError` flag and the release-failure
bit are saved and cleared before, and restored after, so an error inside is
dropped and can never make an unrelated later statement fail.

**Releasing without recursion.** The release keeps a depth in the context; up
to 64 nested levels it releases at once (VB6's order in every ordinary case),
deeper it queues the object on the thread's pending-release list, linked
through the header slot at +24 (the `SyncLock` block, if any, is freed first;
no thread can hold it, because `SyncLock` holds a count), never through the
count word, which another thread's "count up if not 0" reads. The outermost
release empties the list in a loop.

**Calls.** VB6 has no inheritance. The dispatch table: negative slots hold
one method block per *polymorphic interface* (a class some class names in
`Implements`, numbered in P6), null where not implemented; then the class
`TypeInfo`, destroy, `Invoke` and trace routines, then the public members.

1. **Direct call**: the variable's class is not a polymorphic interface, so
   only that class can be behind it: a plain call LLVM can inline (target
   under 3 ns; VB6 23 ns).
2. **Interface call**: three loads and an indirect call; `Set i = obj` checks
   the entry (error 13); `TypeOf … Is` tests it.
3. **Late call** (`Object`, `Variant`): the member's program-wide number, the
   call kind, the arguments as `Variant`s and a result place go to the
   class's generated `Invoke`, a `switch` that converts with VB6's rules and
   calls; unknown member 438; named arguments map to positions; `CallByName`
   finds the number by one hash lookup (target about 30 instructions plus
   conversions; VB6 0.9 µs).

Public fields: direct in early calls, through generated Get/Let/Set in the
others. `obj.Field` or `Me.Field` passed `ByRef` passes a temporary (V7);
an unqualified field inside the class passed `ByRef` passes its address, with
a count on `Me` for the call (RF1). Default members (`VB_UserMemId = 0`): the
compiler calls them where it knows the class; member 0 in late calls; beside
operators; a value assigned to an `Object` variable calls the default `Let`,
without one error 438 (RF12). `For Each` over an object uses its member with
`VB_UserMemId = -4`, which returns an object implementing the library
interface class `IEnumVariant` (`Function NextItem(ByRef Item As Variant) As
Boolean`); no such member is 438, a wrong enumerator 13; `IUnknown` is a
library interface any reference converts to, so `Set NewEnum =
mCol.[_NewEnum]` works; the library's `Collection` (with `Count` and indexes
as `LongLong`) provides one. Objects are UBE objects only; COM objects come later through a library class (spec 4).

**Events.** A class with events has a hidden listener list of `{listener,
handler table}` entries in listening order. `Set wx = src` on a `WithEvents`
variable removes the listener's entry from the old source and adds it to the
new; entries are not counted references and are removed before the listener
is freed, so events make no cycles. `RaiseEvent`: for each entry present when
it started, count the listener up, call its handler, count down; a listener
removed meanwhile is skipped. A handler that fails makes the `RaiseEvent`
statement fail; later handlers are not called (VB6 ends the process, RF13;
spec 4). In many-thread mode the list changes under a small lock in the source,
never held while handlers run. With no listeners: one load and a test.

**Cycles** (spec 7: cleaned up; VB6 leaks them, V6). A tracing collector would
need stack maps and safe points on every thread; weak references chosen by
the programmer are not VB6. **Decided: trial deletion** (Bacon and Rajan,
2001, synchronous variant; CPython does the same): when a count goes down but
not to 0, the object may be the last thing keeping a cycle alive and becomes
a candidate; a collection subtracts, within the subgraph reachable from the
candidates, every count that comes from inside it; what drops to 0 is
garbage. Stack references are already in the counts: no stack maps, and the
work grows with the candidates' subgraphs.

- **Cycle-capable classes**: P6 builds a graph (class C points to D when a
  field of C can hold a D; `Object`, `Variant` and interface fields can hold
  any); only classes on a cycle, and link boxes, are cycle-capable. Others pay
  nothing.
- **Candidates**: on a count down to above 0 of a cycle-capable object
  without BUFFERED: set BUFFERED (atomic `or` in many-thread mode) and append
  it to the thread's candidate list; if the list cannot grow, collect first,
  else leave it unbuffered (a cycle through it may leak, never crash).
- **Pinned objects** (RF10): `ObjPtr` sets PINNED; a pinned object is never
  garbage, so the VB6 keep-alive idiom (`ObjPtr(Me)` stored, `Set mSelf = Me`,
  revived later) is safe. The library's `ObjectFromPointer(Address)` revives
  such a pointer as a counted reference after checking that the address is an
  object block (8.3); the `CopyMemory` revival of VB6 still works but is
  outside the guarantee.
- **The collection** uses one work stack. A global count of live objects of
  cycle-capable classes bounds the subgraph, so the stack is reserved at that
  size *before* the grey phase; each object is pushed at most once and
  coloured grey when pushed. If the reservation fails, the collection is
  skipped (nothing has changed yet) and retried at the next trigger.
- **Garbage with `Class_Terminate`** (spec 7: Terminate runs when nothing
  refers): each garbage object's Terminate runs once; the collector holds one
  count on each meanwhile; then it checks the set again and frees what is
  still garbage without a second Terminate, keeping any object a Terminate
  stored. The Terminates are queued and run at the next stack-check slow path
  of user code on the collecting thread (the collector sets the context's
  limit high, the same trick as a poll, 7.10), when the thread holds no
  `SyncLock` (else at its `SyncLock` leave), with `Err`, the flag and the
  release-failure bit saved and restored.
  That point is a procedure entry or a back-edge, where user code may run
  anyway, and owned operands make it safe mid-statement (6.14). A form whose
  Terminate is due is queued to the thread that created it.
- **When it runs**: when the program-wide candidate count passes a threshold
  (checked at `New` of a cycle-capable class; starts at 4,096, then twice the
  survivors of the last run), when a thread ends, and at program end. These
  triggers only set a request on the thread (and its trap value, 7.10); the
  collection runs in the stack-check slow path of that thread's next poll,
  where it holds no raw pointer into a shared block. When an allocation fails,
  inside the allocator (runtime core), a collection may run at once, but it
  never waits: in many-thread mode it only *tries* the stop lock, and if
  another stopper holds it, the allocator releases the retired blocks that
  are due, retries once, and then gives error 7. It processes every thread's
  lists.
- **Many-thread mode**: the collector is a stopper (7.10): it stops the other
  threads for the grey, scan and white phases, resumes them all before any
  Terminate runs, and stops them briefly once more for the final check. A
  thread that runs a collection from inside the allocator is not quiescent
  while it does: it never counts as having reported an epoch there.

An object not in a cycle still ends exactly when VB6 would end it.

**Tests.** V6 and V7 logs line for line, except UBE's own lines (cycles
collected, Terminate in garbage, resurrection kept safe); a ring of 1,000,000
objects; a chain of 10,000,000 freed from the head; threads swapping
references between shared objects while the collector runs.

### 7.8 Forms after `Unload`

Forms behave as in VB6 (spec 5; the owner, 2026-12-06: "Let's keep that the
VB6-way."). The rules below are **VB6 as documented, to be measured** before
forms are built (section 12); where a probe shows otherwise, the design
follows the probe. `Unload` runs `Form_QueryUnload` and `Form_Unload` and
closes the window; the form *object* is an ordinary counted object and
survives while anything refers to it, so the dialog idiom works
(`frmDlg.Show vbModal`; the dialog does `Unload Me`; the caller then reads
`frmDlg.Result`).

- The object keeps an UNLOADED flag: its window is gone, its module-level
  variables keep their values. Reading them does not load the form; using
  its window (a control, `Show`, a method that needs the window) loads it
  again (`Form_Load` runs, the flag is cleared), through any reference,
  `Me` included.
- Each form class has a hidden predeclared variable with its name (`Form1`),
  which behaves as `As New`, so `Form1.Show` always works. `Set Form1 =
  Nothing` lets it go.
- **The library's list of loaded forms** (VB6's `Forms` collection) holds one
  reference to each form while it is loaded, and drops it at `Unload`. So
  `Dim f As New Form2: f.Show` in a procedure that then returns leaves the
  form on screen, as in VB6.
- A loaded form keeps the program alive: after `Main` returns, the library
  runs the message loop while any form is loaded (7.11); `DoEvents` runs it
  once.
- `Form_Terminate` runs when the last reference goes (7.7), as for any
  object: for a form held by its predeclared variable, at `Set Form1 =
  Nothing` (or at program end), not at `Unload`.

The rest belongs to the forms design (S10).

### 7.9 Locals, frames and the stack

**Locals** (S1: a local starts empty once, at procedure start; `Dim` does
nothing at run time): each local is an LLVM stack slot of its real type,
zeroed once at entry; plain locals live in registers. At every exit the one
cleanup block ends locals in reverse order. A local given `ByRef` to `CallNew`
lives in a counted heap cell shared by both threads (7.10). **`Static`**: in a
standard module, module data shared by all threads; in a class, a hidden
field per object (V7); zero at start or at `New`. **Module-level and `Static`
data larger than 16 MiB** is allocated from the heap at program start and
reached through a pointer, because LLVM's default code model limits the image
to 2 GB; the program sees no difference.

**`GoSub`** keeps a return stack per call: 8 entries in the frame, then a heap
block growing by doubling. `Return` with an empty stack is error 3; when the
stack cannot grow, error 7 (VB6 native reached 124 million levels, then 7).

**`ByRef`** passes the caller's storage: aliasing is visible at once (V8); an
expression passes a temporary; an element locks its array; `obj.Field` and
properties pass a temporary (V7); an unqualified class field passes its
address with a count on `Me` (RF1); a typed variable to `ByRef … As Variant`
passes a reference `Variant`. The address is always valid for the call.

**The stack: no limit but the machine** (spec 4: "There should be no
stack-limit"). VB6 reserves 1 MiB and gives error 28 when it runs out
(RUNTIME-ERRORS-FILES.md 1). The earlier compiler stopped at 256 calls. Decided:

- **Reservation.** The main thread reserves 1 TiB of address space (`/stack`),
  each `CallNew` thread 64 GiB (`CreateThread` with
  `STACK_SIZE_PARAM_IS_A_RESERVATION`); both are project keys
  (`MainStackReserve`, `ThreadStackReserve`). A reservation costs address
  space only (x64 user space is 128 TiB); pages are committed on demand. With
  this, the realistic end of the stack is a failed commit: the machine's
  memory, which is where spec 4 puts the limit. Address space is finite too:
  about 2,000 threads of 64 GiB fill it. So when a reservation fails,
  `CallNew` retries with half the size, down to a floor of 64 MiB, and only
  below that fails with error 7; a thread with a smaller reservation reaches
  error 28 sooner. The trade-off (more live threads against deeper recursion
  per thread) is set by the project keys. (Whether Windows accepts these
  sizes, and what they cost at start-up and thread creation, is measured,
  section 12. On Linux, `Main` runs on an `mmap`ed stack of the same size.)
- **Committing.** The library commits the stack itself, ahead of use, so a
  failed commit never happens inside arbitrary code (where Windows would
  raise a stack overflow in whatever was running, possibly library code
  holding a lock). The context's stack limit is the committed low end plus the
  margin. When a check fails, the slow path commits the next chunk below
  (`VirtualAlloc(MEM_COMMIT)`, 1 MiB or what the request needs) and moves the
  limit down; if the commit fails or the reservation is used up, the call is
  not made and fails with error 28. `SetThreadStackGuarantee` keeps room to
  report a fault. How explicit commits interact with Windows' guard page is
  measured before S3 (section 12).
- **The margin** is 256 KiB: the frame bound (64 KiB), the reserve for code
  that runs without a check (64 KiB: cleanup, unlock, `SyncLock` leave,
  release, destroy, and every runtime-core procedure, which count as calls),
  the room checked before a `Declare` call (64 KiB), and 64 KiB of slack. So
  cleanup never fails with 28, an array never stays locked, a lock never stays
  held.
- **The check.** Every procedure that calls another or has a frame over 4 KiB
  starts with `cmp rsp, [ctx]` (a relaxed atomic load, so LLVM cannot hoist
  it; an unordered load in a loop with no call was measured hoisted, SC-A13)
  and a branch to the slow path: 2 instructions. A leaf with a small frame
  needs none. Before a `Declare` call the caller checks for 64 KiB more.
  Runtime-core procedures (8.1) have no check and no poll. The slow path tells
  stack growth, a poll request and pending Terminates apart.
- **The frame bound.** Inlining can join frames: measured, 21 nested
  procedures with 3,500-byte locals (each under a 4 KiB threshold) inlined into
  a 73,544-byte frame; two 40 KiB locals made an 80 KiB frame (SC-A7). So:
  every function carries `"inline-max-stacksize"="16384"`, which kept the same
  case at 17,544 bytes (SC-A7); the lowering keeps each procedure's own frame
  at most 16 KiB by moving its largest locals and temporaries (`sret` results,
  `ByVal` record copies, `ParamArray` and late-call argument arrays) to the
  heap, largest first, until the rest fits; and `"warn-stack-size"="65536"`
  is a backstop: if LLVM reports a larger frame, the compiler rebuilds that
  module with the inlined callees marked `noinline`, and only if it still
  fires reports an internal error. With frames at most 64 KiB and a 256 KiB
  margin, no frame jumps past committed stack.
- **`__chkstk`** (4.2) touches the pages of frames over 4 KiB in order.
- **Foreign threads** (callbacks on threads UBE did not start) have stacks UBE
  did not reserve. `CallbackEnter` reads their bounds
  (`GetCurrentThreadStackLimits`), calls `SetThreadStackGuarantee`, and sets
  the limit to the reservation's low end plus the margin. If less than the
  margin plus 64 KiB is left below the current stack pointer, the callback is
  not run: the adapter returns 0 and records error 28 on that thread.

**Tests.** RUNTIME-ERRORS-FILES.md 1: the four recursive procedures reach error
28 far deeper than VB6, the handler catches it, the program goes on; a
recursion that commits more than 8 GiB of stack where the machine allows it;
error 28 under a job-object memory limit; a frame of 1 MiB of locals at level
0; the frame-bound gate (a forced case of the backstop); `GoSub` depth; `Dim`
(S1); `Static` per object (V7); `ByRef` aliasing (V8).

### 7.10 Threads

**Two build modes** (decided in P7b, 6.12). Every safety rule for threads
costs something; VB6 programs and most UBE programs have one thread. The
compiler sees the whole program (no runtime DLL, spec 4), and a program can
only get a second thread through `CallNew` or a callback from foreign code
through `AddressOf`. The library is compiled with the program and follows its
mode through `ManyThreads`.

| Operation | Single-thread mode | Many-thread mode |
|---|---|---|
| object count | `inc`/`dec` | `lock inc`/`lock dec` |
| value with hooks stored into a shared place | plain stores | one atomic exchange (8 or 16 bytes), or a striped lock (larger, 3.3); the old value's hook runs at once in both modes |
| a block the library frees (`Allocator.Free`) | freed at once | retired, reclaimed after every thread has reported |
| array lock | `inc`/`dec` | `lock xadd` with DEAD |
| polls at backward jumps | none | the stack-limit check (2 instructions) |
| `Declare` call | plain | thread state switched with locked instructions, about 40 cycles more |
| pointer loads from shared places | plain | `load atomic unordered` (the same instruction on x86-64) |

A **shared place** is a global, a module variable, a `Static`, a field of an
object, an array element, a `ByRef` parameter's target, and a local given
`ByRef` to `CallNew`. Locals are private to their thread.

**Per thread** (in the context): `Err` and its flag, `LastDllError`, the
allocator heap, the candidate, pending-release and retired lists, the stop
request. **Per call** (in the frame): the error state of 6.13, the `GoSub`
stack. **Shared**, behind the library's own locks: the file-number table,
`Rnd`'s state, the collector's global data, the thread table. The library
never holds one of its locks while program code runs or while it waits in the
OS (`lang-doc/threading.md`).

**Deferred freeing: quiescent-state-based reclamation** (an epoch scheme), in
many-thread mode only. Thread A loads a pointer from a shared variable, B
stores a new value and frees the old block, A reads freed memory: the classic
race, which must never crash.

- A global epoch; each context holds the epoch it last reported.
- Every block the library frees in many-thread mode (old string text, old
  array blocks, `Variant` contents, the memory of an object whose count
  reached 0) goes on the thread's retired list with the current epoch instead
  of back to the allocator. Hooks themselves run at once (3.11): a string's
  `Value_Terminate` and an object's `Class_Terminate` run when VB6 runs them;
  only the memory waits. The elements of an array block taken out of a
  shared place are ended at once too (each exchanged with 0 first); only
  values another thread wrote into the old block late are found at
  reclamation, and their ends are queued to that thread's next poll (7.5).
  Reclamation is runtime core and never runs user code itself.
- A thread **reports** at a poll in user code (the stack-check slow path at a
  procedure entry or backward jump) by copying the global epoch. A thread
  that is **quiescent** counts as having reported every epoch while it stays
  quiescent.
- When every thread has reported epoch e, every block retired before e is
  freed. The thread whose retired list passes a limit asks for the next
  epoch. The epoch never stops a thread; it only waits for reports.

Why it is enough: user code never keeps a pointer loaded from a shared place
across a poll; it is used within its statement and copied, counted ("count
up only if not 0", so an object whose count reached 0 elsewhere reads as
`Nothing`) or locked before user code can run (6.14). Runtime-core procedures
have no poll, so a copy in progress can never have its source freed.

**Quiescent points** are exactly these, and nothing else:

1. A call of a `Declare` procedure from a procedure that uses no memory
   intrinsics (`Mem…`, `ByAddress`), no `Asm`, and is not runtime core. Such
   a procedure holds no raw pointer into a shared block across the call,
   because every pointer it has is owned (6.14). Library procedures that read
   shared blocks through intrinsics and then call the OS (a conversion that
   passes a `Collection` key to `VarBstrCmp`) are not quiescent there, and
   the epoch waits for them.
2. A wait or blocking OS call inside a library procedure marked
   `Attribute P.UBE_QuiescentCalls = True`, which promises it holds no such
   pointer at that call (it copies what it needs first): waiting for a
   thread, a `SyncLock` acquire that blocks, an `As New` creation wait (7.7),
   the wait for the stop lock *when entered from a poll*, `Sleep`, and every
   library call that can block in the OS: console and pipe reads (`Input #`,
   `Line Input #`), `MsgBox`, waits for processes, file reads and writes. A
   library gate lists the OS functions that can block and checks that each
   call of one is in a marked procedure. The attribute is open to every
   program (2.5) and, like intrinsics, a wrong promise is outside the
   guarantee.

A quiescent wait is allowed only where the thread holds no raw pointer into a
shared block. Runtime core waits quiescently only where it holds none: at a
poll and in a `SyncLock` acquire. Inside the allocator and the block
primitives it never does: there the stop lock is only tried, never waited for
(7.7), so a thread inside the allocator can never count as having reported
while it copies from a shared block.

A thread at a quiescent point is also **stopped** for a stopper: it may not
touch UBE values until it has switched back, and switching back waits while a
stop is in force.

**Polls and stopping the other threads.** Stoppers are the cycle collector
and the IDE's Break. Each thread's state word says **running**, **stopped**
(at a poll, waiting for the stop to end) or **quiescent** (at a quiescent
point). The handshake, with every step sequentially consistent (x86 lets a
later load pass an earlier store, so plain stores and loads could lose a
request):

- **Asking.** A stopper takes the global stop lock (from a poll this wait is
  quiescent, so two stoppers never wait on each other; from runtime core it
  is only tried), sets the global "stop in force" word with `xchg`, *then*
  reads the thread states. For each running thread it sets the request word
  with `xchg` and writes the trap value into its stack limit with `xchg`. It
  then waits until every other thread's state is stopped or quiescent,
  reading the states again each time one changes.
- **The slow path** restores the real limit with `xchg`, then reads the
  request word with a sequentially consistent load, and only then acts: it
  sets its state to stopped with `xchg`, acknowledges the request, and waits
  while "stop in force" is set. It calls nothing before the limit is
  restored, so it cannot re-enter itself.
- **Quiescent points** switch the state to quiescent with `xchg` on the way
  in. On the way back: (1) wait while "stop in force" is set; (2) switch
  quiescent to running with `lock cmpxchg`; (3) read "stop in force" with a
  sequentially consistent load; if it is set, switch back to quiescent with
  `xchg`, acknowledge any request, and start again at (1). So a thread that
  switched to running just as a stop began never makes the stopper wait for a
  poll it will not reach: either the stopper saw it quiescent, or the thread
  sees the stop and goes back to quiescent, which the stopper's loop accepts.
  `CallbackEnter` (8.2) does the same.
- **Resuming** clears "stop in force" and wakes the waiters.
- **The thread table.** `CallNew` and a thread's end change the table. They
  first wait while "stop in force" is set, then take the table lock, then
  check "stop in force" again: if it is set, they release the lock and wait
  again. A stopper takes the table lock only after setting "stop in force",
  so it never waits on a thread that waits on it.

The thread-race gate runs these interleavings deliberately: a stop requested
while a target switches back from a `Declare` call in a tight loop, while it
enters a callback, and while it starts a thread.

**`SyncLock`** (rules in `lang-doc/threading.md`). An object's lock is made on
first use and installed in the header by one compare-and-exchange. It is a
Windows `SRWLOCK` plus the owner's thread number and a 64-bit depth, so the
owner may enter again. Enter: count the object up (it must not be freed while
locked or waited on), then acquire: one compare-and-exchange when free; when
it must wait, the wait is quiescent (above), so a holder stopped at a poll
never blocks a stop. Leave: depth down, at 0 release, count down; on every
exit path. `SyncLock Nothing` is error 91 and skips the block (spec 3.4).

**`CallNew` arguments.** `ByVal` arguments are copied or counted before the
worker starts. A `ByRef` argument that is a local of the procedure running
`CallNew` lives in a counted heap cell from that procedure's start, shared by
both threads. A global, module or `Static` variable is passed by address. A
`ByRef` argument that is itself a `ByRef` parameter, an array element or a
field is refused at build time (decided by never crash): its storage may be
freed after the caller returns (the caller's caller ends, the array is
`ReDim`med, the object is released) while the new thread still writes to it,
and a copy would silently break `ByRef`. The diagnostic suggests copying into
a local first. `lang-doc/threading.md` promises more and is corrected (11.4).

**Tests.** Threads write shared `String`, `Variant`, array and object
variables without locks for a fixed time while others read, copy, `ReDim`
and pass them `ByRef`: no crash, no leak (allocator counters at zero), every
value read is a whole value some thread wrote; nested `As New` and `SyncLock`
while the collector stops threads; a stop requested while the target enters
and leaves `Declare` calls in a tight loop. All in the allocator's checking
mode.

### 7.11 Program start and end

1. Process entry (`UbeStart`, a foreign procedure in `win-lib`, 8.2): the main
   context, the stack limits, the CPU check (a diagnostic and exit on a
   processor without `cmpxchg16b`), `MXCSR` at its default; module data is
   zero already; large module data is allocated (7.9).
2. `Main` runs; its result is kept.
3. While any form is loaded, the message loop runs (`lang-doc/threading.md`,
   7.8).
4. The program waits for every worker (`lang-doc/threading.md`: a program
   does not end while a worker is alive).
5. Global and module variables are released, **newest object first**: each
   global holding an object is ordered by the object's creation number,
   highest first, then released; other globals (strings, arrays) after,
   module by module. This matches VB6 in every measured case (SC-B14:
   assigned in reverse order, released in reverse; created 11, 12, 21, 31 but
   assigned 31, 21, 12, 11, released in reverse creation order); VB6's
   irregular order in RF14 fits its reuse of freed object memory, which UBE
   does not imitate (spec 4).
6. A last cycle collection, with its Terminates; then the main thread runs
   its queue of pending element ends and those handed to it (7.5).
7. From here on, a callback from foreign code returns 0 at once: until now
   Terminates may have sent `WM_DESTROY` and needed callbacks.
8. Every numbered file still open is flushed and closed (VB6 closes them,
   RUNTIME-ERRORS-FILES.md 2).
9. `ExitProcess` with `Main`'s result.

**`End`** runs no `Class_Terminate` (VB6) and goes to step 7 at once, then 8
and 9. `ExitProcess` ends any other threads with the process. This is VB6's
`End` ("stops execution") applied to a program with threads: rule 4 above
describes the normal end, and `End` is the explicit exception;
`lang-doc/threading.md` is corrected to say so (11.4). A file whose lock
another thread holds at that moment is skipped, not waited for.

---

## 8. The library and the operating-system layer

### 8.1 Layout and rules

The owner, 2026-12-05: "I also think we should get rid of the 'runtime' as a
seperate module. It should be part of the standard library and its
OS-suppporting sub-libraries." So:

```text
std-lib\UBECore.UBE           the library's project file
std-lib\src\portable\         everything that is the same on every OS: the native types
                              (String, Variant, Array, Object, Currency, Date, Link), TypeInfo,
                              Machine (intrinsics), CompilerSupport, OperatorRules, SoftFloat,
                              the allocator's logic, reference counting, the cycle collector,
                              deferred freeing, conversions, the VB6 functions and objects
std-lib\src\win-lib\          Windows: process and thread entry, callbacks, pages, threads,
                              locks, the thread-local slot, files, processes, the console,
                              oleaut32 conversions, memcpy and kin, __chkstk, _fltused
std-lib\tests\                the library's gates
```

Later `lin-lib` and `mac-lib` sit beside `win-lib`; the library project names
the OS sub-library per target (a project-file detail decided with the second
target). From S3 on, entry, memory and threads are in `win-lib`. There is no
`runtime` folder and no runtime inside the compiler.

**The runtime core.** The allocator and what it depends on cannot use
strings, arrays, `Variant`s or objects (they would allocate while
allocating). Such modules carry `Attribute UBE_RuntimeCore = True`; the
compiler checks that they use only core kinds, `LongPtr` addresses, records of
those, intrinsics, `Asm` and other runtime-core modules, and contain nothing
that allocates. Runtime-core procedures have no stack check and no poll; they
never recurse without a bound; their deepest use fits the 64 KiB core
reserve of the stack margin (7.9). **Runtime core never runs user code**: it
calls no procedure outside runtime core, and never a hook or a
`Class_Terminate` through an address; the compiler checks the first, and the
library's own gates check that no runtime-core procedure reaches `TryCall`,
`CallCopy` or `CallEnd`. Where user code must run as a consequence of
runtime-core work (a late-written array element found at reclamation, 7.5;
garbage found by the collector, 7.7), runtime core only queues it, and it runs
at the thread's next poll in user code. The release that runs
`Class_Terminate` (counting down to 0, the pending-release list) is therefore
ordinary library code built on runtime-core primitives: ordinary in what it
may use, but, as every `Value_Terminate`, compiled without a stack check and
run from the reserved part of the stack margin (3.4, 7.9), and it calls
`Class_Terminate` only through `TryCall`, which has its own stack check. This turns a class of
hangs and crashes into build errors.

| Runtime core | Ordinary library (all of UBE) |
|---|---|
| allocator, pages and segments | string functions (`Mid`, `InStr`, `Replace`, …) |
| block primitives of strings, arrays, objects | conversions, formatting, parsing |
| the cycle collector's marking and freeing (its Terminates are queued) | `Variant` operators |
| epochs, retired lists and reclamation (late element ends are queued) | numbered files, `Print #`, `Input #` |
| the queues of pending ends and Terminates | the release that runs `Class_Terminate`, the pending-release list, running the queues at a poll |
| | `Err` and VB6's error texts |
| polls, the stop handshake, `SyncLock`'s lock | `Collection` and the other VB6 objects |
| the OS layer for memory and threads | the public thread procedures |

**A library procedure never clears its caller's `Err`.** VB6's built-in
functions leave `Err` alone unless they fail; in UBE an `On Error` statement
clears `Err` (spec 3.4). So a library procedure that handles an error inside
itself saves the caller's `Err` and flag first and restores them before it
returns, unless it reports a failure of its own. A gate sets `Err`, calls every
such procedure and checks `Err` is unchanged. This is what makes the
compiler's check of 5.8 sound.

**Reporting a failure from library code.** Under spec 3.4 rule 4, `Err.Raise`
in a procedure with an `On Error Resume Next` in effect continues with the
next statement instead of leaving. A library procedure that uses `On Error
Resume Next` and then must report a failure therefore writes `On Error GoTo
0` (or `GoTo -1` inside a running handler) before its `Err.Raise`. The same
holds for the compiler's UBE host (`FileExists`, 5.8). A check in the
library's gates flags an `Err.Raise` reachable under `Resume Next`.

### 8.2 Process start, threads and callbacks

These run where no UBE context exists yet. They are foreign procedures (2.6)
in `win-lib`, written in plain UBE with intrinsics and `Asm`:

- **`UbeStart`** (exported, the `/entry`): allocates the main context, sets
  the stack limits (7.9), checks the CPU and `MXCSR`, sets up the
  thread-local slot, and enters `Main` through `EnterWithContext`; then the
  end sequence (7.11).
- **Thread entry**: `CreateThread` calls it with the platform convention; it
  makes the worker's context and enters the `CallNew` procedure.
- **`CallbackEnter` and `CallbackLeave`**, called by the per-signature adapter
  the compiler writes for each signature used with `AddressOf` (the adapter
  only moves arguments; the duties are library code):
  1. Find the thread's context in the thread-local slot. For a thread UBE did
     not start, make one, register `FlsAlloc`'s exit callback, and set its
     stack limits (7.9, foreign threads). If no context can be allocated (the
     machine is out of memory), the callback is not run: the adapter returns
     0 at once and records nothing, because there is no context to record it
     in. (A shared fallback context would need a lock, and a window procedure
     holding it that calls `SendMessage` to a window of another thread would
     wait for that thread's callback, which waits for the lock.)
  2. Switch the thread from quiescent to running by the procedure of 7.10
     (wait while a stop is in force, switch, check again). Switch back on the
     way out.
  3. From end step 7 (7.11) on, return 0 at once.
  4. Too little stack: return 0 with error 28 recorded (7.9).
- **The FLS exit callback** runs under the loader lock, so it calls only
  `Declare`s bound at load (8.4), never binds one lazily; it takes the
  thread-table lock, hands the dying thread's retired list and its queue of
  pending ends (unrun: no user code may run under the loader lock, 7.5) to
  the global list, its candidates to the collector, its heap pages to the
  abandoned list, and frees the context.

**What a procedure named by `AddressOf` may take** (foreign code calls it
with C types, never with UBE blocks): numbers, `LongPtr`, `Boolean`, records
without fields that have hooks (by address), and `ByRef` to those, passed as
they are. Refused at build time: `ByVal … As String` (foreign code passes a
`char*` or `wchar_t*`, never a BSTR, and the text would be read with a garbage
length at pointer - 4), parameters of object, `Variant`, array or
hooked-record type, and `String`, object, `Variant`, array and record return
types. The diagnostic names the usual reason, the `ObjPtr(Me)`-as-`lParam`
idiom, and points to `ByVal … As LongPtr` plus `ObjectFromPointer` (7.7).
VB6 accepts these and crashes when foreign code passes what it did not
expect; the refusal is listed in spec 4. A parameter declared `Long`
whose name or use suggests a pointer or handle (`hWnd`, `lParam`, `wParam`,
`lp…`) gets the same warning as in a `Declare` (8.4): foreign code passes 64
bits there, and a `ByVal … As Long` keeps only the low half.

### 8.3 The allocator

`HeapAlloc` costs about 40-80 ns per pair (estimate), a call into `ntdll`
each time, no capacity and a different API per OS. **Decided: UBE's own**, of
the `mimalloc` kind (Microsoft Research, 2019), in the library: per-thread
pages of same-size blocks, a free list per page, frees from other threads on a
separate atomic list; the common path is about 10 instructions with no atomic
instruction. It gives the capacity of a block (its size class), 16-byte
alignment, a checking mode and one design for every OS. `HeapAlloc` stays the
measured baseline its gate must beat.

- **Segments**: 4 MiB of address space, reserved with `VirtualAlloc`, aligned
  to 4 MiB, committed 64 KiB at a time. A block's segment is found by masking
  its address; the segment header gives its page and size class.
- **The segment map**: one bit per 4 MiB of the 128 TiB user address space (4
  MiB of reserved memory, committed on demand). Before a free, the library
  checks the bit, so a foreign pointer that reaches a free is never read
  through (no fault on unmapped memory) and never freed; checking mode reports
  it. `ObjectFromPointer` uses the same map.
- **Size classes**: 16-byte steps to 128 bytes, then four per doubling to 128
  KiB; 128 KiB to 2 MiB take whole pages; above, their own `VirtualAlloc`.
  Sizes are 64-bit: a block of any size the OS will give.
- **Per thread**: a heap in the context, one current page per size class;
  allocate pops a free list (about 6 instructions); same-thread free pushes on
  the page's local list; a free from another thread pushes on its remote list
  with one compare-and-exchange (no remote path in single-thread mode). An
  ending thread's pages go to an abandoned list for adoption.
- **Out of memory**: free the retired blocks that are due, ask for a cycle
  collection, try once more; then error 7 (strings: 14), as
  `lang-doc/managed-memory.md` requires. Recording an error never allocates.
- **Checking mode** (test gates, chosen at build time): freed blocks filled
  with a pattern checked when reused, a guard word after each block, delayed
  reuse. **Counters**: blocks and bytes in use per class, so a gate checks that
  a program ends with nothing left.

### 8.4 The operating-system layer

**Windows** uses `kernel32.dll`: `VirtualAlloc`, `VirtualFree`;
`CreateThread`, `ExitThread`, `GetCurrentThreadStackLimits`,
`SetThreadStackGuarantee`, `TlsAlloc`, `TlsGetValue`, `TlsSetValue`,
`FlsAlloc`; `AcquireSRWLockExclusive`, `ReleaseSRWLockExclusive`,
`SleepConditionVariableSRW`, `WakeAllConditionVariable`,
`WaitForSingleObject`, `CloseHandle`; `LoadLibraryW`, `GetProcAddress`;
`WideCharToMultiByte`, `MultiByteToWideChar`, `GetACP`; the file functions;
`GetLastError`, `GetCommandLineW`, `GetConsoleProcessList`, `ExitProcess`.
This needs Windows 8 or later (`GetCurrentThreadStackLimits`; 64-bit 8.1 and
later also require `cmpxchg16b`).

**Locale-dependent conversions come from `oleaut32.dll`**, as VB6 takes them
(`VarBstrFromR8`, `VarR8FromStr`, `VarDateFromStr`, `VarFormat`, `VarBstrCmp`
and their kin; `SysAllocStringByteLen` and `SysFreeString` for the `Declare`
boundary). Re-implementing them would need a probe per function and still risk
small differences; `oleaut32` is part of Windows and `Dependencies.md` allows
it. UBE's 16-byte `Variant` is converted to the 24-byte Windows `VARIANT` at
the call where one is needed. A port re-implements these, checked by the same
probes. Whole-number `CStr` is UBE code (exact and locale-free in VB6 as
well), which keeps the common case fast (10.1). `CStr` of a `Double` or
`Single` calls `VarBstrFromR8` (`VarBstrFromR4`) except for a zero, which it
writes as `0` itself: the 64-bit `oleaut32` writes a negative zero as `-0`,
VB6 as `0` (spec 4). `SoftFloat`'s text follows the same rule (6.9).

**Binding.** A `Declare` is bound when first called, as in VB6 (RF2):
`LoadLibraryW` and `GetProcAddress`, cached per call site. A missing DLL is
error 48 (53 when the file is not found), a missing entry point 453, both
catchable, and the program starts even if a DLL it may never call is
missing. This holds for the program's and the library's `Declare`s alike,
`oleaut32` included, so a program that never converts by locale never loads
it. The only exception is a `Declare` marked `Attribute Name.UBE_BindAtLoad =
True` (open to every program): it is bound through an import library at load
time. The library marks exactly what must work before lazy binding exists or
under the loader lock: the `kernel32` functions of the runtime core, of
`UbeStart`, of the thread entry, of the callbacks and of the FLS exit
callback, and `LoadLibraryW` and `GetProcAddress` themselves.

**`Declare`s written for 32-bit VB6** use `Long` for pointers and handles.
Decided (each follows from never crash or from rule 1):

- A `Long` (or narrower) scalar variable or field passed `ByRef` to a
  `Declare` goes through an 8-byte temporary initialised from the variable
  (sign-extended), and after the call its low 32 bits are stored back. An API
  that writes 8 bytes (`ByRef phkResult As Long`, RF2) then cannot damage
  memory, in/out values (`lpcbData`) keep working, and a handle such as
  `&HFFFFFFFF` comes back as -1, not as 4294967295 failing a range check.
  The temporary is an allocator block with a guard word after it, checked
  after the call (error 5 if damaged, as for the ANSI copy, 7.3), so an API
  that treats the parameter as the start of a larger buffer cannot overrun
  into other memory. An API that keeps the address after it returns
  (overlapped I/O's `lpNumberOfBytesTransferred`) would write into a freed
  temporary; the compiler warns at a `Declare` that has both such a `ByRef …
  As Long` and an `OVERLAPPED` parameter, pointing to `LongPtr` and a variable
  that lives long enough. Array elements are passed as they are, because the
  buffer idiom (`CopyMemory … arr(0)`, `GetDIBits`) needs the real element
  address.
- `Declare`s of `msvbvm60.dll` (`GetMem1/2/4/8`, `PutMem1/2/4/8`,
  `VarPtrArray`, …), which cannot load into a 64-bit process, are bound to
  library procedures with the same names and meaning.
- A `Variant` parameter of a `Declare`, an array `()` parameter and a record
  with `Variant`, object or array fields: VB6 passes a 16-byte VARIANT, a
  SAFEARRAY and its own record image. The design is a boundary copy built at
  the call: a 24-byte Windows `VARIANT` (tag and value, strings as BSTRs), a
  Windows SAFEARRAY descriptor over the array's data (error 6 if a bound does
  not fit its 32-bit field), and a C-layout record image, each converted back
  after the call as the `String` copy is. What VB6 passes in each case is
  probed first (section 12) and the boundary is built in S8; until then the
  compiler refuses them with a diagnostic that says so.
- The compiler warns at each `Declare` parameter declared `Long` whose name or
  use suggests a pointer or handle (`h…`, `lp…`, `p…`, a value from `VarPtr`,
  `StrPtr`, `ObjPtr`), pointing to `LongPtr`, as 64-bit VBA requires.
- There is no mode that keeps a program below 2 GB for such code (spec 4;
  the owner, 2026-12-06: "No. UBE is not intended to be able to flawlessly
  run any badly written VB6-program."). Old code that stores `StrPtr`,
  `VarPtr`, `ObjPtr` or a handle in a `Long` gets error 6 when the value does
  not fit, plus the warning above at build time. (Such a mode would not have
  worked fully anyway: measured, SC-L4, with `/LARGEADDRESSAWARE:NO`, `ntdll`
  stays above 2 GB and forwarded `GetProcAddress` results are high.)

**Ports.** Each OS facility sits behind a small `win-lib` module (pages,
threads and the thread-local slot, locks and waiting, text conversion, files,
processes, console); a port replaces these: Linux with `mmap`, `clone` or
`pthread`, `futex`; macOS through `libSystem`, its only supported OS
interface. No C runtime on any OS. What "the ANSI code page" means there
(probably UTF-8) is settled with the port.

### 8.5 Files

`Print #`, `Write #`, `Input #`, `Line Input #`, `Put` and `Get` of text
convert between UTF-16 and the ANSI code page, as VB6 (RUNTIME-ERRORS-FILES.md
3.3); binary `Get` into a `Byte` array does not convert; records use VB6's
packed image (7.6). By spec 4:

- `LOF`, `Seek`, `Loc`, `FileLen` and record numbers are a `Long` when they
  fit and a `LongLong` otherwise (spec 4; the library computes them in 64
  bits, as 7.3 says for lengths); files beyond 2 GB and 4 GB work.
- A record length (`Len =`) may be any positive length; VB6's `Len = 32768` is
  error 6 only because VB6 holds it in an `Integer` (RUNTIME-ERRORS-FILES.md
  8), which spec 4 removes. `Len = 0` stays error 5 and `Len = -1` is accepted,
  as VB6.
- File numbers may be any positive number; `FreeFile` returns VB6's ranges
  first (1-255, or 256-511 with `FreeFile(1)`) and continues above them when
  those are used up, where VB6 gives error 67.
- Length fields inside VB6's file formats (a `String`'s 2-byte length in a
  record, the counts in an array header) are format: written exactly; a value
  that cannot fit its field is a catchable error (7.6).
- The rest of the measured behaviour (sharing rules, `Seek` after `Append`,
  RUNTIME-ERRORS-FILES.md 8) is VB6's, line for line.

---

## 9. Testing, including the VB6 comparison suite

### 9.1 The kinds of test

The chain builds and verifies the compiler (5.3) and runs no other tests: it
must "just work" for a person who only wants the compiler. Tests are separate,
in PowerShell, as the root `CLAUDE.md` allows:

1. **Bootstrap gates**: "seed builds", "project lists agree", "shared source
   profile", "Whole agrees", "internal errors", "nesting limits", "chain".
2. **Compiler gates** (`compiler\tests\`) and **library gates**
   (`std-lib\tests\`), each a folder with `check.ps1`, run by `run-gates`
   (only the gates a change can affect, each whole). They use
   `bootstrap\bin\UBE.exe` or a compiler given on the command line (the seed,
   until S6).
3. **The VB6 comparison suite** (9.2).

Every crash found by any test gets its own small regression test that crashed
before the fix.

### 9.2 The VB6 comparison suite

Run the same program through VB6 and UBE; require the same answers except
where `language-spec.md` says UBE differs.

```text
compiler\vb6-measurements\
  probes\
    ProbeOutput.bas              R "name", value  -> one line "name=value"
    numbers\overflow-integer\
      Probe.vbp, Probe.UBE       the same source list for VB6 and UBE
      Main.bas                   Sub Main; each test in its own procedure
      vb6-native.txt             recorded output of the VB6 native build
      vb6-pcode.txt              recorded output of the VB6 P-code build
      ube-differences.txt        lines where UBE differs: name, UBE value, spec section
  run-probes.ps1
```

- A probe is valid VB6: `Sub Main` writes `name=value` lines through
  `ProbeOutput.bas`; every test procedure uses `On Error Resume Next` or `On
  Error GoTo` and records `Err.Number`, so VB6 never stops with a message box;
  locale-dependent values carry the prefix `locale:`; pointers appear only as
  comparisons. `ProbeOutput` has typed procedures (`RLong`, `RText`,
  `RBool`, `RDouble`, …), not a `Variant` parameter, so probes run on the new
  compiler from S3, long before `Variant` exists (S8). Probes of `Variant`
  behaviour also use `ProbeVariant.bas` (`Rv`: the error, or `TypeName`,
  `VarType` and a value written without regional settings), and the classes
  `ProbeClass.cls` (no default member) and `ProbeDefault.cls` (default member
  4), all in `probes\`. `Main.bas` holds the module `ProbeMain`: VB6 refuses a
  module named `Main` ("Main can't be module, type, project, or form name",
  measured 2026-12-06).
- `run-probes.ps1 -Record` (needs VB6) builds each probe native and P-code,
  runs both and writes the records. Every run has a time limit (default 60
  s); its outcome is output, "crashed" (with the exit code) or "timed out".
  Some VB6 behaviours end the process (RF13), so "crashed" is a recorded VB6
  result like any other; for UBE it always fails the probe.
- `run-probes.ps1` (needs only UBE) builds each probe at levels 0 and 2, runs
  it, and compares each line with the record after applying
  `ube-differences.txt`. `locale:` lines are compared only under the recorded
  locale. A line in `ube-differences.txt` must name a section of
  `language-spec.md`.
- **Floating point** (spec 4): a probe that prints a `Single` or `Double`
  result also prints its operands' bits; a last-bit difference from VB6 is
  accepted, and only then, when UBE's value equals the SSE2 result PowerShell
  computes from the same operands. For `^`, `Exp`, `Log`, `Sin`, `Cos`, `Tan`
  and `Atn` (lines marked `math:`), the probe also prints the exact value
  (the multi-precision evaluation of 6.9, rounded to `Double`), and UBE's
  value is accepted when it is within 1 unit in the last place of that exact
  value **and** equals what UBE's constant folder gives for the same
  arguments (`SoftFloat`, 6.9). VB6's value is recorded for information only:
  its x87 `fsin`, `fcos` and `fptan` reduce large arguments with a 66-bit pi
  and can be many units off, so it is not the reference. These lines cite the line for these functions in spec 4. Results for decimal
  literals and text converted to numbers (`literal:`) are accepted when UBE
  gives the nearest `Double`, citing spec 4.
- **Where VB6 native and P-code disagree** the line is marked "split" and
  fails with "VB6 builds disagree; the spec must decide" until the spec
  decides it, as section 3.13 did for the order of evaluation.
- The records are checked in, so the suite runs without VB6. The measurement
  files point to the probes that prove them. Every finding becomes a probe;
  every VB6 statement, operator and function gets probes as it is built.

`Probe.UBE` files exist because UBE reads only `.UBE` projects; they go when
UBE reads `.vbp` files. The largest comparison is the chain itself: generation
1 against generation 2.

### 9.3 Gates

| Gate | Checks | Against | Section |
|---|---|---|---|
| seed builds | VB6 `/make` of the bootstrap; console, large-address-aware; reports the count of unique public names and reads "exit 1, empty log" as VB6's name limit (RB9) | VB6 | 5.4 |
| project lists agree | `.vbp` and `Compiler.UBE` list the same shared files in order | — | 5.10 |
| shared source profile | forbidden words and forms, implicit floating point, non-ASCII bytes, LF-only lines | the profile | 5.7 |
| Whole agrees | every `Whole` operation on edge values and 10,000 pairs, VB6 and UBE builds | VB6 `Decimal` | 5.6 |
| floating-point folding | `SoftFloat` against SSE2 bits for every operation and conversion, edge values, subnormals, 1,000,000 random pairs; identical output from the seed and UBE | PowerShell (SSE2) | 6.9 |
| internal errors | `/testfault` in each phase, both builds: exit code 3, no output | 5.8 | 5.8 |
| nesting limits | sources at each walk's limit and one past it, through the seed: a diagnostic, never a crash | 5.8 | 5.8 |
| chain | seed, generations 1-3, byte identity, negative control, times | itself | 5.3 |
| root and LLVM | no root, `/root`, LLVM missing, wrong major version, a lazily bound second DLL | 5.9 | 5.9 |
| determinism | schedule test; two differently named folders at levels 0 and 2 | itself | 6.17 |
| diagnostics | one source per code: code, line, column | expected | 6.20 |
| front-end fuzz | cut, swapped, corrupted sources and project files: diagnostics or success, never a crash or hang | never crash | 9.4 |
| pass dumps | `/dump:*` of small sources | expected | 6.15 |
| scanner and `#If` | E8, E12, S2-S8, S11; same answer in `#If` and `Const`; the new forms and a program's own `Asm`, `SyncLock`, `CallNew` | VB6, spec 3.14 | 6.3 |
| declarations | names declared twice in one scope, and names outside ASCII, as VB6 (probe `declarations`) | VB6 | 6.6 |
| constants | `EXPRESSIONS.md` summary table in `Const`, `Optional`, `Enum`, statement; E10; declared types, `DefType`, fixed-length strings and arrays, records (probe `constants`) | VB6, spec 3.10, 3.11, 4 | 6.7, 6.10 |
| agreement | folded constant = inline code = library routine, every operator and kind, `CStr` of constants | itself | 6.9 |
| order and silent errors | E3, E4, E5, E14, C1; one probe per rule of spec 3.4 and per row of 6.13's tables, including `On Error GoTo -1` | spec 3.4, 3.13, VB6 | 6.13 |
| native types | a program's own type with every hook, operator, conversion, element type and literal header; `Option Bits` (widths 8, 24, 64, 65, 128, 300), `Option Size`, `Value_Read` and `Value_Write` in every situation of 3.16; the build messages of 3.15 | expected | 3, 3.16 |
| code shape | `llvm-objdump` of level-2 probes: no unexpected calls in `s = a & b`, `Set o = Nothing`, `c = c + 1` | 3.14 | 3.14 |
| assembly | blocks, jumps to labels, calls, whole-assembly procedures with unwind directives; `__chkstk` with frames of 4 KiB to several MiB | 4.3 | 4 |
| debug information | `llvm-pdbutil`; `lldb` breakpoint and variable reads | expected | 6.18 |
| numbers | every operator × pair of kinds × values; E9, N2-N6 | VB6 with spec 3.10, 3.11, 4 | 7.2 |
| value layout | `Len`, `LenB`, offsets, strides | VB6 for `Len`; Clang for `LenB` | 7.6 |
| strings | V2; ANSI round trips; `Asc`/`AscB`; `Mid$ =`, `LSet`, `RSet` on a `String`, a `String * n` record field and a `Variant`; `p = p & F()` where `F` changes `p` | VB6 | 7.3, 3.6, 3.7 |
| no libcalls | a probe of every LLVM operation of 6.16's table, every intrinsic and every library math function, levels 0 and 2, linked with `/nodefaultlib`: zero unresolved symbols | 6.16 | 6.16 |
| variant bytes | V4; `Put`/`Get`; `ByRef … As Variant` | VB6 | 7.4 |
| array locks | V3 and C2; the orphaned-block case | VB6, 7.5 | 7.5 |
| object lifetime | V6, V7 logs; 40040 in a statement and at a procedure's end | VB6 plus UBE's own lines | 7.7 |
| cycles | rings, self-references, Terminate in garbage, resurrection, pinned objects | 7.7 | 7.7 |
| deep structures | 10,000,000-object chain; deeply nested `Variant` arrays | never crash | 7.1 |
| stack | error 28 depth and survival; growth past 8 GiB where possible; a memory-limited job; 1 MiB of locals at level 0; the frame-bound backstop; `GoSub` depth | VB6 and 7.9 | 7.9 |
| thread races | 7.10's tests, including stops during `Declare` loops and nested `As New`/`SyncLock` | never crash; counters at zero | 7.10 |
| callbacks | from a foreign thread, a small-stack thread, during a stop, re-entered through `SendMessage`, after end step 7; refused parameter kinds | never crash | 8.2 |
| allocator | random allocate and free across threads in checking mode; a foreign pointer freed; out of memory under a job-object limit gives error 7 | never crash | 8.3 |
| Declare binding | missing DLL (48 or 53), missing entry (453), caught by `On Error`; the 8-byte write through a `Long`; `msvbvm60` names | VB6, 8.4 | 8.4 |
| files | record images; positions beyond 4 GB; `FreeFile` beyond 511 | VB6, spec 4 | 8.5 |
| library keeps `Err` | 8.1 | 8.1 | 8.1 |
| speed | 10.1, both thread modes | VB6's times | 10.1 |
| self-build time | the chain's times and `/timings`, recorded | 10.2 | 10.2 |

### 9.4 Which gates run, and never-crash testing

The owner's rule stands: run only the gates a change can affect
(`run-gates -Since`), each whole. A change in `bootstrap\host\` or shared
compiler source runs the bootstrap gates; a change in `std-lib\` runs the
library gates and the chain.

A fuzz driver (PowerShell, later a UBE program) cuts, swaps and corrupts real
source and project files and runs the compiler on each: every run ends with
diagnostics or success, never a crash, never a hang past the time limit. The
same driver runs generated programs with random inputs against the library
gates in checking mode.

---

## 10. Performance targets

### 10.1 Generated code against VB6

Measured on the owner's machine, VB6 native code, default options (V5). UBE
must be no slower than VB6 on any line; the last column is what this design
should reach (estimates). The benchmark runs in both thread modes.

| Work | VB6 (measured) | UBE target |
|---|---|---|
| `s = s & "x"`, 200,000 times | 1,188 ms | under 5 ms (append in place) |
| `n = n Xor (i And 255)`, 100,000,000 times | 94 ms | about the same |
| `d = d + i * 0.5`, 50,000,000 times | 250 ms | about the same; the per-operation test must not double it |
| `n = Add1(n)`, 50,000,000 calls | 62 ms | under 62 ms |
| `Set o = New Class1: o.Id = i`, 2,000,000 times | 2,110 ms | under 150 ms |
| `n = o.Twice(…)`, 20,000,000 early-bound calls | 468 ms | under 70 ms |
| `n = ob.Twice(…)`, 2,000,000 late-bound calls | 1,828 ms | under 200 ms |
| `v = v + 1`, 20,000,000 times (`Variant`) | 219 ms | under 219 ms |
| `s2 = "abc" & CStr(i And 7)`, 5,000,000 times | 500 ms | under 300 ms; whole-number `CStr` is UBE code, not an `oleaut32` call (8.4) |
| `d = x ^ 2.5` and `d = x ^ 3`, 10,000,000 times each | to be measured (S1) | no slower than VB6; the run-time `^` runs 6.9's sequence on SSE2 |

### 10.2 The compiler's own speed

**Measured on the earlier compiler** (A.2, A.3; removed 2026-12-06): its self-build took 51-55 s (A.2) for about
25,000 lines; its seed compiled its package in 29.7 s (6.4 s before
Clang, M2), its UBE-built compiler in 62.1 s (21.6 s before Clang, M3);
its LLVM text for the compiler was 30 MB (3.7 s at level 0, 41.3 s at
level 2 in one Clang process, L4). Part of that time was its runtime (a list
walk per string use, every local an atomic cell), the rest repeated work.

**Estimate** for about 1 MB of source on 32 threads: P0-P5 0.05-0.2 s; P6
and P7b under 0.05 s; P7-P9 0.2-0.6 s; P10 at level 0 0.5-1.5 s wall; P10 and
P11 at level 2 with ThinLTO 5-15 s wall. "10 MB of LLVM text per 25,000
lines" is the least certain number. The new compiler plus the library parts
it compiles is estimated at 100,000-130,000 lines; the native types add about
3,000-5,000 library lines and resolution work in P7, and more inlining in
LLVM.

**The budget** (decided; for about 100,000 lines, without the object cache).
The numbers are estimates and serve as alarms **only until a measured
baseline exists**: from S3 the seed's time to compile its own source is
recorded, and from then on any clear rise against the last recorded time must
be explained or fixed (RB12). The 180 s rule of the root `CLAUDE.md` is fixed
and applies from the start.

| Step | Target |
|---|---|
| Front end, P0-P9 (`/timings`) | at most 4 s (alarm over 8 s until a baseline exists) |
| Self-build at level 0 | at most 20 s |
| Self-build at level 2, each of generations 2 and 3 | at most 60 s; over 180 s fails the chain gate (root `CLAUDE.md`) |
| The seed builds generation 1 | at most 90 s; over 180 s fails |
| VB6 File > Make of the seed | under 30 s (M1: 2.1 s for 14,752 lines) |
| The whole chain | about 4 minutes |

Until S7 the compiler runs on one thread, so the front-end target until then is
the single-thread time. On fewer threads the back end grows roughly with the
ratio. `/timings` prints each pass; every chain run logs each step; the
self-build gate records the times, so a rise is seen at the next run.

### 10.3 Memory

The earlier seed peaked at 256 MB, the earlier UBE-built compiler at 174 MB (M4). The seed is
32-bit and large-address-aware (4 GB on 64-bit Windows, M8). The chain gate
logs the new compiler's peak.

---

## 11. The order in which it is built

### 11.1 The principle

- **The new compiler is built on `main`, with the final folder names, from
  nothing that came before.** On 2026-12-06 Claude proposed to tag the last
  commit, delete the old code from `main`, and start the new compiler from
  the VB6 seed, instead of keeping the earlier compiler working until S6; the
  owner answered: "Please go ahead." and later that day confirmed: "I
  absolutely approved removing all the old code. A pile of poo can never be
  turned into a castle." Commit 76066fc removed the earlier
  compiler, bootstrap, runtime and library code; the Git tag
  `old-compiler-final` keeps all of it (`git show old-compiler-final:<path>`).
  VB6 builds the seed straight from the new source, so nothing depends on the
  earlier compiler, and until the seed compiles (S3) there is no self-build
  time for the root `CLAUDE.md` rule to watch.
- **The new compiler works from its first code-generating step.** VB6 builds
  it at every step and the seed compiles test programs to 64-bit executables;
  every step ends with its gates green; from S6 the chain stays green.
- **Threads come after the first self-build.** `HostWork` gives the same
  bytes on one thread, so the first self-build is single-threaded.
- **The self-build time is watched from the first step that compiles.** From
  S3 every step records the seed's time to compile its own shared source (as
  far as it gets) and the count of constructs in it the compiler does not
  support yet; both must move the right way. From S6, the chain's times.
- **Nothing is kept because it exists** (11.2).

### 11.2 What was kept from the earlier repository, judged on merit

"Removed" means removed by commit 76066fc on 2026-12-06; the tag
`old-compiler-final` keeps it, and a part may be read from there when a step
needs it, but nothing comes back because it existed.

| Part of the earlier repository | Verdict | Reason |
|---|---|---|
| `lang-doc/language-spec.md` | kept | the language definition |
| `compiler/vb6-measurements/` | kept, turned into probes | the evidence this design rests on |
| other `lang-doc/` documents | kept where they agree with the spec and measured VB6; corrected where not (11.4) | spec 2 |
| `Dependencies.md`, the root rules | kept | owner rules |
| `run-gates.ps1`, `-Since`, one `check.ps1` per gate folder | removed; restored from the tag as `compiler/tests/run-gates.ps1` (running the gate folders under `compiler/tests/` and `std-lib/tests/`) when the first gates exist; test-support scripts such as the VB6 message dismisser go to `compiler/tests/support/` | it worked |
| tests in `compiler/tests/` | removed; each may be judged from the tag: one whose expectation agrees with VB6 or the spec is rewritten as a new gate or a probe; one that encodes a deviation stays dropped | VB6 and the spec decide |
| `std-lib/` metadata and inventories | kept as reference | what VB6's runtime offers |
| `std-lib/` library code | removed; the library is rebuilt per sections 2, 3, 7 and 8; a module from the tag may be ported where it fits them; code written for UTF-8 immutable strings, 8-byte cells or the tracing collector is not | section 7 |
| `compiler/src/` | removed; architecture replaced (Appendix B); single routines may be ported from the tag where they fit the new data structures and the profile | sections 5, 6 |
| `bootstrap/src/`, `runtime/bootstrap/` | removed; the new `bootstrap/` holds only what 5.5 lists | option B of 5.4 |
| the `runtime/` folder (its gate folders, documents, `package-managed-support.ps1`, `managed-source-identities.ps1`, `managed-support-sources.txt`) and `std-lib/src/win-lib/runtime/*.ll` | removed; gates that test library behaviour are rewritten in `std-lib/tests/` as the library is built; packaging scripts do not come back | owner decision of 2026-12-05: the runtime is library code |
| scripts that copy, generate or assemble parts (`self-host-sources.ps1`, `compiler-text.ps1`, `llvm-templates.ps1`, `build-compiler.ps1`, `std-lib/tools/build-runtime.ps1`) | removed; do not come back | the vision forbids them; the design needs none |
| `compiler/llvm/templates.*`, `windows-runtime.ll`, `kernel32.def`, `compiler/text/catalog.json`, generated modules | removed; do not come back | ordinary code (5.9, 6.16) |
| the tracing collector, UTF-8 strings, 8-byte cells, one-dimensional arrays, the 256-call cap | replaced | section 7 |
| the pinned LLVM version and L1-L5 | kept | measured |

### 11.3 The steps

"Seed" means the VB6 build of the new compiler. Each step names its exit
gates.

**S0. Baseline.** Done. The baseline is the last full verification of the
earlier compiler, run by an earlier session on 2026-12-05 after the
separation of its runtime and recorded in that compiler's roadmap
(`git show old-compiler-final:compiler/Roadmap.md`, item "Separate the
compiler's runtime from the seed's"); it was not run again, and S1 probes are
not run against the earlier compiler. Procedure (the scripts are in the tag):
`bootstrap/tools/build-from-vb6.ps1 -Verify`, which builds the seed with VB6,
the compiler with the seed, and two self-builds, and compares the
self-builds; then `bootstrap/tools/run-gates.ps1` over every gate. Results:
the two self-builds identical, each about 51 s ("Compiler process elapsed
milliseconds"); 139 gates passed and 2 failed, both known
(`bootstrap/tests/concurrent-compilation`, "work quota boundary two
workers"; `runtime/tests/managed-text/support-install-check.ps1` at its 26th
compile). Source: the tag's `compiler/Roadmap.md` records the identical
self-builds and the gate results; the 51 s is the time Claude read from that
run's output on 2026-12-05, which was not committed. The earlier compiler was
then removed (11.1).

S1 runs alongside S2: its probes need nothing from the new compiler to be
recorded against VB6, and they run against the seed as S2-S5 build what they
test. S1a needs the bootstrap `.vbp` that S2 creates, so it follows the
bootstrap part of S2.

**S1. The VB6 comparison suite.** `run-probes.ps1` (time limits, "crashed",
"timed out"), `ProbeOutput.bas`, the layout of 9.2. Every finding of
`compiler/vb6-measurements/`, V1-V8, A.4 and A.5 becomes a probe, recorded
native and P-code and checked in; they run against the seed as each step
builds the parts they test (the earlier compiler is gone, so S1 does not
measure its gap). The measurements of section 12 marked S1 and S2 are made. Exit:
every finding has a probe; records checked in.

**S1a. VB6 on a clean machine.** On a VirtualBox machine with a clean
Windows and VB6 SP6 without add-ins (snapshot first, restored after): build
the bootstrap with `/make` and with File > Make; check `[VBCompiler]` is
honoured (subsystem 3, large-address-aware) and kept when the IDE saves;
record the keys the IDE adds and whether it keeps `VersionCompanyName=""`;
fix the checked-in `.vbp`; apply the fallback of 5.2 if needed; re-run every
bootstrap gate there through `run-gates.ps1`, including `seed-builds
-IdeLoad`. Exit: "seed builds" passes on the clean machine, recorded with
the machine's description.

**S2. The chain skeleton, the front end and exact constants.** The `.vbp`,
the VB6 host (all of 5.6; `RunWork` with the first parallel job), the chain
module (its full run is S6), `Compiler.UBE` with a minimal UBE host, the
library's first modules (`WholeArithmetic`, `OperatorRules`, `SoftFloat`, all
of 6.9 including `^` and every conversion; with them `UBECore.UBE` becomes a
valid project), shared source for P0-P7b with diagnostics and `/dump`. No code
generation yet. Exit: seed builds; project lists agree; shared source
profile; Whole agrees (VB6 build); floating-point folding (VB6 build);
nesting limits; diagnostics; pass dumps; scanner and `#If`; constants (the
`Const`, `Optional` and `Enum` rows); front-end fuzz; internal errors (VB6
build); and **the seed runs its own shared source through P0-P7b with zero
diagnostics**. The seed's front-end time on its own source is recorded.

**S3. The core, the mechanism and the library's base.** P8-P11 for the core:
`Boolean`, `Byte`, `Integer`, `Long`, `LongLong`, `LongPtr`, `Single`,
`Double`, `Enum`, records, inline arrays; procedures with `Optional` and
defaults, `Main`, the calling convention with the failed bit, silent errors,
the full error state of 6.13 (`On Error` including `GoTo -1`, `Resume`,
`WasError`, `Err.Raise` with rule 4, `Erl`); intrinsics; **native types**
(the block, hooks including `Value_Read` and `Value_Write`, conversions,
operators, element types, `Option Bits` and `Option Size`, `TypeInfo`,
literals); **`Asm`** blocks and whole-assembly procedures; foreign and
exported procedures; in `win-lib`: `UbeStart`, `__chkstk`, `memcpy` and kin,
`_fltused`, the stack check with commit on demand and error 28; the
allocator (single-thread mode); `String` with literals, `&`, `Len`; console
output so probes can print; lazy `Declare` binding and import libraries for
bound-at-load `Declare`s; debug information; the object cache; determinism.
Exit: numbers; order and silent errors; native types; code shape (for what
exists); assembly; stack; debug information; determinism (two folders,
levels 0 and 2); agreement (for the kinds built); the seed compiles these
probes to 64-bit programs that pass. From here on each step records the
seed's time to compile its own source and its count of unsupported
constructs.

**S4. Arrays, text, files and processes.** `Array` in full (any number of
dimensions, locks on the whole access path, `ReDim`, `ReDim Preserve`),
`String` in full (the `Declare` boundary, `Mid$ =`, the profile's string
functions), `String * n`, `TextBuffer`, files and processes for the UBE host,
the console. Exit: strings; array locks; value layout; allocator; library
keeps `Err`; Whole agrees and floating-point folding (UBE build too).

**S5. Classes, in single-thread mode.** `Object`, class layout and tables,
reference counting with the held count, `New`, `Class_Initialize`, direct
calls, `Property Get/Let/Set`, `Friend`, `With`, `Select Case` on strings,
operand ownership, borrowing. Exit: object lifetime (the parts built);
internal errors (UBE build); speed for what exists; **the count of
unsupported constructs in the compiler's own source is zero.**

**S6. The first self-build.** `BootstrapChain.bas`. The seed
builds generation 1, which builds 2, which builds 3, single-threaded, each
under `HostProcess`'s time limit. Generations 2 and 3 identical, generation 1
identical to them (a difference is a conformance bug, fixed before the step
ends). Exit: chain; determinism; self-build time recorded as the baseline.
From here `bootstrap\bin\UBE.exe` replaces the seed as the compiler the gates
use, and the time rule watches the chain.

**S7. Threads.** Many-thread mode: atomic counts, 16-byte `Variant` atomics,
deferred freeing with retired elements, quiescent points, polls at every
backward jump, the stop handshake, `CallNew`, `SyncLock`, `As New` per
variable, callbacks with all their duties, the FLS exit callback. The UBE
host starts real workers; the watchdog runs. Exit: thread races; callbacks;
the schedule test; the chain stays byte-identical with many workers; the
self-build time drops; the many-thread cost on the speed gate is recorded.

**S8. The rest of VB6, a feature at a time.** `Variant` and `Decimal`,
`Currency`, `Date`, the `oleaut32` conversions; late binding with write-back,
`CallByName`, default members; `Implements`; `Class_Terminate` in full,
40040; events; `For Each` over arrays and objects, `Collection`; `GoSub`,
`On … GoTo`, line numbers; the file statements with VB6's images and 64-bit
positions; `ParamArray`, `Optional` without default, `IsMissing`; `Static`;
`As New`; the legacy-`Declare` rules of 8.4; the other VB6 objects. Each
feature lands with its probes. Exit, per feature: its probes pass at levels 0
and 2; variant bytes, object lifetime, files and Declare binding gates as
they apply; the chain stays green.

**S9. Cycles and links.** The cycle collector (until then objects in cycles
leak, as in VB6); `Link` (spec 3.1, 7.6); the user documentation of native types and
assembly. Exit: cycles; deep structures; self-referencing-type probes; chain
green.

**S10. Forms and the IDE.** Forms (spec 5, 7.8), the message loop and
`DoEvents`, the IDE driver over the shared front end, the `.ubd` file, the
debugger. Exit: form probes against VB6 (spec 5: forms as in VB6); the
debug-information gate extended to the `.ubd` file; chain green.

From S5 the speed gate grows with each step. A step that makes the self-build
slower explains it before the next step starts.

### 11.4 Documents this design contradicts

No compiler implements these documents now. Each is corrected by the step
that builds the part it describes, before that step's exit, so that no
normative document contradicts what is built; until then this list is where
the conflicts are recorded:

- `lang-doc/language-details.md` section 8: a `ByRef` element keeping the old
  element alive during `ReDim` (VB6: error 10, V3; 7.5).
- `lang-doc/managed-memory.md`: roots, write barrier, "a program never sees
  the address", `CollectGarbage()` belong to the tracing collector this design
  replaces (7.7); a string that cannot be allocated is error 14, as VB6 and
  spec 4 say, not 7.
- `lang-doc/threading.md`: `End` ends the process with its threads (7.11; its
  rule that a program does not end while a worker is alive covers the normal
  end); `ByRef` arguments to `CallNew` that are `ByRef` parameters, elements or
  fields are refused (7.10); a loaded form keeps the program alive (kept).
- `lang-doc/error-handling.md`: the 256-call limit and anything that
  contradicts 6.13 (the error state, `On Error GoTo -1`).
- `lang-doc/foreign-abi.md`: the callback rules of 8.2 and the legacy
  `Declare` rules of 8.4.
- `lang-doc/bootstrap-profile.md`: replaced by the profile of 5.7 (marked so
  on 2026-12-06; it is rewritten as that profile with S2).
- `navigation.md`, `std-lib/CLAUDE.md`, `std-lib/README.md`: corrected to the
  layout of 8.1 on 2026-12-06, when the earlier code was removed
  (`runtime/CLAUDE.md` and `runtime/README.md` went with the folder).
- the root `CLAUDE.md`: the bootstrap, seed and generation terms, the
  self-build time rule (it names `bootstrap/tools/build-compiler.ps1`, which
  is removed) and "runtime support" wording, and the README sentence on
  `Err.Raise` (which Claude brought into line with spec 3.4 on 2026-12-06):
  rewritten by the owner in his own words.
- `lang-doc/language-spec.md`: only through the owner's decisions.

### 11.5 Risks of the order

- S2 to S5 are long; the new compiler builds itself only at S6. The seed works
  throughout, and from S3 its time and its count of unsupported constructs show
  the distance left.
- S3 is larger than a "numbers only" step: the native-type mechanism and
  `Asm` must exist there, because `String` is library code and the start code
  is `Asm`. In exchange S4-S8 are library work in UBE, easier to write and
  test than compiler code.
- The profile decides when S6 can happen; it should not grow before S6.
- S1a may show that a clean VB6 does not honour `[VBCompiler]`; the fallback
  costs a few host lines.

---

## 12. To be measured before it is built

| Item | How | Needed by |
|---|---|---|
| VB6 facts this design takes from VB6's documentation, not yet measured: `Resume` outside a handler (20), `Return` without `GoSub` (3), `FreeFile`'s ranges and error 67, "Bad record length" (59), the `Date` range (years 100 to 9999) | one probe each; the design follows the measured answer | S1 |
| Whether a clean VB6 SP6 honours and keeps `[VBCompiler]`, and keeps `VersionCompanyName=""` when the IDE saves the project (the owner's IDE, with vbAdvance, dropped it) | build and save on the clean virtual machine | S1a |
| How VB6 compares names with letters outside ASCII: code page 1252 measured 2026-12-07 (probe `declarations`, `compiler/tests/declarations/README.md`); other scripts open | pairs of names differing only in case, several scripts | S1 |
| Does VB6 convert `Const` text with the building machine's regional settings? (E10) | the same project built under two locales | S1 |
| The seed's stack use per nesting level of each walk (parser, binder, folder, lowering, emission), to set `HostLimits` | the seed on generated deep sources, until error 28 | S2 |
| Windows accepts a 1 TiB main-thread and 64 GiB worker reservation; their cost at start-up and `CreateThread`; explicit commits below the guard page | probes with `/stack` and `CreateThread` | S3 |
| An `Asm Sub` (`naked`, Intel inline assembly) assembles and links as `__chkstk` and `memcpy`; the probe of 4.2 against LLVM's large-frame probes | probe | S3 |
| Where `Resume Next` continues after an error in an `If` condition handled by `On Error GoTo` | probe | S3 |
| `On Error GoTo H2` inside a running handler, then `Resume Next`: is `H2` the handler afterwards? | probe | S3 |
| What VB6 does when a `Next` step overflows the counter, under `On Error Resume Next` | probe; then follow VB6 (rule 1) | S3 |
| Which DWARF language code gives the best CodeView result | the debug gate | S3 |
| VB6's error numbers for a string too long or not allocatable (14 or 7), beyond `String$`'s 5 | probe | S4 |
| What VB6 passes for a `String` to an `As Any` parameter | an API that echoes its argument | S4 |
| Which late-bound arguments VB6 passes as references: elements, record fields, object fields | probe like RF3 | S8 |
| The `Put`/`Get` header bytes for dynamic arrays and arrays in `Variant`s inside records | byte by byte | S8 |
| VB6 when a `Class_Terminate` error happens in the cleanup at a procedure's end | probe | S8 |
| VB6 when releasing a very deep object chain overflows its stack | probe | S8 |
| The order of `RaiseEvent` handlers after a listener stops and starts again | probe | S8 |
| The `End` statement's behaviour (documented, not measured) | probe | S8 |
| More of VB6's order of releasing globals (newest first), with several modules and with freed memory reused | probe | S8 |
| The cost of shared-array locks, shared-object counts and the native-code switch on 32 threads | micro-benchmarks; the compiler's own build | S7 |
| The new compiler's size, speed and LLVM text per line | `/timings` and the build folder, from S3 | S3-S6 |
| The seed's peak memory on the full compiler | the chain gate | S6 |
| Whether lld-link's `/NATVIS` puts a `.natvis` description into the PDB with this LLVM | probe | S10 |
| What VB6 passes to a `Declare` for a `Variant` parameter, an array `()` parameter and a record with `Variant`, object or array fields | an API that echoes its argument, byte by byte | S8 |
| `Mid$ =` on a `Variant` that holds no string; `LSet` and `RSet` on a `String * n` and a `Variant` | probe | S4 |
| Forms after `Unload` (spec 5, 7.8): module-level data kept; which uses reload the form (a control, `Show`, a method, a public variable, `Me`); whether `Form_Initialize` runs again; when `Form_Terminate` runs with and without `Set Form1 = Nothing`; `Unload Me` while its own procedure runs; a form shown from a local `As New` variable after the procedure returns | probe with a form project | S10 |
| How far VB6's `^`, `Exp`, `Log`, `Sin`, `Cos`, `Tan`, `Atn` results are from the exact values (recorded for information; spec 4 decides UBE's own algorithms, and the 9.2 rule compares UBE with the exact value) | probe on 100,000 arguments per function | S1 |
| How far VB6's own 32-bit `Decimal` conversions (`CDbl`, `CSng` of a `Decimal`; `CDec` of a `Double` and a `Single`) are from `SoftFloat`'s exact rules (recorded for information; spec 4 decides the exact rules) | probe on 200,000 random values each way, compared with the exact value | S1 |

---

## 13. Questions for the owner

There are no open questions for the owner in this design. The owner answered
the questions of the earlier revisions on 2026-12-06; his words are recorded
in `language-spec.md`, and the design applies them:

| Question | His answer | Applied in |
|---|---|---|
| Forms after `Unload` | "Let's keep that the VB6-way." | spec 5; 7.8 |
| Record layout | "As for record layouts and such, that will break VB6-compatibility. The syntax is the same, but addresses and memoryspaces etc are now 64bit." `Len` and `Put`/`Get` as VB6 (Claude's decision): "I approve your decision." | spec 4; 7.6 |
| Q1, the syntax of native types | "I accept your recommendation, yet I think you should see how I have tried to imagine it." (his sketch is in spec 3.5) | spec 3.5; section 3, with `Option Bits`, `Option Size`, `Value_Read`, `Value_Write` taken from the sketch (3.16) |
| Q5, a 2 GB mode for old `Long`-pointer API code | "No. UBE is not intended to be able to flawlessly run any badly written VB6-program. It is intended to accept the syntax, but step out of the Kindergarten. Close to C, with Basic's friendliness." | spec 1 (as a principle) and 4; 8.4 |
| Q2 inline assembly, Q3 links for self-referencing types, Q4 spec lines for the deliberate differences, Q6 `Null` through `Left` and its kin, Q7 COM later, Q8 `With` skipped when its first line fails, Q9 the wording of `CLAUDE.md` and the README | "I approve your other recommendations." | spec 3.7 and section 4; spec 3.1 and 7.6; spec 4 ("Deliberate differences"); spec 3.8; spec 4 and 7.7; spec 3.4 and 6.13; 11.3 (S6) and 11.4 |

New questions are added here only when the design needs a decision that is
the owner's: the shape of his additions to the language, a deliberate
difference from VB6, or the direction of the product.

---

## Appendix A: Measurements

### A.1 VB6 values (V1-V8)

Made on 2026-12-05 with `VB6.EXE /make`, native code, default options
(`CompilationType=0`), on the owner's machine (Danish settings). The probe
sources were in the session scratchpad and will not last; every result is
written here. Pointer facts are 32-bit VB6. Each becomes a probe in S1.

**V1. Record layout.** `off` is `VarPtr(field) - VarPtr(record)`.

| Type (fields) | `Len` | `LenB` | Offsets |
|---|---|---|---|
| `Byte`, `Double` | 9 | 12 | Double at 4 |
| `Byte`, `Integer` | 3 | 4 | Integer at 2 |
| `Byte`, `Long` | 5 | 8 | Long at 4 |
| `Byte`, `Currency` | 9 | 12 | Currency at 4 |
| `Byte`, `String` | 5 | 8 | String at 4 |
| `Byte`, `Variant` | 17 | 20 | Variant at 4 |
| `Byte`, `String * 3`, `Byte` | 5 | 8 | last Byte at 7: the text is at 1..6, not aligned at all |
| `Byte`, `B(2) As Integer`, `Byte` | 8 | 10 | array at 2, last Byte at 8 |
| `Double`, `Byte` | 9 | 12 | Byte at 8 |
| `Byte`, nested (`Byte`, `Double`) | 10 | 16 | nested at 4, its Double at 8 |
| `Byte`, `Object` | 5 | 8 | Object at 4 |
| `Byte`, dynamic `Long` array | 5 | 8 | |
| `Byte`, `Boolean` | 3 | 4 | Boolean at 2 |
| `Byte`, `Single` | 5 | 8 | Single at 4 |
| `Byte`, `Date` | 9 | 12 | Date at 4 |
| `Integer`, `Byte` | 3 | 4 | Byte at 2 |
| `Byte`, `B(1) As Double` | 17 | 20 | array at 4 |

Array of (`Byte`, `Double`): stride 12. Array of (`Byte`, `Integer`): stride
4. The bytes of (`Byte`, `String * 3` = "abc", `Byte`):
`00 61 00 62 00 63 00 00`.

**V2. Strings.**

```
prefix of abc=6
mid same ptr=True s=axc
assign copies=True
append same ptr=False
strptr(vbNullString)=0 strptr(empty lit)<>0=True
u=vbNullString ptr=0 len=0 eq empty=True
never-assigned ptr=0
u="" ptr<>0=True
len surrogate pair=2 lenb=4
lstrlenA omega=3
lstrcpyA into buf: same ptr=True len=10 asc3=233 asc4=0 asc5=122
LeftB odd len=0 lenb=1
fixed=[abcd] len=4 lenb=8
mid long=QQQQ
huge string err=5 len=0          (String$(1100000000, "a"))
```

**V3. Arrays.** The descriptor read through `VarPtrArray` and `RtlMoveMemory`:

```
fixed: dims=1 feat=&H92 cb=4 locks=0 [cnt=3 lb=0]
dyn before redim: null
dyn 2d: dims=2 feat=&H80 cb=4 locks=0 [cnt=5 lb=0] [cnt=3 lb=1]     (ReDim dyn(1 To 3, 0 To 4))
dyn elem stride last=12 first=4
strings: dims=1 feat=&H192 cb=4 locks=0 [cnt=4 lb=0]
variants: dims=1 feat=&H880 cb=16 locks=0 [cnt=2 lb=0]
types: dims=1 feat=&H12 cb=12 locks=0 [cnt=2 lb=0]
objects: dims=1 feat=&H452 cb=4 locks=0 [cnt=2 lb=0]
in for each locks: dims=1 feat=&H80 cb=4 locks=1 [cnt=3 lb=0]
after for each: dims=1 feat=&H80 cb=4 locks=0 [cnt=3 lb=0]
preserve first dim err=9
preserve last lb err=9 (array unchanged)
preserve dims err=9
redim dims change err=0 dims=1 [cnt=6 lb=0]
after erase: null
erase fixed strings: dims=1 feat=&H192 locks=0 [cnt=4 lb=0]
byref elem redim err=10 ub=2          (a(1) passed ByRef; the callee ReDims a)
with elem redim err=10 ub=2           (ReDim inside With tarr(1))
byref str elem redim err=10 ub=2      (String element)
type field byref err=10 ub=2          (RA(1).X passed ByRef)
A(1)=G() err=0 ub=5 a1=77             (G does ReDim A(5))
variant holding array reassigned in for each err=10 vt=8195
```

**V4. `Variant` bytes.**

```
long:   03 00 00 00 00 00 00 00 05 00 00 00 0C 00 00 00
int:    02 00 00 00 00 00 00 00 05 00 00 00 0C 00 00 00
dbl:    05 00 00 00 00 00 00 00 00 00 00 00 00 00 F8 3F
dec:    0E 00 00 00 00 00 00 00 0F 00 00 00 00 00 00 00      (CDec("1.5"))
decmin: 0E 00 00 80 FF FF FF FF FF FF FF FF FF FF FF FF
empty:  00 00 00 00 00 00 00 00 20 2C 40 00 00 00 F8 3F      (bytes 8-15 left over)
null:   01 00 00 00 00 00 00 00 20 2C 40 00 00 00 F8 3F
err5:   0A 00 00 00 00 00 00 00 05 00 0A 80 00 00 F8 3F  vt=10
bool:   0B 00 00 00 00 00 00 00 FF FF FF FF 00 00 F8 3F
cur:    06 00 00 00 00 00 00 00 98 3A 00 00 00 00 00 00
arr:    vt=8195 03 20 00 00 00 00 00 00
obj:    vt=9 09 00 00 00 00 00 00 00
str:    08 00 00 00 00 00 00 00
missing: vt=10 0A 00 00 00 08 00 00 00 04 00 02 80 04 00 00 00
```

**V5. Speed** (VB6 native, `GetTickCount`).

```
concat 200000: 1188 ms len=200000
long loop 1e8: 94 ms
double loop 5e7: 250 ms
call loop 5e7: 62 ms
new/free 2e6: 2110 ms
method call 2e7: 468 ms
late call 2e6: 1828 ms
variant add 2e7: 219 ms
short strings 5e6: 500 ms
```

**V6. Object lifetime log.**

```
1 I;made;T1;after nothing;
2 I;I;T1;after replace;
3 temp I;P3;T3;next;
4 I;I;cycle dropped;
5 I;I;I;T14;T6;T7;after locals;          (locals x=7, y=6, z=14, declared x, y, z)
7 I;T9;after variant overwrite err=0;after set nothing;
8 I;I;T10;T11;after erase;
9 I;T2;self cycle dropped;               (T2 is the old object in o; object 12 is never terminated)
10 I;T13;after resurrect;False;after keep nothing;
6 I;T8;err after raise in term=40040 Application-defined or object-defined error;
```

**V7. Classes.**

```
static per instance: a third=3 b first=1
byref object field written back=0
bad init err=777 nothing=True log=I;
event order S1;S2;S3;
```

**V8. `ByRef` aliasing.**

```
in alias a=2           (Sub Alias(a As Long, b As Long): a = 1: b = 2, called Alias x, x)
byref alias x=2
in aliasS a=two
byref alias s=two
```

### A.2 The build chain (M1-M17)

Measured 2026-12-05 with VB6 6.00.9782 and the LLVM in
`C:\Program Files\LLVM\bin`.

| # | What | Result |
|---|---|---|
| M1 | VB6 `/make` of the earlier bootstrap (14,752 lines, 14 modules) | 2.1 s |
| M2 | The earlier seed (VB6 native code) compiling the earlier compiler package (25,468 compiler lines plus 25 library modules) | 29.7 s in all: 6.4 s until `clang` starts, 23.3 s in `clang` |
| M3 | The earlier UBE-built compiler compiling the same package | 62.1 s in all: 21.6 s until `clang` starts, 40.5 s in `clang` |
| M4 | Peak working set while compiling that package | seed (32-bit VB6) 256 MB; UBE compiler 174 MB |
| M5 | `#If Bootstrap Then … #Else … #End If`, with `CondComp="Bootstrap = -1"` in the `.vbp`; the `#Else` part holds `Dim Big As LongLong`, `&H7FFFFFFFFFFFFFFF&&`, `CallNew Worker(1)`, `SyncLock … End SyncLock`, `Exit Loop` | VB6 builds it; the program runs the `#If` part. VB6 does not read the part it skips. It works inside a `Type … End Type` too. |
| M6 | A module listed in the `.vbp` as `..\shared\Shared.bas` (outside the project folder) | VB6 builds it |
| M7 | `Path32="..\bin"` in the `.vbp` | `/make` writes the `.exe` there, relative to the `.vbp`. If the folder does not exist, the build fails: `fatal error C1083: Cannot open compiler generated file: '…\bin\E1Main.OBJ'`. |
| M8 | `[VBCompiler]` section with `LinkSwitches=/LARGEADDRESSAWARE /SUBSYSTEM:CONSOLE` | The `.exe` is a console program (PE subsystem 3) and large-address-aware (flag 0x20). PowerShell waits for it and gets its exit code. Without the section the subsystem is 2 (GUI). |
| M9 | `ExitProcess 7` from VB6 through `Declare` | exit code 7 |
| M10 | `AllocConsole` and `WriteConsoleW` from a GUI-subsystem VB6 program | works; Unicode text written |
| M11 | `Decimal` in a `Variant`: `CDec("9223372036854775807") + 1` | `9223372036854775808`, exact |
| M12 | `Decimal`: `\`, `Mod`, `And` on 4294967296 | error 6 for each: VB6 first converts to `Long` |
| M13 | `Decimal`: `Int(a / b)` and `Fix(a / b)` near the 64-bit limits | exact (`4611686018427387903`, `-3074457345618258602`) |
| M14 | `Currency`: `CCur("4294967296") \ 2` | error 6; the largest whole `Currency` is 922337203685477 |
| M15 | `CreateThread` with `AddressOf` in a VB6 native program | a thread that only adds numbers works; one that joins strings works; one that uses `On Error Resume Next` and meets an error crashes the process (exit code -1073741819, access violation) |
| M16 | One procedure of 12,000 statements | VB6 builds it, but takes 37 s |
| M17 | One module of 68,004 lines | VB6 refuses it (exit code 1); VB6's documented limit is 65,534 lines per module |

The earlier compiler's self-build: 52 to 55 s on 2026-12-04, and about 51 s
on 2026-12-05 after its runtime was separated (the S0 baseline, 11.3), both
measured by earlier sessions.

### A.3 LLVM (L1-L5)

With Clang and lld-link 23.1.3 from `C:\Program Files\LLVM\bin`.

| # | What | Result |
|---|---|---|
| L1 | `pair.ll`: a function returning `{ i32, i1 }` and one returning `{ double, i1 }`, at `-O1`, disassembled | `{ i32, i1 }` in `EAX`/`DL`, `{ double, i1 }` in `XMM0`/`AL`; the caller tests `DL` and branches |
| L2 | The same program linked with `/nodefaultlib` and no `_fltused` | link fails: "undefined symbol: _fltused" |
| L3 | The same object linked in two folders with `lld-link /nodefaultlib /debug /Brepro /pdbaltpath:%_PDB% /pdbsourcepath:...` | identical `.exe` and `.pdb` (SHA-256 equal); without `/pdbsourcepath` the `.pdb`s differ |
| L4 | Clang on the earlier compiler's own LLVM text (30 MB, 685,408 lines, 1,458 functions), one process | 3.7 s at `-O0`, 41.3 s at `-O2` |
| L5 | The probe compiled with `-flto=thin`, linked with `/opt:lldlto=2 /opt:lldltojobs=4` | runs; exit code 42 as expected |

Tools present in `C:\Program Files\LLVM\bin`: `clang.exe`, `lld-link.exe`,
`llvm-dlltool.exe`, `llvm-pdbutil.exe`, `lldb.exe`. No `llc.exe` or
`opt.exe`, so the design uses only Clang, lld-link and llvm-dlltool.
### A.4 Measurements by the three reviews (RS, RF, RB)

Made on 2026-12-05 by three independent reviews of the first version of this
document, with the same VB6 and LLVM. RS labels come from the safety review,
RF from the VB6-faithfulness review, RB from the buildability review. Where a
label is cited in the text without a row here, it refers to that reviewer's
analysis rather than a run. The probe sources were in temporary folders and
will not last (`scratchpad\nc\`, `%TEMP%\ube-review-faith\p1` to `p3`,
`%TEMP%\ube-rev-build`). Each becomes a probe in S1.

**Safety review.**

| Label | What | Result |
|---|---|---|
| RS1 | `Class_Terminate` takes and drops a reference to `Me`, then writes a field | VB6 holds a count while Terminate runs: the field still read 42 afterwards; the object was not freed under its own Terminate |
| RS3 | A method of global `G` does `Set G = Nothing` | VB6 keeps the object until the calling statement ends |
| RS6 | `G.Arr(2)` passed `ByRef`, the callee does `G = H` | VB6: error 0, then the callee writes into a freed block |
| RS6 | `ReDim V(5)` while `V(1)(2)` is passed `ByRef` | VB6: error 10 (the outer array is locked) |
| RS6 | `For Each e In V(1)` with `ReDim V(7)` inside the loop | VB6: error 0, 4 iterations (VB6 iterates a copy) |
| RS7 | Clang 23 `-O2`: three inlined procedures each with a 40,000-byte local | one frame of 120,056 bytes, probed by `__chkstk` at entry; `"warn-stack-size"="65536"` reports it |
| RS12 | `atomic i128` load and exchange on the default x86-64 target | calls to `__atomic_load_16` / `__atomic_exchange_16` (no C runtime: link fails); with `+cx16` and `align 16`: `lock cmpxchg16b`; with `align 8`: a library call again |
| RS17 | `LSet` between records | VB6 refuses `String` fields at build time; a `Double` 1.5 copied into three `Long` fields gave 0, 1073217536, 0 |

**Faithfulness review.**

| Label | What | Result |
|---|---|---|
| RF1 | Inside a class, an unqualified field passed `ByRef` and written by the callee | written back; `Me.Pub` passed `ByRef` gets a temporary |
| RF2 | `Declare` with `ByRef phkResult As Long` on 64-bit | the API writes 8 bytes; VB6 binds `Declare`s lazily: a missing DLL or entry point is catchable error 48, 53 or 453 |
| RF3 | `o.SetIt x` through `Object`; a `Long` to a late-bound `Variant` parameter; `ParamArray A(0) = 99` | `x` became 42; 43 came back; `x` became 99 |
| RF9 | `Err.Raise` in a procedure with its own `On Error GoTo` handler | the handler ran: "raiser own handler err=1234" |
| RF11 | `Left(Null, 1)`, `Left$(Null, 1)`, `Trim(Null)`, `Mid(Null, 1)` into a `String` | `Null`; error 94; `Null`; error 94 |
| RF12 | A value assigned to a `Variant` holding an object with a default member; to an `Object` variable | the object is replaced (Terminate ran, `VarType` 2); the default `Let` is called; without a default member, error 438 |
| RF13 | `Err.Raise` inside an event handler, with `On Error Resume Next` in `Main` | the process ended at once |
| RF14 | Release order of globals at program end | T32, T21, T22, T31, then the source object |

**Buildability review.**

| Label | What | Result |
|---|---|---|
| RB1 | 600,000 random `Double` pairs, VB6 native (default options) against SSE2 (.NET x64) | 1.8-2.8 per 10,000 results differ by one unit in the last place (add 53, subtract 53, multiply 75, divide 83 of 300,000 normal-range pairs); a big-integer check shows VB6 rounds to 64 bits, then to 53 (double rounding); `_controlfp(0, 0)` = `&HC001F` (64-bit precision); forcing 53 bits with `_controlfp(&H10000, &H30000)` changed nothing |
| RB2 | `For Each` over a `Long` array, a record array, an object array with a typed control variable | VB6 refuses all three; a `Variant` control variable is required |
| RB3 | Clang objects and lld-link output built in two folders | the object holds the working folder (`-fdebug-compilation-dir=<abs>`), the `clang.exe` path and the `-cc1` command line; with `-fdebug-compilation-dir=.`, Clang run in the build folder and relative names: identical. lld-link writes its command line into the PDB: absolute `/out:` and `/pdb:` differ, `/opt:lldltojobs=1` against `=8` differ; relative paths and the same jobs value: identical; `/opt:lldltojobs=all` accepted and ran |
| RB4 | VB6 IDE File > Make with `Path32` in the `.vbp` | the dialog suggests the last used folder, not `Path32`; `[VBCompiler]` honoured (subsystem 3, large-address-aware bit) |
| RB5 | Saving the project from the VB6 IDE | about 20 keys added, including `VersionCompanyName=` with the registered user name; measured with the vbAdvance add-in installed, so a clean VB6 is untested |
| RB6 | A `Public` class method with a parameter or result of a `Type` from a `.bas`; `ByVal` on a record parameter | refused ("Only public user defined types defined in public object modules …"); `Friend` works; `ByVal` record refused |
| RB7 | Text built with `&` in a loop in VB6 | 264 KB 157 ms; 528 KB 1,281 ms; 792 KB 3,172 ms; 1.06 MB 5,625 ms; a buffer with `Mid$ =` and doubling: 11 MB in 31 ms |
| RB9 | Unique public names in a VB6 project | 31,500 build; 32,500 and more fail with exit code 1 and an empty `/out` log; the earlier compiler had 3,099 in 25,468 lines |
| RB10 | `CDec` and `CStr` under Danish settings | `CDec("1.000")` = 1000; `CDec("1,5")` prints `1,5` |
| RB-Whole | The `Whole` design on `Decimal` (kept) | edges correct: max+1 and min\\-1 refused; max\\3 = 3074457345618258602; min\\7 = -1317624576693539401; (max-1)\\max = 0; min And -1 = min; -1 shl 63 = min. Speed: add 78 ns, multiply 78 ns, divide 204 ns, `And` 609 ns, text 2.8 µs, record copy 47 ns |
| RB-Tools | Tools present | `clang`, `lld-link`, `llvm-dlltool`, `llvm-pdbutil`, `lldb`; no Windows SDK; freestanding C compiles without headers |

### A.5 Measurements by the second check (SC)

Made on 2026-12-06 by an independent check of the second version, with the
same VB6 and LLVM. Probe sources were in temporary folders (`scratchpad\revA`,
`revB`, `revC`, `revX`, `revR`, `%TEMP%\ube-revB-*`) and will not last; each
becomes a probe in S1.

| Label | What | Result |
|---|---|---|
| SC-N1 | Inside a running `On Error GoTo` handler: `On Error Resume Next`, then `Err.Raise`; `On Error GoTo H2`, then `Err.Raise`; `On Error GoTo -1`, `On Error GoTo H2`, then `Err.Raise` (measured by two agents; the same cases as RUNTIME-ERRORS-FILES.md 9) | the first two raises go to the caller, `H2` is not used; after `On Error GoTo -1`, `H2` catches the raise |
| SC-A7 | Clang 23 `-O2`: 21 nested procedures, each with a 3,500-byte local (under a 4 KiB `noinline` threshold); two 40 KiB locals in one procedure | one frame of 73,544 bytes; an 80 KiB frame. With `"inline-max-stacksize"="16384"` on every function, the first case stayed at 17,544 bytes |
| SC-A13 | A stack-limit load marked `load atomic unordered` in a loop with no call, `-O2` | hoisted out of the loop, so the check stopped seeing a changed limit |
| SC-B8 | VB6 `AscB(ChrW$(&H20AC))`; `Asc(ChrW$(&H3A9))` | 172 (the low byte of UTF-16, no code-page conversion); 79 (`O`: best-fit mapping) |
| SC-B14 | Release order of globals at program end, four probes | always the newest object first: objects created 11, 12, 21, 31 and assigned to globals in the order 31, 21, 12, 11 were released 31, 21, 12, 11, in reverse creation order whatever the order of assignment; RF14's irregular order fits VB6 reusing the memory of freed objects |
| SC-N6 | Clang objects built from relative paths with `-fdebug-compilation-dir=.` in two folders, and from a copied `clang.exe` | still different: `-cc1` records `-fcoverage-compilation-dir=<absolute>`, the Clang path and `-resource-dir`. With `-ffile-compilation-dir=.` and `-gno-codeview-command-line`: identical, also from a copied Clang. lld-link writes its own path into the PDB, which changes the `/Brepro` hash. ThinLTO with `/Brepro`, `/pdbaltpath`, `/pdbsourcepath:` and `/opt:lldltojobs=all`: identical |
| SC-R1 | `memcpy`, `memmove`, `memset`, `memcmp`, `__chkstk`, `_fltused` in one `.s` file; LLVM's `"probe-stack"="inline-asm"` on Windows | `clang -c` assembles it, `llvm-nm` lists the symbols, it links as a plain object; the attribute only renames the probe call, so `__chkstk` must be supplied |
| SC-L4 | A program linked with `/LARGEADDRESSAWARE:NO` | `ntdll` stays at `0x7FFF…`; forwarded `GetProcAddress` results are above 2 GB; lld-link sets `HIGH_ENTROPY_VA`; system DLLs are relocated into private copies; start-up 17.3 ms against 13.8 ms; a second 1 GB `VirtualAlloc` failed |

---

## Appendix B: What the earlier compiler taught

From a read-only survey of the earlier `compiler/src/` (46 modules, 25,468 lines; tag `old-compiler-final`). Not a
judgement of single routines; that is the review of 11.2.

| The earlier compiler | Problem | In this design |
|---|---|---|
| The parser rewrites `Select Case`, `With`, file statements before types are known | VB6's `Case` conversion impossible; positions lost | no rewriting; typed `Select` in the bound tree (6.4, 6.11) |
| Declarations bound three times per build | wasted time | each pass once (6.2) |
| Conversion and result-kind logic in five places that disagree | different answers in `#If`, `Const` and code | one `OperatorRules` (6.9) |
| A type is a keyword token + a symbol + a rank | types cannot be compared as one value | `TypeId` in one table (6.7) |
| `String`, arrays, objects and the runtime known to the compiler | a large compiler; runtime pasted into every build (280 KB of text) | native types and the runtime in the library (sections 2, 3, 8) |
| LLVM text from 328 numbered templates | hard to read and change | `LlvmText` from a typed lowered form (6.15, 6.16) |
| A 650-line failure dispatcher built while writing text | hard to follow | failure edges in the lowered form (6.13, 6.15) |
| First error only, as `0/11/10` | users cannot act on it | many errors, in words, with codes (6.20) |
| Two workers, emission only | front end single-threaded | every pass that can be parallel is (6.19) |
| The COFF time stamp differs between self-builds | not byte-identical | `/Brepro`, fixed paths and flags (6.17) |
| No debug information | no debugging | CodeView and PDB from the start (6.18) |
| Compiler source with no `String`, `Enum`, `Select Case`; text packed into numbers | hard to read | ordinary VB6 within a documented profile (5.7) |
| Immutable UTF-8 strings found by a list walk; every value an 8-byte atomic cell; one-dimensional arrays; a tracing collector; recursion capped at 256 calls | slow and unlike VB6 | section 7 |
| A separate VB6 bootstrap compiler and scripts that generate and assemble parts | two compilers; against the build vision | VB6 builds the real compiler; nothing is generated (5.4, 5.9) |
