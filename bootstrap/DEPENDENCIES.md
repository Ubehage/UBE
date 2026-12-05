# What the UBE-written compiler needs from the bootstrap

The bootstrap (the *seed*) is extended only as far as building the UBE-written
compiler requires. This document lists what the compiler's source needs, why,
and which document describes each need. It is not a list of everything the
seed accepts; that list is
[`../lang-doc/bootstrap-profile.md`](../lang-doc/bootstrap-profile.md).

Each need was taken from what the compiler has to do, as the VB6 code of the
seed already does it.

## The needs

| Need | Why the compiler needs it | Described in | Gate |
|---|---|---|---|
| `Boolean`, `Byte`, `Integer`, `Long` and `LongLong` storage, parameters, results, constants and checked conversions | See the table below. | [`bootstrap-profile.md`](../lang-doc/bootstrap-profile.md) | [tests/integer-types](tests/integer-types/README.md) |
| Fixed arrays of one dimension and `Type` records | Source bytes are kept in `Byte` arrays. Tokens and syntax nodes are records that hold a kind, an offset, a length and the indices of parent, child and sibling. They are stored in arrays. | [AGGREGATES.md](AGGREGATES.md) | Removed; see [RECORDS.md](RECORDS.md) |
| The length of an array and a copy of a byte range that is safe when the ranges overlap | Counted reads and writes of files, and byte spans kept by the scanner. | [COUNTED-BUFFERS.md](COUNTED-BUFFERS.md) | Removed; see [RECORDS.md](RECORDS.md) |
| Arrays that grow, and copies that replace the bounds of the target | Buffers for source text, tokens and nodes whose size is not known in advance. | [DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md) | [tests/dynamic-storage](tests/dynamic-storage/README.md) |
| File input and output with explicit file tokens | Reading source files and writing output. | [FILE-IO.md](FILE-IO.md) | [tests/file-io](tests/file-io/README.md), [tests/source-storage](tests/source-storage/README.md) |
| `Do` loops, subtraction, `Or` and `Not`, and strict UTF-8 checking with byte spans | The scanner. | [SOURCE-SCANNING.md](SOURCE-SCANNING.md) | [tests/source-scanning](tests/source-scanning/README.md) |
| Records in flat arrays that hold one syntax tree for each module | The module parser. | [MODULE-PARSING.md](MODULE-PARSING.md) | Removed; see [RECORDS.md](RECORDS.md) |
| Flat pools for a whole project, and a pass over the declarations and signatures of several modules | Declaration binding. | [DECLARATION-BINDING.md](DECLARATION-BINDING.md) | [tests/declaration-binding](tests/declaration-binding/README.md) |
| A pass over expressions and references, and checked constants | Expression binding. | [EXPRESSION-BINDING.md](EXPRESSION-BINDING.md) | [tests/expression-binding](tests/expression-binding/README.md) |
| Checking of intrinsic roles, and the layout of finite records and arrays | Semantic storage. | [SEMANTIC-STORAGE.md](SEMANTIC-STORAGE.md) | [tests/semantic-storage](tests/semantic-storage/README.md) |
| Native code generation from the checked facts | Lowering. | [UBE-LOWERING.md](UBE-LOWERING.md) | See [RECORDS.md](RECORDS.md) |
| A compiler that runs by itself and builds itself | Self-hosting. | [SELF-HOSTING.md](SELF-HOSTING.md) | [tests/self-hosting](tests/self-hosting/README.md) |

## Why the integer types

| What the seed's own code does | What the UBE compiler therefore needs |
|---|---|
| `HostFiles` reads and writes UTF-8 through `Byte` buffers. `NativeBackend` inspects the header bytes of an executable. | `Byte` values and checked conversions, and then byte arrays and counted input and output. |
| Syntax trees and bound trees keep indices, counts and source positions as `Long`. | `Long` behaviour as it is, and refusal of a narrowing conversion that is out of range. |
| `SourceSemantics` checks literals and intermediate values against the signed 64-bit range. | `LongLong` storage, arguments and results in UBE code. The 32-bit `Long` of the VB6 host must not limit the target. |
| Native declarations and binary formats use fields of fixed width. | Conversions among the integer types that keep the value or fail. |

## Facts stated here

- **Scalar cells.** Inside code built by the seed, a scalar may be kept in a
  64-bit cell (`i64`) while the range of its source type is enforced. This is
  a private calling convention. It does not define the memory layout of
  arrays, of records or of calls to foreign code.
- **`Boolean` to `Byte`.** In code built by the seed, converting `True` (-1)
  to `Byte` fails. It does not wrap to 255.
- **Literals without a suffix.** In the seed, a literal without a suffix takes
  the numeric type of the place it goes to, and is widened when needed. A
  literal with a suffix keeps the type of the suffix until the final
  conversion.
- **`Main` and `Err`.** The rules for the entry procedure `Main` and for the
  compiler's own `Err` declarations did not change with the integer types.
  They are in [SEMANTICS.md](SEMANTICS.md).
- **What the parser did not need.** The module parser needed no managed
  `String`, no `Select Case`, no reads of a function result and no recursive
  record layout. It can parse a `Type` that refers to itself; that does not
  make such a layout usable in a program.
- **Record-owned arrays** are not supported by the seed.
- **No new host primitives for binding.** Declaration binding, expression
  binding and semantic storage use the records, arrays and UBECore modules
  that existed before them. They needed no new primitive and no managed
  `String`. Symbols keep the links between named types. They do not keep
  recursive run-time layouts.
- **Threads.** The final compiler must compile with several threads. Its
  state therefore belongs to a compilation request or a work item, and shared
  data is either never changed or is locked. The seed is sequential. That the
  seed works says nothing about the compiler's behaviour with several threads;
  [tests/concurrent-compilation](tests/concurrent-compilation/README.md)
  checks that.
