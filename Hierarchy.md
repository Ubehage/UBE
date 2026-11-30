# Context & Hierarchy Rules

- Each module folder should use `CLAUDE.md` for local boundaries and agent
  instructions. `README.md` is always reader-facing; put internal technical
  design in `DESIGN.md` and resumable work state in the relevant roadmap or
  progress file.
- **The Nearest-Win Rule:** When operating inside a module, the nearest
  `CLAUDE.md` outranks parent instructions on matters local to that module.
  It never overrides the golden rules in the root `CLAUDE.md`,
  `Agent-permissions.md` or `Github.md`.

## Planning and status files

Each file has one job. Do not repeat the same status in several of them; link
to the file that owns it.

| File | Holds |
|---|---|
| `Release-Requirements.md` | Owner-defined requirements for the next release. Only the owner changes them. |
| `project-docs/Roadmap.md` | The long-term phases of the whole project and their exit criteria. |
| `Workplan.md` (root) | The current repository-wide goals and one short handoff note saying where to resume. |
| `<module>/Roadmap.md` | The module's milestones, dependencies and remaining work, one checklist line per item. |
| `<module>/Progress.md` | Only the task being worked on now: its plan, its state, and what is needed to resume it. |
| `<module>/<FEATURE>.md` or a test folder's `README.md` | The lasting record of a finished feature: its scope, decisions, and the commands and results that verified it. |
| `<module>/RECORDS.md` | The same kind of record, for finished work that has no feature document or test folder of its own. |

When a task is finished:

1. Move its verification evidence and decisions out of `Progress.md` into the
   feature document or the test folder's `README.md`.
2. Mark the item in the module roadmap, with a link to that record.
3. Update the root `Workplan.md` only if a repository-wide goal changed.
4. Leave `Progress.md` holding only the next active task.

