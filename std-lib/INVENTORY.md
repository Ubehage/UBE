# The VB6 library functions and where each belongs in UBE

This document lists what the VB6 runtime library offers and says which part
of UBE provides each item: the compiler, UBECore, or a later library for
windows and the platform. The list with one row per name is
[VB6-RUNTIME-INVENTORY.md](VB6-RUNTIME-INVENTORY.md).

The inventory is a plan. A row in it does not mean the function is built.
The rule for all of these functions is the rule of the language: they exist
under their VB6 names and behave as in VB6
(`../lang-doc/language-spec.md` sections 2 and 6).

## What is built

| Functions | Module |
|---|---|
| `CBool`, `CByte`, `CInt`, `CLng`, `CLngLng`, `CSng`, `CDbl`, `CStr`, `CVar`, `Hex`, `Oct`, `Str`, `Val`, `Int`, `Fix` | `Conversion` |
| `EOF`, `LOF`, `Loc`, `FreeFile` | `NumberedFiles` |
| `IsEmpty`, `IsNull`, `IsMissing`, `VarType` | `VariantValues` |

The name list marks each name as built or not built. Read the state of a
name there.

## What the name list covers

- global functions of the VB6 runtime and their `$` spellings;
- runtime Subs and statements;
- global properties;
- hidden pointer helpers;
- the picture and resource globals of VB6;
- entries that exist only for the Macintosh in the shared runtime metadata.
  They are listed without a promise of support.

Not counted as functions: constants, enums, control events and the Win32 API.

Not part of UBECore by this inventory: Office object models, worksheet
functions, .NET functions, optional OCX controls, DAO, ADO and the scripting
runtime.

The object library also lists methods and properties of objects. They are not
global functions. Examples: `PictureBox.Point`, `TextWidth`, `TextHeight`,
`PaintPicture`, `ScaleX`/`ScaleY`, `Clipboard.GetText` and `Collection.Add`
belong to their object. The interface of forms and controls is separate work.
Internal exports of the VB6 DLL, such as the `__vba` helpers, are machinery
and not functions of the language.

The VB6 list is the base for compatibility. It is not an upper limit for
UBECore.

## Sources

The main source is the type library of the installed Microsoft VB6 runtime
(`msvbvm60.dll`) and `VB6.OLB`. The JSON snapshots in this folder
(`vb6-runtime-metadata.json`, `vb6-objects-metadata.json`) record their hashes
and metadata. No Microsoft executable is copied into the repository. The
extraction tool calls `LoadTypeLibEx` with `REGKIND_NONE`, so nothing is
registered.

Documentation used as a cross-check:

