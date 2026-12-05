# UBE compiler roadmap

This file lists the compiler's milestones and what remains of each. A
finished item names its record. The task in hand, with its plan, is in
[Progress.md](Progress.md).

The language is defined by
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md): Visual Basic 6
plus the owner's additions. The work in hand is the first section below,
taken in order.

The compiler written in UBE must be multithreaded, and all its code must be
thread-safe from the start (`CLAUDE.md` in this folder;
`../project-docs/Development-Plan.md`). The VB6 bootstrap may work on one
thread.

Marks: `[x]` finished, `[~]` partly done, `[ ]` open. Numbers such as
0/8/11 are the operation, code and reason of the message the compiler gives
today. The *seed* is the VB6-built bootstrap compiler.

## Work in hand: repair route and VB6 behaviour (decided 2026-12-05)

On 2026-12-05 the compiler was compared with real VB6 area by area, and an
assessment weighed repairing it against rewriting it. The owner approved the
repair route: keep the scanner, parser and binders; replace the runtime and the
way values are stored, one step at a time, with the self-build working after
every step. The measured VB6 behaviour, with probes and results, is in
[vb6-measurements/](vb6-measurements/); the owner's decisions on it are in
`../lang-doc/language-spec.md` sections 3.4, 3.11, 3.13, 3.14 and 4.

The runtime and value representation, in this order:

- [x] **Separate the compiler's runtime from the seed's** (done 2026-12-05:
  the runtime is plain LLVM in `../std-lib/src/win-lib/runtime/`, assembled
  by `../std-lib/tools/build-runtime.ps1`; record: `llvm/README.md`, "The
  Windows runtime"; verified by the build from VB6 with identical self-builds
  and 139 passing gates, the two failures being the known ones below), so the seed can be
  frozen. Today `llvm/windows-runtime.ll` is generated from the same VB6
  modules the seed embeds (`../runtime/bootstrap/`). The compiler's own source
  uses no `String`, `Variant`, floating point, objects or `Enum`, so after
  this step none of the changes below touch the seed.
- [ ] **Build the compiler with no scripts.** The owner, 2026-12-05: "Ideally,
  in my vision, it should be so that anyone can load and compile the
  VB6-bootstrap in VB6, and then compile their way up to the final UBE
  compiler. Without having to run any scripts or assemble different modules
  together." The target: (1) open `../bootstrap/UBE-Bootstrap.vbp` in VB6 and
  make `UBE-Bootstrap.exe`; (2) `UBE-Bootstrap.exe Compiler.UBE` makes
  `UBE.exe`; (3) that `UBE.exe Compiler.UBE` makes the final compiler. Only
  LLVM/Clang is needed besides VB6. What stands in the way today:
  `Compiler.UBE` lists sources in `../std-lib/`, which the seed and the
  compiler refuse (allowed by `../lang-doc/language-spec.md` section 4), so
  `../bootstrap/tools/self-host-sources.ps1` copies them into one folder; and a
  built compiler needs `llvm/templates.bin`, `llvm/windows-runtime.ll`,
  `llvm/kernel32.def` and the managed-support sources beside its executable,
  so `build-compiler.ps1` copies them. Fix: accept such source paths, and
  carry these files inside the compiler executable, as the seed already
  carries its runtime. The consistency checks in the scripts stay, as
  developer checks that building does not need.
- [ ] **Fast managed lookup and allocation.** Every use of a `String`,
  `Variant` or object finds its block by walking a list of every live block
  (`@ube.managed.find`); `Text.Concat` copies one byte at a time with three
  walks per byte; every value is its own `VirtualAlloc` under a spin lock; the
  collector is quadratic. Measured: `S = S & "x"` 8,000 times takes about 15 s
  at O2. Fix with a lookup table, a small-block allocator, a real lock, a bulk
  copy primitive and a linear collector.
- [ ] **Plain local variables and real stack checks.** Every local is an
  atomic 8-byte cell, which stops LLVM from optimising; a frame over 128 cells
  is allocated on the heap on every call. There is no `__chkstk`, so a large
  frame does not link at O0. Recursion is capped at 256 calls and `GoSub` at
  126 (VB6: only the stack limits them). Raise error 28 only when the stack
  really runs out (proposal in
  [vb6-measurements/RUNTIME-ERRORS-FILES.md](vb6-measurements/RUNTIME-ERRORS-FILES.md)).
- [ ] **Packed sizes and multi-dimensional arrays.** Every array element and
  `Type` field takes 8 bytes; arrays have one dimension; a fixed array holds
  at most 1,048,576 elements. Natural layout is needed for Windows API calls,
  and every bound becomes a `LongLong` (item below).
- [ ] **VB6 strings and VB6 object lifetime**: the two items further down,
  each designed with the owner first.

Invented behaviour to correct (each confirmed by a second agent against VB6;
details and target behaviour in [vb6-measurements/](vb6-measurements/)):

