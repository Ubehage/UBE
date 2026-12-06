# UBE IDE planning entry point

**Not built yet.** The repository holds the design and the work list of the
IDE. It holds no `UBE-IDE/` application.

| Document | Holds |
|---|---|
| [`DESIGN.md`](DESIGN.md) | The planned design: tools, behavior and safety rules |
| [`Workplan.md`](Workplan.md) | The ordered work list. Every item is open. |

The earlier compiler had a guarded test fixture for starting a program from a
host session, described in `compiler/IDE-CONTEXT.md`. That compiler was
removed in commit 76066fc on 2026-12-06; the file is kept under the Git tag
`old-compiler-final`. The compiler being rebuilt plans the IDE's use of its
front end and debug information in `../project-docs/Target-Design.md` 6.18,
6.21 and step S10.
