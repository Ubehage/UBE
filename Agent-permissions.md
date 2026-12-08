# Agent Permissions

- Agents are authorized to create, modify, move, and delete files within this repository when reasonably necessary to complete the requested task. Preserve unrelated work, follow the project architecture and documentation, and avoid destructive or repository-wide changes unless explicitly requested.
- **CLAUDE.md and all other files containing instructions, rules, or operational guidance for agents are protected.**
  Agents must never delete, rename, relocate, or replace these files without the owner's explicit prior authorization.
  This restriction takes precedence over all general permissions to reorganize, clean up, or modify the repository.
  Agents may edit the contents of these files only when the owner has requested or approved the change. Every edit must preserve the purpose of the file.
- The root `LICENSE` file cannot be changed without explicit approval from the owner.
- Agents may search the web for information whenever needed.
- Agents may run safe tests on the owner's PC: the VB6-built compiler, the UBE compiler and the test programs they make, hidden and without windows, so that nothing interferes with the desktop. VB6 itself runs only on the build machine `UBE Build W11`. The owner, 2026-12-08: "If it doesn't interfere with the desktop, you may always run safe tests."
- Agents may use the VirtualBox virtual machines installed on the owner's PC to develop and test cross-OS support. Any of the machines may be used except the two named `BitManip test`, which belong to another project and may be in use at any time; never start, stop, snapshot, or restore those. Take a snapshot of a machine before using it and restore that snapshot when done. When a needed operating system is not installed and the agent cannot install it, ask the owner.


When implementation makes new contributor guidance necessary, agents should create
or update the relevant documentation as part of the same change. Do not assume that a
document exists merely because an earlier plan mentions it.