- [ ] `Dim` resets its variable each time execution passes it; in VB6 a local
  starts once and `Dim` does nothing at run time. A use before the `Dim` line
  must be refused. The gate `../runtime/tests/array-declaration` is built on
  the wrong rule.
- [ ] A value known at build time that does not fit its destination
  (`i = 40000`), or an operation that cannot succeed (`0 ^ -1`, `5 \ 0`,
  `0 / 0`), is refused at build time. VB6 refuses these only in `Const`,
  `Optional` defaults and `Enum` values; elsewhere it raises the error at run
  time.
- [ ] Result kinds: `Integer` and `Byte` arithmetic gives `Long` (`Hex(i - 2)`
  is `FFFFFFFF`, not `FFFF`); this is part of "Whole-number arithmetic in 64
  bits" below.
- [ ] `Select Case` does not convert each `Case` value to the type of the
  tested value, as VB6 does.
- [ ] `For Each` does not lock its array: `ReDim`, `Erase` or assignment of it
  inside the loop must be error 10 and leave it unchanged.
- [ ] A `Variant` compared with a value of a declared type uses the
  `Variant`-with-`Variant` rule (`v = "5"` with `v = 5` is `False`; VB6
  `True`).
- [ ] A method or property call reads its object before its arguments, and
  refuses `Nothing` before working them out; `Property Let` with arguments
  (order: `../lang-doc/language-spec.md` section 3.13).
- [ ] `Me` cannot be passed `ByRef`; a class variable cannot be passed to
  `ByRef … As Object`. `ByVal` arrays, `ByVal` records, a `Type` put into a
  `Variant`, `Friend` in a standard module and whole-`Type` comparison are
  accepted, though VB6 refuses them.
- [ ] `2 ^ -1 ^ 2` is 0.25 (VB6: 0.5); `Mod`, `And`, `Or`, `Not` and the
  other operator words require spaces (`Not(x)` is refused); chained
  comparisons and `Not` after a tighter operator are refused.
- [ ] A number turned into text at build time uses the shortest exact form
  with a full stop (`"a" & 1.5` gives `a1.5`); VB6 uses 15 or 7 digits and the
  regional decimal sign. `Const` text is read without the regional settings.
- [ ] `0 / 0` is error 11 (VB6: 6); a `Double` just above the largest
  `Single` that rounds to it is error 6; `Val`/`CLng` exponent and NUL cases;
  `Hex`, `Oct`, `Str` of `Null` give error 94 (VB6: `Null`).
- [ ] Source text: a comment after the continuation `_` is accepted (VB6
  refuses); a comment ending in ` _` does not continue (VB6 does); names are
  limited to 128 characters (VB6: 255) and to ASCII letters; `#If` on an
  undefined constant is refused (VB6: False); spaces required in `F()As Long`;
  the `D` exponent is refused; `Option Explicit` after a declaration is
  refused and `Option Explicit On` accepted.
- [ ] Names: many words VB6 allows as names are refused (`Name`, `Line`,
  `Error`, `Step`, `Object`, `Property` and others; as `Type` members almost
  every word); a program's own declaration must win over `CallNew`,
  `SyncLock`, `Intrinsic`, `LongLong`, `Asm` and `IS_IN_IDE` (section 3.14);
  `Global` works only on variables; `Module_Initialize`/`Module_Terminate` are
  refused as names; a module name as qualifier loses to a member of the same
  name; a source file outside the project folder is refused (allowed by
  section 4).
- [ ] Files and errors: a program that ends with a file open exits with
  status 1; `Put`/`Get` of a `Variant` write and read no type tag;
  `Input #` field rules (a lone line feed, leading tabs, hexadecimal values,
  `Variant` kinds); `EOF` on an output file sets `Err` to 5; the file number
  in `Print #`, `Write #`, `Input #` is worked out once per item; `Seek` after
  `Append`; opening a file already open for `Binary` is not error 55;
  `Len = -1` on a `Random` file; `Err.Raise 0` and numbers above 65535 are
  kept (VB6: error 5).

Gaps found on 2026-12-05 that were not listed before (VB6 accepts, the
compiler refuses):

- [ ] Statements and forms: `End`, `Stop`, `Erl`, `Error n`, `Error$()`; `:`
  after a block header (`For …:`, `Do:`, `Else:`); `If c Then 100`;
  `If c Then Else x = 5`; `Dim` after `:`; `For a(1) = …`; `For Each` over a
  `Variant` array; named arguments; `Dim o As New Cls`; a `Function` returning
  an array or a `Type`; a `Variant` holding an array; `Is` between `Variant`s;
  `TypeOf … Is`; `Like`; `Option Compare`; `Option Private Module`; `^` in
  `#If`; `Static Function`.
- [ ] In a class: `Const`, `Private Type`, `Public Enum`, member `Attribute`
  lines; the same member name in two `Enum`s.
