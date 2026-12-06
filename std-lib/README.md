# UBECore standard library

UBECore is the standard library of UBE. It is written in UBE. The compiler
knows only a small core of the language; `String`, `Variant`, arrays,
objects, the VB6 functions and objects, and the runtime support every program
needs are ordinary library code in this folder
(`../lang-doc/language-spec.md` section 4;
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
sections 2, 3, 7 and 8).

**State: to be rebuilt. Nothing is built now.** The earlier library was
removed on 2026-12-06 and is kept under the Git tag `old-compiler-final`. The
library is built as the compiler's steps need it
([`../compiler/Roadmap.md`](../compiler/Roadmap.md)); from step S3 the
program start, the allocator and `String` come first.

## Layout (Target-Design 8.1)

| Path | Holds |
|---|---|
| `UBECore.UBE` | The library's project file. Every program gets the library without listing it. Not written yet. |
| `src/portable/` | Everything that is the same on every operating system: the native types, `TypeInfo`, the intrinsics, `OperatorRules`, `SoftFloat`, `Whole`, the allocator's logic, reference counting, the cycle collector, conversions, the VB6 functions and objects. Not written yet. |
| `src/win-lib/` | Windows: process and thread entry, callbacks, memory pages, threads, locks, files, processes, the console, the `oleaut32` conversions, `memcpy`, `__chkstk`. Not written yet. |
| `tests/` | The library's gates. Not written yet. |
| `tools/` | Maintenance scripts: reading the VB6 type libraries and building the inventory |

## Documents

| Document | Subject |
|---|---|
| [INVENTORY.md](INVENTORY.md) | The VB6 library functions and where each belongs in UBE |
| [VB6-RUNTIME-INVENTORY.md](VB6-RUNTIME-INVENTORY.md) | The same, one row per VB6 name (generated) |
| `vb6-runtime-metadata.json`, `vb6-objects-metadata.json` | What the VB6 type libraries list, extracted by `tools/read-vb6-type-library.ps1` |
