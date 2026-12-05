# What the compiler does and what UBECore does

This document draws the line between the compiler and the UBECore library
(`../std-lib/`). The rule behind it is in `CLAUDE.md` of this folder and in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md), section 4: the
compiler understands only the essential building blocks of the language.
Everything else, including the functions VB6 programmers know as built in,
is library code written in UBE.

The table says who is responsible for each part of the whole language. It
does not say what is built. What is built is recorded in the feature
documents of this folder and in `Roadmap.md`.

## The boundary

| Part of the language | The compiler understands | The library supplies |
|---|---|---|
| Source | UTF-8, the rules for names, comments, line continuation, literals, the VB6 headers of source files and their metadata | Unicode data and text algorithms that can be reused |
| Directives | `#Const`, `#If`, `#ElseIf`, `#Else`, `#End If`: the choice of branches and the evaluation of constants | Nothing at run time |
| Declarations | `Dim`, `Const`, `Static`, visibility, `As`, arrays, `Type`, `Enum`, `Implements`, `WithEvents`, options | Operations on data types that can be written as ordinary procedures |
| Procedures | `Sub` and `Function`, properties, parameters, `Optional`, `ParamArray`, `ByVal` and `ByRef`, calls, returns, the check of access | Algorithms that a program can call |
| Flow | `If`, `Select`, `For`, `For Each`, `Do`, `While`, `With`, `Exit`, labels, `GoTo`, `GoSub`, `Return`, `End` | Clean-up support for a program where it is needed |
| Expressions | Precedence, types, the order of evaluation with each part evaluated once, arithmetic, comparisons, the logical operators, identity (`Is`) | Checked operations and conversions where they can be written in UBE |
| Objects | `New`, `Set`, `Nothing`, `Me`, `TypeOf`, initialization, the rules for aliases, lifetime and interfaces | Allocation, the collector and lifecycle support, behind explicit primitives |
| Errors | `On Error`, `Resume`, the paths of an operation that fails, and source positions | The `Err` state of each thread, descriptions and public helpers |
| Threads and events | The capture of `CallNew`, the clean-up of `SyncLock`, event declarations, `RaiseEvent`, the binding of `WithEvents` | Creating threads, locks, dispatch, cancellation and asking whether a thread is alive |
| File statements | The grammar of the statements, the evaluation of arguments, the destinations of assignments, `Mid` as an assignment | File operations, encoding, formatting, ownership of resources and adapters |
| Forms | The syntax of `Load` and `Unload` and what the types require for lifetime | The native framework, windows, controls and the dispatch of the user interface |
| Foreign and low-level code | `Declare`, the restrictions on `AddressOf`, the binding of `Intrinsic` procedures, the check of `Asm` blocks | Adapters for the target and small operations that cannot be written in UBE |

`IS_IN_IDE` is a read-only `Boolean` constant that the compiler supplies for
each compilation ([IDE-CONTEXT.md](IDE-CONTEXT.md)).

## Functions are not words of the language

- A function of the source, such as `Mid$`, `Len`, `Abs` or `DateAdd`, is
  found through an ordinary declaration in the library.
- A library function may need type information or a primitive. Its public
  name does not become a special operation of the compiler for that reason.
- A value worked out when the program is built must be the same as the value
  worked out when the program runs.
- A function may be called with or without its type character: `Left` and
  `Left$` are one function (`../lang-doc/language-spec.md`, section 3.8).
- A name is not reserved because it appears in UBECore. The grammar does not
  list library names.
- `CLngLng` is a UBECore function and needs no grammar
  (`tests/conversion-functions/README.md`). The same holds for a conversion
  to `LongPtr`; the width of a pointer comes from the target of the
  compilation, not from the machine that runs the seed.

Some spellings have more than one role: `Date`, `Time`, `String`, `Error`,
`Input`, `Mid`, `Seek` and others. The compiler decides which role a
spelling has where it stands. Library declarations supply the calls.

## Related lists

- [`../std-lib/VB6-RUNTIME-INVENTORY.md`](../std-lib/VB6-RUNTIME-INVENTORY.md)
  gives every inventoried VB6 runtime name an owner.
- [`../std-lib/INVENTORY.md`](../std-lib/INVENTORY.md) lists the questions
  about behaviour that are open. A name being covered says nothing about its
  exact signature and behaviour.
- [GRAMMAR-WORDS.md](GRAMMAR-WORDS.md) is a generated list of the words in
  the earlier grammar files. It is not a list of reserved words, and it
  still holds words that are no longer part of UBE.