- [ ] Library: `Abs`, `Sgn`, `IsArray`, `Array`, `IIf`, `Chr`, `Len`;
  `Err.Description`, `Err.Source`, `Err.HelpFile`, `Err.HelpContext`,
  assigning `Err.Number`, `Err.Raise` with source and description,
  `vbObjectError`, `Err.Raise` in `Main`; `Kill`, `FileCopy`, `MkDir`,
  `Name … As`, `Dir`, `FileLen`, `Reset`; `Seek n, p` without `#`; `Access`
  clauses; `Line Input #` into a `Variant`. `VarType` returns `Long` (VB6
  `Integer`).

## Align the compiler with the language definition

Each item is finished, verified and pushed by itself.

- [x] **VB6 source headers.** A source file starts the way VB6 writes it
  (`Attribute VB_Name = "…"`, and `VERSION 1.0 CLASS` for a class). The
  `UBE SOURCE` header is gone from the compiler, the seed and the
  repository's own sources. Done 2026-11-30; record:
  [tests/source-headers/README.md](tests/source-headers/README.md).
- [x] **VB6 names and declarations.** Type characters on names (`Dim s$`,
  `Mid$`), and `Const MAX = 10` without `As`. `Option Explicit` stays always
  on. Done 2026-11-30; record:
  [tests/type-characters/README.md](tests/type-characters/README.md).
- [x] **Remove the forms that are not VB6**: a declaration with a value
  (`Dim x As T = value`, 68 uses in the compiler and UBECore), `IsNot`,
  `Exit While`, and yes/no library results
  typed `Long` instead of `Boolean`. Done 2026-12-01; record:
  [tests/non-vb6-forms/README.md](tests/non-vb6-forms/README.md). `Exit Loop`
  was removed with them by mistake; see the next item.
- [ ] **Put `Exit Loop` back.** It is the owner's addition
  (`../lang-doc/language-spec.md`, section 3.12). The earlier implementation
  is in commit `966b7a9`; it was removed in commit `9792834`. Record of what
  was built and verified: [LOOP-CONTROL.md](LOOP-CONTROL.md).
- [x] **The VB6 statements that were missing**: `Select Case`, `With`,
  `Property` procedures, `Enum`, `Optional`, `ReDim` and `Erase`, `Declare`
  with `ByVal` at the call site, `GoSub`/`Return`, `On … GoTo`, and the
  numbered-file statements. Done 2026-12-02; record:
  [VB6-STATEMENTS.md](VB6-STATEMENTS.md), which names the record of each
  statement.
- [ ] **VB6 values.** In hand; the steps done and the open points are in the
  next two lists.
- [ ] **`AndAlso` and `OrElse` in `#If`.** The evaluator of conditional
  compilation still accepts them (`src/ConditionalExpressions.bas`;
  `tests/conditional-compilation/expression-check.ps1` has cases for them).
  They are not part of UBE (`../lang-doc/language-spec.md`, section 6).
  Remove them.
- [ ] **`Class_Initialize` and `Class_Terminate`.** The compiler refuses
  them (`DeclarationBinder`, through `SyntaxTokens.IsLifecycleName`). UBE has
  both (`../lang-doc/language-spec.md`, section 6). When `Class_Terminate`
  runs belongs to "VB6 object lifetime" below.
