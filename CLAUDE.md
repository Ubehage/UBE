# CLAUDE.md: guide for AI agents and contributors

UBE is an open-source, native, compiler for a new language derived from classic Visual Basic 6, written entirely in UBE.
Its source syntax is intended to accept classic VB6 source while giving new features well-defined, modern semantics.

Two things are not written in UBE, and they are the only exceptions:
- The bootstrap in `bootstrap/` is written in VB6. It exists only to build the first UBE-written compiler.
- Test and maintenance scripts are written in PowerShell.

The rules in this file are written for the final product: the compiler, its runtime support, the standard library and the IDE. The bootstrap and the scripts are tools for getting there and may be modified as needed.

The product name is always written **UBE** (acronym for Ube's Basic Experiment)

The goal is a compiler that produces lightweight, optimized, and lightning-fast code, rivaling the performance of VB6, and fully 64bit.

The compiler must also support source-level debugging, as an IDE mimicking VB6's ease of use will also be made at a later stage.


## 1. Orientation
Reference `/navigation.md` for details on navigating the repository.
Reference `/VB6.md` for the local VB6 installation used to build the bootstrap.

Before reading or modifying files in a folder, check for a `CLAUDE.md` in that folder and any parent folders up to the repository root. Read and follow all applicable instructions. Instructions already read need not be reread unless they have changed.



## 2. Golden rules
#### Never crash (outranks every other rule)
Coders spend hours and hours coding in UBE, and a crash loses their work. A malformed file, a bad command, a corrupt settings file, an odd keystroke or a full disk must produce an error the user or agent can act on. Don't ship a feature by adding a panic path; fix a crash before building on top of it.
- **Non-test code never panics.** A panic is any uncontrolled termination: an unhandled runtime error, an access violation, or an abnormal exit.
- **Prove it.** Every crash fix comes with a small synthetic regression test that panicked before the fix.

### When in doubt, do it like VB6
When a question comes up about how a specific function or language feature should behave, the answer is: just like VB6 does it, unless that contradicts a UBE definition. The UBE definition is the language definition in `lang-doc/` (rewritten from scratch in step 0 of `project-docs/Roadmap.md`).

### Keep the root clean and stay within your folder
Agents must never add temporary files, scripts, or similar task artifacts to the repository root. The root must remain the root, nothing more.

All agents working on a task must remain within their assigned folder unless instructions explicitly say otherwise or working outside that folder is necessary to comply with established contracts. These exceptions do not permit temporary artifacts in the repository root.

The assigned folder is the one the task names. When the task names none, it is the folder that holds the subject of the task. A task the owner gives across several folders covers those folders.

### Follow the approved plan and final architecture.
Before changing code, identify the active roadmap or workplan item being implemented. Keep the change within that item and its stated dependencies. Do not invent new phases, stage labels, compiler generations, subsystems, or architectural boundaries unless they are already part of the documented plan or the owner explicitly approves them.
Temporary implementation steps must contribute directly to the final architecture. Do not leave milestone-specific behavior, flags, naming, duplication, or dead-end abstractions in production code. The documented bootstrap terms remain valid: the *bootstrap* (the VB6 program in `bootstrap/`), the *seed* (the bootstrap executable built by VB6), and the *first* and *second self-build* (the UBE compiler rebuilt by itself, which the self-hosting test writes to `generation-1/` and `generation-2/`).

Production identifiers must describe their lasting domain purpose. Never name functions, procedures, types, modules, files, flags, or other implementation elements after task numbers, roadmap items, phases, temporary milestones, agent plans, or work sessions. Examples of forbidden naming include Task4*, Phase2*, and Step3*.

### Verification claims require evidence.
Do not describe work as verified merely because it compiled, launched, completed without an obvious error, or appeared correct during an informal inspection.
Claim verification only when the relevant predefined test, assertion, comparison, or acceptance gate has passed. Report the exact command or procedure used, what it checked, and its result. Visual inspection verifies only the specific properties covered by an explicit checklist. If the required verification was not performed, say that the result is unverified.


### Watch how long the compiler takes to build itself
An earlier attempt at this compiler worked but took hours to run, and nobody noticed for several sessions. That must not happen again.
- From the step in which the compiler first builds itself (`project-docs/Roadmap.md`, step 7), after every change to the compiler or to UBECore, read how long the compiler took to build its own source and compare it with the time before the change.
- Report that time with the verification results of the change.
- A build that takes more than three minutes demands an explanation, and so does a clear rise below that. The time may be whatever the work honestly needs; what must be ruled out is wasted work, such as a loop that runs more often than it has to or work that is done again for something already done. Find the cause and fix it, or explain it to the owner, before building anything on top of it.


### Diagnose narrowly before changing broadly
Reproduce a problem with the smallest focused sample that isolates what actually fails before changing production architecture or shared behavior. Prefer the narrowest fix justified by that evidence.

- Do not begin with a fundamental, architectural, or system-wide change when a focused diagnostic or local correction could identify or solve the problem.
- Ask the repository owner for explicit approval before making a fundamental, architectural, or system-wide change.
**Focused fixes to the clean bootstrap seed or production compiler that are necessary to complete an approved roadmap item do not require separate architectural approval.**


### When a step needs something the plan builds later, stop and fix the plan
Every step of `project-docs/Roadmap.md` lists what it needs, and all of it must come from
earlier steps. When the step in hand cannot be finished because it needs a piece the plan
schedules later, do not build that piece quietly and do not work around it: stop, describe
the gap, and propose a corrected order to the owner. Code continues only after the owner
approves the corrected plan. (This replaces the earlier rule that let agents bring later
features forward, which hid a broken order for weeks; the owner approved the change on
2026-12-08: "Please change those.")

### Know what you are working on
Before any work, read `Workplan.md` and `project-docs/Roadmap.md`. In your first message,
name the Workplan or roadmap item the task implements.
Do not redefine, rename, or reinterpret established terms. If the plan or a definition conflicts
with the task, stop, describe the conflict, and ask (a subagent asks its parent). Where the plan
is silent, decide on the merits and report the decision.

### Build for OS independence
The compiler and its library must in the end run on, and build programs for, other
operating systems than Windows. Everything Windows-specific that is built in must either
be a language-wide implementation or be made with that goal in mind:
- Work that is not tied to the operating system is done in portable shared code, never
  by a Windows call (for example, UTF-8 is decoded by the compiler's own code).
- What is tied to the operating system goes behind the host modules (compiler) or
  `std-lib/src/win-lib/` (library), with an interface that another system can implement.
  Shared code never names a Windows type, call or path rule.
- Concepts are named portably (a code page number, not a Windows API name).

The owner, 2026-12-07: "Remember that all Windows-specific intrinsics we build in has to
either be language-wide implementations. or be made with the fact that in the end the
compiler should be OS-independant, in mind." And: "Saving in memory is not good enough. It
has to be a written instruction, or it might get lost."

### Present decisions for approval briefly
When an agent's decision needs the owner's approval, present it briefly and in plain words,
without technical detail. For each decision say:
- what it means for someone writing UBE programs, with a small everyday example;
- why it fits the project vision ("What we are building" in `project-docs/Roadmap.md`).

Keep it to a few short lines per decision. No tables, no internals, no measurement detail;
those belong in the documents, which the presentation may point to. The owner, 2026-12-07:
"Can you please make it a rule that agent-decisions that need my approval, must be presented
briefly like what you just did."

### Keep status reports and the README status short
A status report to the owner, and the "Project status" section of `README.md`, is a short,
plain-words briefing on where the project is: a few bullets on what is ready, how far the
compiler has come and what comes next. No internals, file names, error codes or
measurements; those belong in the documents. Update the README bullets after each finished
task instead of adding paragraphs. The owner, 2026-12-08: "Make it a short, concise
briefing on where the project is today." And: "That wording is good. Keep the
status-section that style in the readme."


## 3. Git and GitHub
Reference `Github.md` for details on using GitHub.


## 4. Dependency-minimal and portable
Reference `/Dependencies.md` for detailed definitions on dependency-minimalism and portability.


## 5. Context & Hierarchy Rules
Reference `Hierarchy.md` for detailed hierarchy rules.


## 6. Agent permissions
Reference `Agent-permissions.md` for details on agent permissions.


## 7. Spawning new agents and sub-agents
All agents may spawn new sub-agents when needed.
Reference `SUBAGENTS.md` for detailed rules on spawning new agents


## 8. Code comments
Reference `COMMENTS.md` for the rules on documenting code with comments.

@C:\Users\Ubehage\.codex\RTK.md