# UBE language definition

The compiler lives in [`../compiler/`](../compiler/README.md), with
source under `../compiler/src/`. Historical implementation claims do not
establish support in the active compiler; use its current acceptance evidence.

The owner delegated the native-value mechanism decisions on 2026-10-30. Its
adopted `Type Name As StorageType` and explicit intrinsic-binding addition is
in sections 4.1/6.2 and the synchronized grammar. It preserves existing record
rules. Native/rejection evidence is under
`../std-lib/tests/native-type/`; this is not inherited from earlier work.

**Start with [UBE-language.md](UBE-language.md).** It is the language
definition since 2026-11-30: Visual Basic 6 plus a short list of additions. The
documents listed below were written earlier, were audited on that date
([report](../project-docs/Specification-Audit.md)) and are being replaced;
where they disagree with `UBE-language.md`, it wins.

This directory contains UBE's normative and internal language documents:

- [language-spec.md](language-spec.md) is the frozen UBE 1.0 lexical and
  semantic specification.
- [grammar/ube.ebnf](grammar/ube.ebnf) is the frozen core grammar.
- [grammar/conditional-compilation.ebnf](grammar/conditional-compilation.ebnf)
  defines the directive pre-pass whose selected output is parsed by the core
  grammar.
- [project-files.md](project-files.md) defines native project and resource
  formats.
- [bootstrap-profile.md](bootstrap-profile.md) records the subset used to
  bootstrap the UBE-written compiler.
- [language-definition.md](language-definition.md) consolidates the
  approved expanded UBE 1.0 semantics and examples.
- [closure-audit.md](closure-audit.md) tracks the remaining language and
  grammar decisions that must close before the UBE 1.0 candidate is frozen.
- [deferred-questions.md](deferred-questions.md) preserves choices that cannot
  inherit VB behavior without conflicting with portability or approved object
  semantics.
- [conversion-table.md](conversion-table.md) freezes UBE 1.0 implicit
  conversion relationships and failure behavior.
- [error-handling.md](error-handling.md) holds the earlier, more detailed
  wording of the error rules. The rules themselves are in `UBE-language.md`
  section 3.4.
- [managed-memory.md](managed-memory.md) defines precise roots, safe points,
  barriers, collection, finalization, and low-memory behavior.
- [foreign-abi.md](foreign-abi.md) defines generated exports, stable statuses,
  opaque ownership handles, and foreign-library validation.
- [threading.md](threading.md) defines shared access, happens-before ordering,
  synchronization classes, cancellation, limits, and orderly shutdown.
- [grammar/fixtures/](grammar/fixtures/README.md) contains the dependency-free
  source fixture corpus and its machine-readable expected outcomes.
- [tools/validate-grammar.ps1](tools/validate-grammar.ps1) checks the EBNF for
  duplicate definitions, undefined nonterminals, reachability, delimiter
  imbalance, and required productions/literals in both normative grammars.

The public language manual lives in [`../docs/`](../docs/README.md). Project
architecture and development roadmaps live in
[`../project-docs/`](../project-docs/README.md).