- [ ] **Whole-number arithmetic in 64 bits.** `+`, `-`, `*`, `\`, `Mod` and
  the minus sign give the 64-bit answer whatever the kinds of the numbers;
  only the store into a narrower variable fails (`../lang-doc/language-spec.md`,
  section 3.11, changed by the owner on 2026-12-05). Today `Byte`, `Integer`
  and `Long` arithmetic is done in 32 bits
  ([tests/number-kinds/README.md](tests/number-kinds/README.md)). Narrower
  arithmetic stays allowed where the answer cannot differ. The result keeps
  VB6's kind when it fits (today `Integer` and `Byte` results are wrongly
  `Long`); a `Long` overflowing in a `Variant` becomes `LongLong`; `\`, `Mod`
  and the logical operators on `Single`, `Double`, `Currency`, `Decimal` or a
  large written number work in 64 bits. The full VB6 kind table is in
  [vb6-measurements/NUMBERS.md](vb6-measurements/NUMBERS.md).
- [ ] **Every bound a `LongLong`.** Array bounds, `LBound`, `UBound` and every
  index, in the compiler, the library and the runtime
  (`../lang-doc/language-spec.md`, section 4; owner, 2026-12-05). Today they
  are `Long` and an array has one dimension
  ([tests/array-bounds/README.md](tests/array-bounds/README.md)).
- [ ] **VB6 strings.** A `String` that can be changed in place
  (`Mid(...) =`) and that VB6 code can measure and index as VB6 does. Needs
  a design note first, because the runtime stores text as UTF-8 today
  ([TEXT-SUPPORT.md](TEXT-SUPPORT.md)). Belongs here too:
  - The functions that measure and cut text (`Len`, `Mid`, `Left`, `Right`,
    `Chr`, `Asc`, `InStr`), because what they count depends on how a
    `String` is stored (decided 2026-12-03).
  - Files are read and written as UTF-8, and text read from a file must be
    valid UTF-8. So a `String` cannot hold the bytes of a binary file as it
    can in VB6 (found 2026-12-02).
- [ ] **VB6 object lifetime.** `Class_Terminate` runs as soon as the last
  reference is gone; objects that only refer to each other are still cleaned
  up. Needs a design note first, because the runtime has a tracing collector
  today.
- [ ] **Design with the owner, then build**: self-referencing types,
  extensible native types, inline assembly (`../lang-doc/language-spec.md`,
  sections 3.1, 3.5 and 3.7).
- [ ] **Silent errors, the rest** (`../lang-doc/language-spec.md`, section
  3.4): `WasError` is not built; `Resume` does not exist (8/3/4);
  `On Error Resume Next` and `On Error GoTo 0` do not clear `Err`, and every
  `On Error` statement must.
- [ ] **Update the documentation website** (`../docs/`) to the language
  definition. Recorded at the owner's request on 2026-11-30; to be done
  later. What it involves:
  - Bring back pages the earlier clean-up removed where VB6 has the thing:
    `Print #` as a file statement, and `Print`, `Spc` and `Tab` as what they
    are on objects such as `Debug` and forms.
  - Remove or rewrite pages for what is not part of UBE (`Interface`,
    `AndAlso`, `OrElse`, `IsNot`, `Exit While`, `Inline`, `Adaptive`,
    `Bytecode`, variable hooks, the `UBE SOURCE` header and the rest of the
    list in `language-spec.md` section 6). The manual still shows the removed
    forms.
  - Bring the pages on numbers in line with sections 3.10 and 3.11 and with
    VB6's kinds: `language/topics/types.html` still says a number without a
    type character is a `Long`, and `Xor`, `Eqv`, `Imp` and a `Boolean` or a
    text in arithmetic are not described.
  - Add pages for the owner's additions as they are designed and built.
  - Switch the docs tools (`docs/assets/tools/validate-docs.ps1`,
    `check-validator.ps1`) from `lang-doc/grammar/ube.ebnf` to
    `lang-doc/grammar/language.ebnf`; only then can the old grammar be
    removed.
  - Keep the site's rule that every page says whether a feature is
    implemented.

### VB6 values: done