- [Microsoft function index](https://learn.microsoft.com/en-us/office/vba/language/reference/functions-visual-basic-for-applications)
- [Microsoft conversion functions](https://learn.microsoft.com/en-us/office/vba/language/concepts/getting-started/type-conversion-functions)
- [VB6 documentation map](https://learn.microsoft.com/en-us/previous-versions/visualstudio/visual-basic-6/aa232759(v=vs.60))

The modern VBA index is a supplement. It does not define VB6.

### `$` spellings

A separate test compiled small fixtures with VB6, without running them. VB6
accepted 14 `$` spellings beyond those in the type library. It rejected
`LoadResString$` (type-character mismatch) and `StrConv$` (undefined
function). A `$` spelling must therefore not be invented by adding `$` to
every function that returns text.

The test script, `bootstrap/tests/vb6-llvm/probe-aliases.ps1`, is no longer in
the repository. It is in the Git history before 2026-12-05.

In UBE a function may be called with or without its type character; both name
the same function (`../lang-doc/language-spec.md` section 3.8).

## Who provides what

The compiler understands only the basic building blocks of the language.
Everything else is library code written in UBE
(`../lang-doc/language-spec.md` section 4).

| Part | Provides |
|---|---|
| Compiler | Lexical rules, grammar, declarations, name resolution, types, conversions, control flow, order of evaluation, lifetimes, error handling, and code generation |
| UBECore | Ordinary algorithms and the public functions a program calls. A familiar name alone never selects hidden compiler behavior. |
| Intrinsic procedures | A small set of operations that cannot be written in UBE: storage, allocation, atomic operations, target and operating-system calls. The public helpers around them are UBE code. |

- A statement may be compiled into a library call. `Open`, `Print #`, `Get`
  and `Put` are statements, but the file algorithms are in the library, not
  in the compiler.
- `Len`, array bounds and type inspection need facts that only the compiler
  has. The compiler supplies those facts; the rest of the function is library
  code.

The owner column of the name list uses these values:

| Owner | Meaning |
|---|---|
| UBECore | Library function |
| UBECore + compiler metadata | Library function that needs facts from the compiler |
| UBECore + platform | Library function; the operating-system access is behind a target adapter |
| UI/platform library | Belongs to a later library for windows and the platform. Its name and place are not decided. |
| Framework object | A global object or property, not a function |
| Historical ABI only | A hidden old entry, not an additional public function |
| Decision required | See "Open questions" |

## Additions beyond VB6

Both functions come from VBA7. They are ordinary library functions, not
keywords.

| Function | Result | State |
|---|---|---|
| `CLngLng(expression)` | `LongLong` | Built: `Public Function CLngLng(ByVal Value As Variant) As LongLong` in `Conversion` |
| `CLngPtr(expression)` | `LongPtr` | Not built |

- A value with a fraction is rounded to the nearest whole number; a value
  exactly halfway goes to the even number.
- A value outside the range is error 6. The call then returns nothing and the
  statement fails (`../lang-doc/language-spec.md` section 3.4).
- Success leaves `Err` unchanged.
- The range of `CLngPtr` follows the pointer size of the compilation target,
  not of the machine that runs the compiler.
- `CLngPtr` gives a number. It does not give access to memory.

Other VBA7 functions may be considered one by one.

## Planned rule: what a text function does with other kinds of values

Not built. The rule concerns functions that take text, such as `Mid$`, when
they are given a value that is not text:

- A pointer value is used as the text of its number. An object, or another
  value that stands for a handle, is used as the text of a unique handle
  number. The function never reads the memory or the object behind it.
  Example: for a pointer or object handle of 12345, `Mid$(value, 2, 3)`
  returns `"234"`.
- The pointer rule applies only to a pointer or address value that the
  program passed explicitly. It never applies to an internal storage address
  or to a guessed address of an unknown value.
- An array is rejected when the compiler knows the type. This does not remove
  array parameters from functions such as `Join`.
- A `Variant` is passed as it is. The function looks at what it holds and
  calls `Err.Raise` for an array or a user-defined type.
- An `Enum` value is used as the text of its number, not of its member name.
- A user-defined type is rejected as a whole, also when it has only `String`
  fields. The caller may pass fields one by one. The library does not join
  fields.

## Open questions

No decision exists for these. Until one exists, VB6 behavior is the rule
(`../lang-doc/language-spec.md` section 2).

- The byte functions (`AscB`, `MidB`, `LenB`, `StrConv` and the like): VB6
  works on UTF-16 and ANSI bytes; UBECore stores text as UTF-8.
- The pointer helpers `VarPtr`, `StrPtr` and `ObjPtr` with managed memory.
- `CVErr` and `IsError`: a `Variant` that holds an error value.
- `CallByName`, `CreateObject` and `GetObject`: compatibility with COM
  components is not promised (`../lang-doc/language-spec.md` section 4), and
  nothing may depend on COM without saying so.
- `Calendar`, and the functions that only exist on the Macintosh (`MacID`,
  `MacScript`).
- Per-thread state: the `Dir` enumeration, the random-number state, file
  numbers, formatting state and the current directory.
- Settings kept in the registry, activating other programs, `SendKeys` and
  event pumping need defined behavior on each platform and defined failures.
- `Spc` and `Tab` exist only inside a `Print` list. `Mid` assignment, the
  `Input` statement, the `Seek` statement and setting `Date` and `Time` are
  different things from the functions with the same names.

Before a function is built, write down its declaration, the types it accepts,
its result type, what happens with omitted arguments, its results on success
and failure, its `Err` numbers, whether it allocates, whether it is safe with
threads, the platforms it works on, and the test cases.

## How to rebuild the lists

Run from the repository root:

```powershell
rtk proxy powershell -NoProfile -File std-lib/tools/read-vb6-type-library.ps1 -Output std-lib/vb6-runtime-metadata.json
rtk proxy powershell -NoProfile -File std-lib/tools/read-vb6-type-library.ps1 -Library "C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.OLB" -Output std-lib/vb6-objects-metadata.json
rtk proxy powershell -NoProfile -File std-lib/tools/build-vb6-inventory.ps1
```

A pass shows that every name in the metadata and in the function index has a
row. It does not show that any function behaves correctly or that signatures
are complete. A newly found name gets a new row; it is not left out to keep a
count.

## Results recorded 2026-11-10

- Runtime metadata: msvbvm60.dll 6.00.9848; both input hashes are in the JSON.
- Inventory generator: all 138 independently listed function/conversion names
  accounted for; the broader ledger also includes subs, properties and aliases.
- Grammar word extraction: 181 distinct alphabetic literals, including
  contextual and recognized-but-rejected forms.
- Alias compiler: VB6 6.00.9782. The build ran outside the restricted sandbox,
  because the sandbox prevents the registry access VB6 needs. No registry
  settings were changed.
