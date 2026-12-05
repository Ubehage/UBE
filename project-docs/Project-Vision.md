# UBE project vision

> **Visual Basic, but out of the Kindergarten.**

UBE is a language derived from classic Visual Basic 6. It is compiled to native
64-bit code through LLVM. It accepts classic VB6 source, and gives its new
features well-defined, modern rules.

The vision in the owner's words is in the root [`README.md`](../README.md). The
language is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md). The commitments
below are stated there; this file only points to them.

| Commitment | Where it is defined |
|---|---|
| Every variable must be declared, and types are checked. `Option Explicit` cannot be switched off. | `language-spec.md` section 3.6 |
| Run-time errors happen silently: no dialog, the failed call returns nothing, `Err` records the error. | `language-spec.md` section 3.4 |
| A program starts in `Main`, written as `Sub Main()` or `Function Main() As Long`. | `language-spec.md` section 3.9 |
| Library functions such as `Mid$` and `Left$` are not grammar. They are ordinary names that the standard library supplies. | `language-spec.md` section 2, rule 3, and section 4 |
| Source files keep the VB6 formats. Projects are `.UBE` files, project groups are `.UBG` files, and binary resources are `.UBR` files. | `language-spec.md` section 4; [`../lang-doc/project-files.md`](../lang-doc/project-files.md) |

Build instructions are in [`../bootstrap/README.md`](../bootstrap/README.md).