| Step | Done | Record |
|---|---|---|
| A `Single` and a `Double` become text as VB6 writes them, with the system's decimal sign | 2026-12-02 | [tests/number-text/README.md](tests/number-text/README.md) |
| A text becomes a number as VB6 reads it, with the system's decimal and grouping signs | 2026-12-03 | [tests/text-number/README.md](tests/text-number/README.md) |
| The conversion functions `CBool`, `CByte`, `CInt`, `CLng`, `CLngLng`, `CSng`, `CDbl`, `CStr`, `CVar`, `Hex`, `Oct`, `Str`, `Val`, `Int` and `Fix`; a `Boolean` given to a `Byte` is 255 | 2026-12-03 | [tests/conversion-functions/README.md](tests/conversion-functions/README.md) |
| A written number and the result of an operator have the kind VB6 gives them; `&H` and `&O` numbers. A constant result too large for its kind gets the next wider kind (section 3.10) | 2026-12-03 | [tests/number-kinds/README.md](tests/number-kinds/README.md) |
| `+`, `-`, `*`, `\`, `Mod` and the minus sign on a `Byte` or an `Integer` work as a `Long` (section 3.11) | 2026-12-04 | same record |
| A `Boolean` and a text in arithmetic, `Xor`, `Eqv` and `Imp` everywhere, `And`, `Or` and `Not` on a value with a fraction, the plus sign, and `&17` (octal without `O`). The record lists where the result is not VB6's | 2026-12-04 | same record |
| `LBound` and `UBound`, with the number of the dimension | 2026-12-04 | [tests/array-bounds/README.md](tests/array-bounds/README.md) |
| Every operator on a `Variant`, with VB6's kinds and errors (UBECore module `VariantOperators`) | 2026-12-04 | [tests/variant-operators/README.md](tests/variant-operators/README.md) |
| `Empty` and `Null` as values, Null in every operator, error 94 for Null given to a declared type, Null as a condition that is not true | 2026-12-04 | [tests/variant-values/README.md](tests/variant-values/README.md) |
| A variable, an array, a parameter, a `Function` and a `Property Get` without a type are a `Variant`; a value that is not a variable reaches a `ByRef` parameter as a copy; a variable of a declared type can be handed to a `ByRef` parameter that is a `Variant`. Corrected with it: the variable of a `For Each` holds nothing after a loop that ran to its end | 2026-12-04 | [tests/untyped-declarations/README.md](tests/untyped-declarations/README.md) |
| `Optional` on a `Variant`, with or without a default, and `IsMissing` | 2026-12-04 | [tests/optional/README.md](tests/optional/README.md) |

### VB6 values: open

Each line is one known gap. "VB6 not probed" means that what VB6 does there
has not been tested yet.

Types and values:

- [ ] `Date` as a day count.
- [ ] `Currency`. With it: VB6 passes over the currency sign in a text that
  becomes a number; `CCur`.
- [ ] Fixed-length `String`.
- [ ] Default properties.
- [ ] Late binding on `Object`.
- [ ] The `@` type character.
- [ ] Type characters on the members of a `Type` declaration.
- [ ] Whether VB6 accepts `Name` and similar statement words as ordinary
  names (VB6 not probed).
- [ ] `CDate`, `CDec`, `CVErr`, and `Null` in the conversion functions.
- [ ] `TypeName`, `IsNumeric` and `IsObject` do not exist.
- [ ] `Hex`, `Oct` and `Str` answer Null with error 94 where VB6 gives Null
  (they give a `String` here).
- [ ] `Null` and `Empty` in a `Const` are refused (0/11/27; VB6 not probed).

`Variant`:

- [ ] `ParamArray` (8/3/50). It needs an array of `Variant` made at the call
  from the arguments that are left.
- [ ] An object in a `Variant` beside an operator is error 13; VB6 reads its
  default property.
- [ ] `For` with a counter that is a `Variant` is refused (0/3/21).
- [ ] An element of an array, a member or an object variable of a declared
  type for a `ByRef` parameter that is a `Variant` is refused unless it is
  written in parentheses (0/10/12).
- [ ] A variable of a declared type gets its value from a `ByRef` parameter
  that is a `Variant` when the call has returned, not inside the procedure,
  and not when the call fails.
- [ ] `CStr` of a value that was left out is error 13 (VB6: the text
  `Error 448`).
- [ ] `IsMissing` is `True` for every error value. This matters once `CVErr`
  exists.
- [ ] A tested value of `Select Case` that is a `Variant` is not tested; a
  tested value that is an object needs default properties.
- [ ] `On … GoTo` with a value that is `Null` (VB6: error 94) is not
  checked by its gate.
- [ ] The compiler calls the library for every operator on a `Variant`, also
  where it knows the kind of the other side.
- [ ] Each conversion function takes its value in a `Variant`, where the
  compiler could convert in place when it knows the kind of the argument.

Numbers and operators:

- [ ] A division by a zero written in the program (`1 / 0`) is refused when
  the program is built (0/11/25); VB6 raises error 11 when the statement
  runs.
- [ ] `Not` after another operator (`1 + Not 2`) is refused (8/2/12); VB6
  accepts it.
- [ ] A text beside a number in a `Const` (`Const Ten = "5" + 5`) is refused
  (0/11/24; VB6 not probed).
- [ ] A text for a number in a `Const`, in `#If` and as the default of an
  `Optional` parameter is read by the compiler with a full stop (VB6 not
  probed).
- [ ] A default value that calls a library function on constants
  (`Len("abc")`) is refused (0/11/27).
- [ ] Reading a text with a very large or small exponent as a `Single` or
  `Double` takes about a second (`BinaryFloat.TryParseDecimal` works with
  whole decimal expansions; the compiler reads numbers in a program with the
  same code). It needs a faster reader.
- [ ] `Long` arithmetic takes three more values than `LongLong` arithmetic
  in an unoptimized build (the operands are cut to 32 bits and the result
  widened again). This brought five procedures of the compiler over the
  frame limit named under "Known gaps".

Declarations and arrays:

- [ ] `Static` does not exist, also not before a procedure.
- [ ] `DefInt` and its kin are refused (8/3/37).
- [ ] The compiler does not refuse a declaration that follows a procedure,
  as VB6 does.
- [ ] `ReDim` of a name that is not declared is refused (0/2/10); VB6
  declares a local array, of `Variant` when no type is written.
- [ ] An array declared with a size that is passed to a procedure can be
  resized there and is left without elements by `Erase` (VB6: error 10, and
  `Erase` keeps the size).
- [ ] Arrays with more than one dimension (8/3/14).
- [ ] An array as a member of a class or a `Type` (0/8/11).
- [ ] `Option Base`.
- [ ] `For Each` over an array that was never given a size runs no times
  (VB6: error 92).

A name that is not declared is refused (0/2/10) also without
`Option Explicit`. VB6 would make it a `Variant`; UBE requires the
declaration (`../lang-doc/language-spec.md`, section 3.6). This is not a gap.

`Declare` and calls of libraries:

- [ ] `LongPtr` is not a type yet (`../lang-doc/language-spec.md`, section
  3.3).
