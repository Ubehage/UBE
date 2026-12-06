# The part of the language the compiler's own source uses

**Replaced by [`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 5.7**, "What the compiler's own source may use". That section is the
profile: the part of VB6 whose meaning is the same in VB6 and in UBE, which
the compiler's shared source keeps to so that VB6 can build the seed from it
(`../bootstrap/UBE-Bootstrap.vbp`). This document is rewritten as that profile
with step S2 of Target-Design section 11.3, when the gate "shared source
profile" exists; until then section 5.7 is the only statement of it.

The earlier version of this document described the subset accepted by the
earlier VB6 bootstrap compiler (`bootstrap/src/`). That compiler was removed
on 2026-12-06; the document and the code are kept under the Git tag
`old-compiler-final` (`git show old-compiler-final:lang-doc/bootstrap-profile.md`).
The new bootstrap has no parser of its own: VB6 builds the real compiler
(Target-Design section 5.4, option B).

This document does not define the language and gives no exceptions to it: the
language is defined by [`language-spec.md`](language-spec.md).
