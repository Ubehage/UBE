# UBE language-definition instructions

This folder contains normative and internal language-definition material.
`README.md` is a reader-facing map; agent rules live here.

- `UBE-language.md` is the normative language source, by the owner's instruction
  of 2026-11-30. Its rule: UBE is Visual Basic 6 plus the additions it lists.
  Where VB6 defines a behaviour and `UBE-language.md` is silent, VB6 applies.
- `language-spec.md`, `language-definition.md`, `grammar/ube.ebnf` and the
  focused contracts were written earlier and were found unreliable in the audit
  at `../project-docs/Specification-Audit.md`. They are being replaced. Do not
  treat a rule in them as settled because it says "approved", "owner-confirmed"
  or "frozen", and do not build a language feature on them alone.
- A decision by the owner is recorded with his own words and the date. Never
  write "the owner approved" without the words.
- Keep grammar and semantic changes synchronized.
- Keep `bootstrap-profile.md` aligned with verified compiler behavior.
- Keep `project-files.md` aligned with manifest and build-system behavior.
- Update references and the public manual in `../docs/` when language behavior
  changes.
- Never document planned behavior as implemented.

Repository architecture and project roadmaps live in `../project-docs/`.