- [ ] `Err.LastDllError`, `AddressOf`, `VarPtr` and `StrPtr` do not exist.
- [ ] The elements of an array and the fields of a `Type` take eight bytes
  each, so an array of `Long` cannot be handed to a library as a packed
  buffer.
- [ ] A `ByRef … As String` parameter and a `String` result of a library
  procedure are refused (0/8/93; VB6 passes a `BSTR`).
- [ ] A `Type` is handed to a library as a copy made for the call, so a
  library that keeps its address does not work.
- [ ] A `Type` variable for an `As Any` parameter is refused (0/8/93).
- [ ] `Len` and `LenB` of a `Type` do not exist.

Statements:

- [ ] One call of a procedure holds at most 126 `GoSub`s that have not
  returned (error 28 after that; VB6 held 100,000), because they are kept in
  the frame.
- [ ] `Get` and `Put` do not take an array or a `Type` value.
- [ ] A `Variant` variable in `Input #` and `Get` is read as the kind of
  value it holds.
- [ ] `FreeFile(1)` is refused because a library procedure cannot have an
  `Optional` parameter.
- [ ] `Width #`, `Input$`, `Lock` and `Shared` do not exist.
- [ ] A counted `For` works out the start value, the end value and the step
  in the order they are written. VB6 works out the end value and the step
  before the start value. The decision is recorded in
  [LOOP-CONTROL.md](LOOP-CONTROL.md); `../lang-doc/language-spec.md` does not
  list this difference. For the owner to decide.

The records of the single statements list further differences from VB6;
[VB6-STATEMENTS.md](VB6-STATEMENTS.md) names them by statement.

## Known gaps and failing gates

- [ ] Name the diagnostic numbers in the modules that do not report through
  `Reject`. The survey is in [RECORDS.md](RECORDS.md), "Partly done: names
  for the diagnostic numbers".
- [ ] Two gates fail from unfinished earlier work. Three failed; all had a
  test setup older than the automatic lookup of the standard library. The
  setups were repaired on 2026-12-05, and what is left is this:
  - `compiler/tests/debug-capability` passes again (127 assertions). Its
    probe lacked the `support` folder beside it.
  - `runtime/tests/managed-text/support-install-check.ps1` now gets as far
    as its 26th compile and fails there: it expects a program with only
    numbers to compile when `support\Managed.UBE` is missing, and the
    compiler answers E_ASSET 2/3/0. Since the library is looked up for every
    program, `ManagedSupport.NeedsSource` sees the library's own text and
    classes and always answers yes. Decide whether only what the program
    uses should count (then a small program again needs no support), or
    whether the expectation is out of date.
  - `bootstrap/tests/concurrent-compilation` lacked the `library` folder
    beside its test program. With it, the first cases pass and the case
    "work quota boundary two workers" fails (report line
    `0,1,5,6,56,1,1,117,...`). Not diagnosed. When it passes, the gate will
    build the whole compiler about 39 times; make it cheaper first. Until
    it passes, the position expectations inside it are unconfirmed.
- [ ] Make the expensive gates cheaper without testing less. The audit of
  2026-12-05 (`../bootstrap/RECORDS.md`, "Scripts removed on 2026-12-05")
  found: several gates build each test program six times, where four of the
  builds only prove that the test can fail; `expression-binding/allocation-check`
  does 54 clang builds and `source-scanning/check` about 88, one per case;
  four gates each build the whole compiler for one small probe and could
  share one; `conversion-functions` spends 147 of 166 seconds running its
  program, because `BinaryFloat.TryParseDecimal` is slow on extreme
  exponents. `runtime/tests/managed-text/fault-check.ps1` and
  `runtime/tests/variant/storage-check.ps1` are run by nothing: they need
  an emitted program that no script gives them.
- [ ] A procedure whose frame is larger than a page (4 KB) does not link in
  an unoptimized build: `undefined symbol: __chkstk`, reported as
  E_BACKEND 0/102/1. The runtime has no stack probe. Any user's program with
  a long procedure meets this; so far the compiler's own source and the test
  programs are kept below the limit by splitting procedures. Met again on
  2026-12-01 by a test program for `Declare` and by the compiler's own
  `NativeExpressions.EmitCall`. Only the gates that build the compiler's
  source unoptimized (`emission-cancellation`, `request-cancellation`) notice
  the second kind; the ordinary build is optimized and does not.
- [ ] `compiler/tests/ide-context/loading-check.ps1` fails now and then: the
  optimized program returns 4, which is its check of two threads parsing at
  the same time (`ParallelRequests` in `loading-probe.bas`), or its build
  fails. It passes when run again alone. Found on 2026-12-01 during the
  `Declare` verification; it also happens with the sources and compiler of
  commit 3bac781 (3 runs of 10), so it is older than `Declare`. Either the
  test's waiting or the thread safety of parsing is at fault; the cause is
  not known yet.
- [ ] `bootstrap/tests/shared-storage/check.ps1`, `source-storage/check.ps1`
  and `declaration-binding/check.ps1` have each timed out at 1500 s in a
  full run (two after printing their PASS line) and pass in seconds when run
  again; cause not found.
- [ ] A program that declares `Memory.CollectGarbage` and uses no `String`,
  array or object fails to build with 0/9/62 at 1:1.
- [ ] `std-lib/tests/floating-point/power.ps1` line 90 replaces library text
  that no longer exists, so that replacement does nothing.
- [ ] `ManagedMemory.Collect` still answers `Long`. It is support code the
  runtime calls, and several tests carry a copy of its declaration.
- [ ] `compiler/tests/ide-context/loading-probe.bas` skips tokens with
  `Line > 2`; correct, but no longer tied to a two-line header.
- [ ] [GRAMMAR-WORDS.md](GRAMMAR-WORDS.md) still lists `UBE_Name` because
  it is generated from the old `ube.ebnf`.

A limit to keep in mind: the seed accepts at most 524,288 tokens for a
project (`MaximumProjectTokens` in `../bootstrap/src/SourceParser.bas`). The
limit was 262,144 until 2026-12-01, when `Property` procedures took the
compiler past it and it was raised.

## Paused earlier work

The notes of both tasks are in [RECORDS.md](RECORDS.md), "Paused work".

- [~] Code clean-up of the compiler and UBECore (named constants, then
  readability, behaviour unchanged). Started 2026-11-30 and paused when the
  language was redefined.
- [~] Architecture-review follow-up from 2026-11-28. The list is in
  `../Workplan.md` under "Architecture review follow-up". Its parts in the
  compiler:
  - [~] Find the standard library automatically for an ordinary project,
    from the configured library location, with no generated index to
    maintain. `Compiler.UBE` may keep its own source list so that the seed
    can build it. The gates for lookup, edited sources, visibility and
    unused code pass. Open: isolation through the compilation interface and
    the acceptance of the whole.
  - [~] Stop a compilation that was asked to stop, in every long phase.
    The checks in the backend (before the start and while a tool runs), in
    the scanner, the parser, conditional compilation, source reading and the
    emitter pass their gates
    ([tests/scanner-cancellation/README.md](tests/scanner-cancellation/README.md)).
    Open: the binder, the layout pass and the planner, and the final gate
    with requests at the same time.
  - [~] Runtime value and collector invariants.
  - [~] Refuse a build that overlaps another build to the same output
    ([CONCURRENCY.md](CONCURRENCY.md), "Same-output ownership"). The final
    gate has not been run.

## Complete language and product support

- [ ] Make the native runtime part of UBECore, as the owner decided on
  2026-11-30. First move ownership: the runtime text becomes UBECore source,
  split into the per-platform `ube.target.*` layer and the portable rest, and is
  no longer authored inside VB6 modules. Then rewrite pieces in UBE as `Declare`,
  `AddressOf` and pointer types become available. Starts after the test baseline
  is settled. Decision, measurements and open details:
  [Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#runtime-ownership).
- [ ] Make `String` literals static, so that evaluating one allocates nothing,
  and let the compiler source hold its fixed text in place. Today a literal is a
  managed allocation on every evaluation, so the compiler keeps its text in
  [the text catalog](text/README.md) instead. This needs static text in the
  managed runtime and a literal-only `String` subset in the bootstrap. When it
  is done, the catalog and its generated module can be retired.
- [~] Define what belongs to the compiler and what to UBECore, and list the
  VB6 runtime names: [LANGUAGE-SURFACE.md](LANGUAGE-SURFACE.md) and the
  [library inventory](../std-lib/INVENTORY.md), which holds the open
  questions.
- [~] Prove managed memory, checked arithmetic, conversions, native threads,
  the lifetimes of objects and events, and the boundaries to foreign code
  with focused acceptance tests. Done for `String`, numbers and aggregates
  of fixed size. Open: objects, events, finalizers and wider boundaries to
  foreign code.
- [ ] Events, and interfaces with `Implements`
  ([CLASS-MEMBERS.md](CLASS-MEMBERS.md), "Not built yet").
- [ ] A method of an instance as the target of `CallNew`, and a field passed
  `ByRef` to work on another thread (same record).
- [ ] Deliver source-level debug information and compiler services for the
  native IDE, using the compiler's thread-safe parallel implementation.
- [ ] Verify optimization, diagnostics, recovery from malformed input and
  portability to other targets, each by itself. That LLVM has a target does
  not show that UBE works on it.
- [ ] Meet the release requirements, the sample requirements and the
  coverage of the offline documentation, with implemented and planned
  behaviour clearly told apart.

Finished:

- [x] Whole-number `*`, `\` and `Mod`, checked, and the UTF-8 scalar codecs
  in UBECore. Record: [RECORDS.md](RECORDS.md), "Checked integer operations
  and Unicode scalar codecs".
- [x] VB6 grouping of arithmetic (decided 2026-11-28): `*` and `/` above
  `\` above `Mod`, powers from the left, in both parsers and in `#If`.
  Record: [RECORDS.md](RECORDS.md), "VB6 grouping of arithmetic".
- [x] The `&&` suffix for `LongLong` numbers; `^` only for powers (finished
  2026-11-28). Record: [RECORDS.md](RECORDS.md), "The `&&` suffix".
- [x] Managed `String` and the typed text library. Record:
  [TEXT-SUPPORT.md](TEXT-SUPPORT.md) and `../std-lib/TEXT.md`.
- [x] `Single` and `Double`. Record: [FLOATING-POINT.md](FLOATING-POINT.md).
- [x] `While`, counted `For`, `For Each` over an array, and the clean-up of
  `For Each` and `SyncLock` on every way out. Record:
  [LOOP-CONTROL.md](LOOP-CONTROL.md).
- [x] Class references and `SyncLock`. Record:
  [tests/object-monitors/README.md](tests/object-monitors/README.md).
- [x] Class fields, `Sub` and `Function` methods and `Me`. Record:
  [CLASS-MEMBERS.md](CLASS-MEMBERS.md).
- [x] `IS_IN_IDE`, conditional compilation and the guarded start of a
  program built for the IDE. The IDE itself is future work. Record:
  [IDE-CONTEXT.md](IDE-CONTEXT.md).
- [x] A failed `If` or `ElseIf` condition records `Err` and takes the False
  branch (2026-11-28). Record:
  [tests/if-errors/README.md](tests/if-errors/README.md).

## Bootstrap and self-hosting

All finished. The numbered entries are in `../bootstrap/RECORDS.md`.

- [x] VB6 can drive LLVM: the bootstrap path is proven. Entry 1.
- [x] The failure-flow prototype: eight assertions at O0/O2, and both
  negative controls refused. Entry 2.
- [x] The smallest source subset the compiler written in UBE needs.
  `../lang-doc/bootstrap-profile.md` and `../bootstrap/SELF-HOSTING.md`.
- [x] `.UBE` project loading with several modules in order (54 cases).
  Entry 3.
- [x] Lexer and parser with kept syntax trees and source positions (37
  cases). Entry 4.
- [x] Name resolution and scalar type checking (76 cases). Entry 5.
- [x] Scalar source to native Windows x64 code (23 groups, with all eight
  failure-flow checks at O0/O2). Entry 6;
  [ACCEPTANCE.md](ACCEPTANCE.md).
- [x] `Byte`, `Integer` and `LongLong` with checked conversions (46 groups,
  with 113 boundary cases at O0/O2). Entry 7; `../bootstrap/DEPENDENCIES.md`.
- [x] Fixed arrays of one dimension and records of fixed size (38 groups).
  Entry 8; `../bootstrap/AGGREGATES.md`.
- [x] Counted buffers and the first UBECore source (25 groups). Entry 9.
- [x] Dynamic arrays and kept element aliases (41 groups). Entry 10;
  `../bootstrap/DYNAMIC-STORAGE.md`.
- [x] Counted file input and output. Entry 12; `../bootstrap/FILE-IO.md`.
- [x] `Do`/`Loop`, `Exit Do`, subtraction, `Or`, `Not`, and the first scanner
  written in UBE, with UTF-8 validation (82 groups of files and tokens, 42
  allocation and depth checks, 37 UTF-8 cases, 13 syntax cases). Entry 13;
  `../bootstrap/SOURCE-SCANNING.md`.
- [x] The module parser written in UBE, with sources and arrays of 1 MiB and
  65,536 tokens and nodes. Entry 14; `../bootstrap/MODULE-PARSING.md`.
- [x] Project storage and declaration binding. Entry 15;
  `../bootstrap/DECLARATION-BINDING.md`.
- [x] Expression binding and checked constant evaluation. Entry 16;
  `../bootstrap/EXPRESSION-BINDING.md`.
- [x] Intrinsic roles and the layout of aggregates of fixed size. Entry 17;
  `../bootstrap/SEMANTIC-STORAGE.md`.
- [x] Native lowering written in UBE (160 failure-injection cases).
  Entry 18; `../bootstrap/UBE-LOWERING.md`.
- [x] `compiler/Compiler.UBE` as the project file of the compiler. Record:
  [RECORDS.md](RECORDS.md), "The compiler project"; how to build:
  [README.md](README.md).
- [x] The compiler builds itself, and the result builds itself again with
  the same LLVM. The same test programs pass through the seed and both
  self-builds. Entries 21 and 22; `../bootstrap/SELF-HOSTING.md`.
- [x] Concurrent compilation with one and two workers, with requests at the
  same time, failure, cancellation and publication; two workers took 9.63%
  less time on the fixed workload. Record: [CONCURRENCY.md](CONCURRENCY.md).
