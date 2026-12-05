# UBE target design

Written 2026-12-05. This is the design of UBE as it should be: the build
chain, the compiler, the values and the runtime, the library, the tests, the
speed targets, and the order in which it is built.

How to read it:

- `lang-doc/language-spec.md` is the language definition. It wins over this
  document. Where this document needs a VB6 fact, it cites a measurement.
- Earlier decisions, existing code and `project-docs/Architecture-Decisions.md`
  carry no weight here. The existing code was read only to learn what went
  wrong (Appendix C).
- **Measured** means it was run with real VB6 or the pinned LLVM on the
  owner's machine. Every measurement is in Appendix A, with its label
  (V1-V8 for VB6 values, M1-M17 for the build chain, L1-L5 for LLVM, and
  RS, RF, RB for the measurements of the three reviews, A.4).
  **Estimate** means a number that was not measured. **Decided** means a
  technical choice made here on its merits.
- Section 9 holds the only questions for the owner. Everything else in this
  document is decided, or is listed in section 10 as something to measure
  first.
- Appendix B lists the places where the three parts of the first draft
  disagreed, and how each was settled. Appendix D lists every finding of the
  three independent reviews of this document and how each was resolved.

Contents:

1. What UBE is built to do
2. The build chain, as a person experiences it
3. The compiler
4. Values, memory and the runtime
5. The library and the operating-system layer
6. Testing, including the VB6 comparison suite
7. Performance targets
8. The order in which it is built
9. Questions for the owner
10. Not settled: to be measured before it is built
- Appendix A: measurements
- Appendix B: conflicts between the draft parts, and how they were settled
- Appendix C: what the existing compiler taught
- Appendix D: review items and how each was resolved

---

## 1. What UBE is built to do

UBE compiles VB6 source to fast, native, 64-bit programs. A valid VB6 source
file is a valid UBE source file and means the same, except where
`language-spec.md` says otherwise. The compiler is written in UBE and builds
itself.

The requirements, from the owner and the root `CLAUDE.md`:

1. VB6's meaning, measured with real VB6, plus the owner's additions:
   self-referencing types, `CallNew` and `SyncLock`, `LongLong` and `LongPtr`,
   `Intrinsic`, silent errors and `WasError`, extensible native types, inline
   assembly, `Exit Loop`, 64-bit whole-number arithmetic with VB6's result
   kinds, `LongLong` bounds, and "a program's own names win".
2. Never crash. Every failure in the compiler, the runtime and a generated
   program is a controlled error.
3. Native 64-bit code through LLVM, as fast as VB6 or faster.
4. A multithreaded, thread-safe compiler whose build time is watched.
5. Source-level debugging from the start; later an IDE like VB6's.
6. Dependency-minimal: LLVM/Clang is the only prerequisite. No C runtime.
7. The owner's build vision: "anyone can load and compile the VB6-bootstrap in
   VB6, and then compile their way up to the final UBE compiler. Without
   having to run any scripts or assemble different modules together."

The design in one page:

- **The chain.** The compiler's own source is valid VB6. VB6 builds it
  directly into the *seed*, a 32-bit copy of the real compiler. A person runs
  the seed once. It builds generation 1 (64-bit), generation 1 builds
  generation 2, generation 2 builds generation 3, and the seed checks that
  they are identical byte for byte. The result is `bootstrap\bin\UBE.exe`.
  There is no second compiler, no script and nothing to assemble (section 2).
- **The compiler.** Eleven passes, each run once: read, select `#If` lines,
  scan, parse, collect declarations, declare (one symbol table and one type
  table), bind, whole-program facts, lower, write LLVM text, run Clang, link
  with lld-link. Files, procedures and modules are worked on in parallel.
  The syntax tree is never rewritten. A lowered control-flow form makes order
  of work, silent errors and cleanup explicit. CodeView debug information and
  a PDB from the first day. Output is byte-identical between builds
  (section 3).
- **Values.** VB6's own layouts where a program can see them: UTF-16 `String`
  with the BSTR layout, 16-byte `Variant` with VB6's tags, column-major arrays
  with a lock count (64-bit bounds, up to 60 dimensions), records in the x64 C
  layout. Objects are reference counted, so `Class_Terminate` runs at VB6's
  moment; objects that only refer to each other are found by a cycle
  collector. Errors travel as a status bit in a register; there is no
  unwinding. A program that never starts a thread pays nothing for threads
  (section 4).
- **The runtime** is UBE source in the standard library. Only a few dozen
  lines (process entry, `memcpy` and friends, `__chkstk`, thread and callback
  entry) are below UBE, and the compiler writes them itself. Windows
  facilities come from `kernel32.dll`, plus `oleaut32.dll` for VB6's
  locale-dependent conversions, which VB6 itself takes from there
  (section 5).
- **Tests.** The chain verifies itself. PowerShell gates test behaviour. The
  VB6 comparison suite runs the same probe through VB6 and UBE and requires
  the same output, except where the spec names a difference (section 6).
- **Speed.** Generated code must be no slower than VB6 on any benchmark line,
  and much faster for strings, objects and calls. The compiler's front end
  should handle its own source in a few seconds (section 7).
- **The way there.** Today's compiler keeps working until the new compiler
  builds itself. The new one grows in steps, each with its gates green, and
  replaces today's at the first byte-identical self-build (section 8).

---

## 2. The build chain, as a person experiences it

### 2.1 What a person needs

- VB6 with Service Pack 6. The recorded builds used 6.00.9782.
- LLVM for Windows x64. The default folder is `C:\Program Files\LLVM`. The
  recorded builds used Clang 23.1.3.
- Nothing else: no PowerShell script, no Windows SDK, no C runtime.

### 2.2 The steps

1. Clone the repository.
2. Open `bootstrap\UBE-Bootstrap.vbp` in VB6.
3. Choose **File > Make UBE-Bootstrap.exe…** and choose the folder
   `bootstrap\bin\` in the clone. The VB6 IDE suggests the folder it used
   last, not the project's `Path32` (measured, RB4), so the person must pick
   the folder. (From a command prompt, `VB6.EXE /make
   bootstrap\UBE-Bootstrap.vbp` uses `Path32` and needs no choice, M7.) Do
   not save the project when VB6 asks; nothing was changed.
4. Run `bootstrap\bin\UBE-Bootstrap.exe`, by double-click or from a command
   prompt with no arguments.

Step 4 opens a console window (the seed is a console program, M8) and prints
each step:

```text
UBE bootstrap
Root:     C:\src\UBE
LLVM:     C:\Program Files\LLVM\bin (clang 23.1.3)
Step 1 of 3: the seed builds generation 1 ...     ok   75 s
Step 2 of 3: generation 1 builds generation 2 ... ok   45 s
Step 3 of 3: generation 2 builds generation 3 ... ok   45 s
Check: generation 2 and generation 3 are identical ... ok
Check: generation 1 and generation 2 are identical ... ok
The compiler is bootstrap\bin\UBE.exe
Press Enter to close this window.
```

The times are estimates (section 7.2). The last line appears only when the
seed has its own console window (it was double-clicked); it finds this with
`GetConsoleProcessList`. From a command prompt it ends with exit code 0.

On any failure the seed prints what failed, where the full log is
(`bootstrap\bin\bootstrap.log`) and what to do, and exits with a non-zero
code. `bootstrap\bin\UBE.exe` is written only after the checks pass; a
compiler from an earlier run stays as it was.

### 2.3 What the steps leave behind

```text
bootstrap\bin\README.md                 checked in, so the folder exists (M7)
bootstrap\bin\UBE-Bootstrap.exe         the seed (32-bit, built by VB6)
bootstrap\bin\generation-1\UBE.exe      built by the seed (+ UBE.pdb)
bootstrap\bin\generation-2\UBE.exe      built by generation 1 (+ UBE.pdb)
bootstrap\bin\generation-3\UBE.exe      built by generation 2 (+ UBE.pdb)
bootstrap\bin\UBE.exe                   a copy of generation 2: the compiler to use (+ UBE.pdb)
bootstrap\bin\bootstrap.log             every command, its output and its time
```

Everything in `bootstrap\bin\` except `README.md` is ignored by Git. The
`.vbp` sets `Path32="bin"` (relative to the `.vbp`, M7), so VB6 writes the
seed there. Its `[VBCompiler]` section sets
`LinkSwitches=/SUBSYSTEM:CONSOLE /LARGEADDRESSAWARE` (M8). `*.vbw`, the
workspace file VB6 writes when it closes, is ignored by Git.

The `.vbp` is checked in exactly as the VB6 IDE writes it, with every key the
IDE adds when it saves (about 20, RB5) already present, and with an explicit
`VersionCompanyName=""`. Otherwise a person who saves the project gets a
changed file with their registered user name in it. The "project lists
agree" gate ignores these IDE-only keys.

Whether a clean VB6 SP6 (without the vbAdvance add-in that is installed on
the owner's machine) honours and keeps the `[VBCompiler]` section is not yet
verified (RB5). It is tested on a clean VirtualBox machine before step S2
(section 8). If it is not honoured, the seed is built as a GUI program and
attaches to its parent's console (`AttachConsole`), or makes its own
(`AllocConsole`, M10); its exit code still reaches PowerShell. Without the
large-address-aware flag the seed has 2 GB, still eight times today's peak
(M4).

If the person saved the seed somewhere else, the root search of section 2.11
fails. The seed then says exactly that: "put UBE-Bootstrap.exe in
bootstrap\bin of the clone, or run it with /root <clone folder>". The search
also tries the current folder and its parents.

The folder is `bootstrap\bin\`, not `bin\` at the repository root, because
the root `CLAUDE.md` keeps the root clean. The search for the UBE root
(section 2.11) finds the clone from both `bootstrap\bin\` (two levels up) and
`bootstrap\bin\generation-2\` (three levels up).

A second run replaces the files of the first run in those folders. It never
deletes anything it did not write. Each generation's build folder (section
3.16.5) is inside its generation folder.

### 2.4 The seed with arguments, and later builds

With arguments, the seed is simply the compiler, with the same command line
as `UBE.exe` (section 2.13): `UBE-Bootstrap.exe Project.UBE /out Program.exe`.
Tests use this. The no-argument chain is the only thing the seed does that
`UBE.exe` does not; its code is `bootstrap\host\BootstrapChain.bas`, part of
the VB6 host.

Once `bootstrap\bin\UBE.exe` exists, the compiler is rebuilt with itself:
`UBE.exe compiler\Compiler.UBE /out <folder>\UBE.exe`. The compiler refuses
to write over the executable it is running from, and says so. VB6 is needed
again only to start from nothing. When VB6 can no longer be run, the chain can
start from any earlier `UBE.exe`; VB6 is the root of trust, not a permanent
requirement.

### 2.5 The generations and the checks

| Name | Built by | From | Code that produced it |
|---|---|---|---|
| seed | VB6 | shared source + VB6 host | VB6's code generator |
| generation 1 | the seed | shared source + UBE host + library | the compiler, running as VB6 code |
| generation 2 | generation 1 | the same | the compiler, running as UBE code (first self-build) |
| generation 3 | generation 2 | the same | the compiler, running as UBE code (second self-build) |

All generations are built from the same `compiler\Compiler.UBE`, with the
same options (optimisation level 2, section 3.16.4) and the same LLVM.

1. **Generation 2 equals generation 3, byte for byte**, the `.exe` and the
   `.pdb`. This is the fixed-point check: the compiler reproduces itself
   exactly. It is required; without it `bootstrap\bin\UBE.exe` is not written.
2. **Generation 1 equals generation 2, byte for byte.** Generation 1 was made
   by the compiler's code compiled by VB6, generation 2 by the same code
   compiled by UBE. Equal bytes show that UBE ran the compiler's source the
   way VB6 runs it. In the test gates this is required. In a person's chain a
   difference is a warning, not a failure, as long as check 1 passes: the
   final compiler is consistent, and the warning asks the person to report a
   UBE conformance bug.
3. The gates (section 6) then run against `bootstrap\bin\UBE.exe`.

Byte identity is possible because the compiler's output depends only on the
source files, the project file, the compiler and the LLVM version (section
3.17). A negative control in the chain gate changes one byte of a copy of
generation 3 and checks that the comparison reports it.

### 2.6 Why VB6 builds the real compiler

**The question.** On a machine with only VB6 and LLVM, what builds the
compiler the first time?

**What the spec says.** Section 2: a valid VB6 source file is a valid UBE
source file. So a compiler written in the VB6 part of UBE is also a VB6
program. Section 4 allows a project to list sources outside its folder; VB6
allows the same in a `.vbp` (M6).

**Options.**

- **A. A separate small bootstrap compiler written in VB6** (as today:
  `bootstrap\src\`, 14,752 lines). Its real cost is the subset. Either the
  subset stays small and the compiler is written in a cramped language
  (today: no `String`, `Enum`, `Select Case` or classes; text packed into
  numbers; 18 one-letter parameters), or the bootstrap grows towards a second
  full compiler. Every feature the compiler's source uses must be built
  twice. It has its own code generator and runtime, which must be kept
  correct. Its output differs from the real compiler's by design, so it can
  be checked only by behaviour, never by comparing bytes.
- **B. VB6 builds the real compiler directly.** The compiler's own source is
  valid VB6. There is no second compiler: the bootstrap is a project file
  plus a few modules that give VB6 what it lacks. The source may use
  everything VB6 and UBE treat the same (`String`, `Enum`, `Select Case`,
  classes, records, dynamic arrays). The price: the shared source cannot use
  UBE's additions; 64-bit numbers, threads and operating-system calls go
  through host modules that exist twice (section 2.8), and the source avoids
  the places where UBE deliberately differs from VB6 (section 2.9). The seed
  runs the same source as the final compiler, so its output should be the
  same bytes. A difference is a UBE conformance bug, found for free; the
  compiler's own source becomes the largest VB6 conformance test.
- **C. An interpreter written in VB6** that runs the compiler's source. It
  must implement every feature the compiler uses, as in A, and tree
  interpreters usually run 30 to 100 times slower than native code (estimate,
  not measured). Rejected.
- **D. Staged bootstrap compilers** (the owner allowed "2 or 3
  bootstrap-level compilers" if they "just work"). Its only gain over B: the
  real compiler's source could use `LongLong` and `CallNew` directly. Its
  cost: stage 2 accepts full UBE, so it is a second complete compiler written
  in a cramped core language; stage 1 is a third. Three code generators must
  stay correct, and only behaviour can be compared. Rejected. B is itself a
  chain of stages in the owner's sense, but every stage is the same compiler.
- **E. A tiny core language for the real compiler.** This is A with a fixed
  subset; it produced today's unreadable compiler source. Rejected.
- **F. A checked-in seed** (the compiler's LLVM IR or executable in the
  repository). A large generated artifact nobody can review, refreshed on
  every change, and against the owner's vision that the chain starts from
  source in VB6. Rejected as the way to build.

**Choice: B.** It is the only option with no second compiler, the only one
where the compiler's source is ordinary readable VB6 from the first day, the
only one where the bootstrap can really be frozen (the hosts depend on
Windows and VB6, not on the language UBE grows into), and it gives the
strongest check: two builds of the same source must give the same bytes.

**Risks, honestly.** The first self-build needs UBE to compile every VB6
feature the compiler's source uses. This decides *when* the first self-build
happens, not whether development can proceed: the seed is a working compiler
all along. VB6's own limits (65,534 lines per module, M17; very slow builds
of huge procedures, M16) do not matter at the sizes of section 2.9. The
32-bit address space needs care (M4, M8). VB6 also fails silently above about
32,000 unique public names (RB9: 31,500 build; 32,500 fail with exit code 1
and an empty log). Today's compiler has 3,099; the new one is projected at
8,000 to 12,000, far below.

**Tests.** Gate "seed builds": VB6 `/make` of `bootstrap\UBE-Bootstrap.vbp`
succeeds and the result is a console, large-address-aware program. It fails
at once if someone uses a UBE-only feature in shared source. It reports the
count of unique public names, and reads "exit code 1 with an empty log" as
the name limit. Gate "chain": section 2.5.

### 2.7 What the bootstrap folder holds

| File | Lines (estimate) | Changes when |
|---|---|---|
| `UBE-Bootstrap.vbp` | about 100 | a shared compiler file is added, renamed or removed |
| `host\HostEntry.bas` | 150 | practically never |
| `host\HostConsole.bas` | 100 | never |
| `host\HostFiles.bas` | 300 | the compiler needs a new file operation |
| `host\HostProcess.bas` | 300 | rarely |
| `host\HostText.bas` | 100 | never |
| `host\HostWork.bas` | 30 | never |
| `host\HostWhole.bas` | 400 | never (64-bit arithmetic is complete) |
| `host\HostClock.bas` | 20 | never |
| `host\BootstrapChain.bas` | 200 | never |
| `bin\README.md` | | |
| `README.md` | | |

About 1,700 lines of VB6, against 14,752 today. It stays frozen while the
language grows, because the language grows in what the compiler *accepts*
(shared source, built by VB6 like the rest), not in what the compiler's own
source *uses* (section 2.9). The bootstrap has no code generator, no runtime
and no parser. The seed is never shipped and never builds user programs for
real use, so its speed and 32-bit limits matter only for generation 1.

### 2.8 The host modules

**The question.** What differs between the VB6 build and the UBE build of the
compiler, and where does that code live?

**Decided.** The compiler is shared source plus one *host*. A host is a set
of modules with the same public names and signatures in both builds:

| Host module | Shared code calls | VB6 host (`bootstrap\host\`) | UBE host (`compiler\host\`) |
|---|---|---|---|
| `HostEntry` | nothing; it calls the shared `CompilerCommand.Run(Arguments() As String) As Long` | `Sub Main`: reads the command line with `GetCommandLineW` and splits it as Windows does; an `On Error GoTo` handler turns any unhandled VB6 error into an internal compiler error (section 2.10); ends with `ExitProcess` (M9) | `Function Main() As Long`; checks `Err.Number` after `Run` (section 2.10) |
| `HostConsole` | `WriteOut`, `WriteError` (UTF-16 `String` in) | `WriteConsoleW` to a console (M10), `WriteFile` with UTF-8 to a pipe or file | the library's standard streams |
| `HostFiles` | `ReadAllBytes`, `WriteNewFile`, `ReplaceFile`, `FileExists`, `CreateFolder`, `FullPath`, `ExecutablePath`, `DeleteOwnFile`; each returns `Boolean`, with a message on failure | `CreateFileW` and friends, 32-bit `Long` handles, Unicode paths | the library's file procedures |
| `HostProcess` | `StartTool`, `WaitTools`: run `clang`, `lld-link`, `llvm-dlltool` with an argument list, up to N at once, with a time limit, collecting exit codes and output | `CreateProcessW`, a job object, `WaitForMultipleObjects`, 32-bit structure layouts | the library's process procedures |
| `HostText` | `DecodeBytes(Bytes, CodePage)`, `SystemCodePage`, `RegionalSettings` (decimal and list separators, read once per build) | `MultiByteToWideChar`, `GetACP`, `GetLocaleInfoW` | the library's text conversion and locale procedures |
| `HostWork` | `RunWork(Job As Long, Count As Long) As Boolean`: calls the shared `CompilerWork.DoWork(Job, Index)` for every index from 1 to `Count`; `CancelRequested() As Boolean`; `PhaseSucceeded(Phase As Long) As Boolean`; `Heartbeat()` for the watchdog (section 2.10) | a plain `For` loop on the calling thread (M15); `PhaseSucceeded` returns `True` (an error never gets this far in VB6) | workers started with `CallNew`, taking indexes from a shared counter with the library's atomic add; waits for all; checks `Err.Number` after each item (section 2.10) |
| `HostWhole` | the type `Whole` and its operations (below) | `Type Whole: Value As Variant: End Type`, the `Variant` always holding a `Decimal` | `Type Whole: Value As LongLong: End Type` |
| `HostClock` | `Milliseconds()` for the timing report | `GetTickCount` | the library's clock |

`HostWork` is the compiler's work runner (section 3.19). It is a host service
because VB6-built code crashes when a run-time error happens on a second
thread (M15: exit code -1073741819, an access violation, from a thread that
used `On Error Resume Next` and met an error). The VB6 build therefore runs
every work item on the calling thread. The shared source never knows how many
threads run it.

`HostText` was not in the draft's host list. It is needed because decoding a
source file in a Windows code page and reading the regional settings for
`Const` text conversion (section 3.10) are operating-system services, and the
shared-source profile forbids `Declare` and locale-dependent functions.

#### `Whole`: 64-bit whole numbers in both builds

The compiler needs exact 64-bit whole numbers for constant values, constant
folding with error 6 detection (spec 3.10, 3.11), sizes and offsets in data
layouts, array bounds (spec section 4: every bound is a `LongLong`) and the
`i64` constants it writes into LLVM text.

Shared code declares such values as `Whole` and works on them only through
these procedures:

- `WholeFromLong`, `WholeFromText` (decimal, hexadecimal and octal digits as
  scanned), `WholeToLong` (checked), `WholeToText` (decimal, for LLVM text),
  `WholeToHex`.
- `WholeAdd`, `WholeSubtract`, `WholeMultiply`, `WholeDivide` (`\`),
  `WholeModulo`, `WholeNegate`: each a `Function … As Boolean`, `False` when
  the result does not fit 64 bits, so the caller reports error 6 or a
  diagnostic.
- `WholeAnd`, `WholeOr`, `WholeXor`, `WholeNot`, `WholeShiftLeft`,
  `WholeShiftRight` (two's complement, as LLVM `i64`).
- `WholeCompare` (-1, 0, 1).
- `WholeFromDoubleBits`, `DoubleFromWholeBits`: the 8 bytes of a `Double`,
  for writing exact floating-point constants into LLVM text. The VB6 host
  uses `RtlMoveMemory` for this; shared source never touches bytes.

In the UBE host each is one or two lines on `LongLong`, and LLVM inlines
them; the record is 8 bytes and is passed like a `LongLong`. In the VB6 host
`+`, `-`, `*` and compare use `Decimal`, which is exact for 64-bit values
(M11). Text conversion is done digit by digit, never with `CDec` or `CStr`:
under Danish settings `CDec("1.000")` is 1000 and `CDec("1,5")` prints `1,5`
(RB10). `\` and `Mod` use `Fix(a / b)` and then correct the remainder
(M13). `And`, `Or`, `Xor`, `Not` and shifts split the value into two 32-bit
halves with `Decimal` arithmetic and work on the halves as `Long`, because
VB6's own `\`, `Mod`, `And` on a `Decimal` above the `Long` range fail with
error 6 (M12). A range check refuses anything outside -2^63 to 2^63-1.
Estimated 400 lines in VB6, 150 in UBE.

Why a record and not `#If` at every declaration: one declaration of `Whole`
in each host and no `#If` anywhere in shared code. Why not `Currency`: too
narrow, and `\` and `And` fail above `Long` (M14). Why not a type library
that defines `LongLong`: a binary file built by another tool and registered
on the machine. Rejected.

#### Where host code lives

- `bootstrap\host\*.bas`: the VB6 host, listed only in
  `bootstrap\UBE-Bootstrap.vbp`.
- `compiler\host\*.bas`: the UBE host, listed only in `compiler\Compiler.UBE`.
  It may use all of UBE.
- No `#If` in shared code. M5 shows that `#If Bootstrap` would work (VB6 does
  not read the part it skips, even inside a `Type`). Separate files are
  clearer, keep every VB6-only line inside `bootstrap\`, and make a missing
  host procedure a build error in VB6 or in UBE.

**Tests.**

- **`Whole` against itself.** A test program calls every `Whole` operation on
  fixed edge values (0, ±1, ±2^31, ±2^32, ±2^53, ±(2^63-1), -2^63) and on
  10,000 pairs from a fixed pseudo-random sequence, writing one line per
  result. It is built once by VB6 with the VB6 host and once by UBE with the
  UBE host. The outputs must be identical. This also checks UBE's `LongLong`
  arithmetic against VB6's exact `Decimal`.
- **`HostWork`.** The chain gate compares generation 1 (built by the
  one-thread seed) with generation 2 (built on many threads). Equal bytes
  show that the output does not depend on thread scheduling. A schedule test
  (section 3.17) adds reverse order and one worker.
- **The rest of the host** runs in every chain and in the failure gates:
  missing `clang`, failing `clang`, an output folder that cannot be written,
  a path with non-ASCII letters.

### 2.9 What the compiler's own source may use

This is the contract between the build chain and the compiler. "Shared
source" is every module of the compiler except the hosts.

**The rule.** Shared source is valid VB6 and uses only the part of VB6 whose
meaning is the same in VB6 and in UBE. Where UBE deliberately differs from
VB6 (spec sections 3 and 4), shared source stays on ground where the
difference cannot show.

**Allowed.**

- Standard modules (`.bas`) and class modules (`.cls`), early bound
  (`Dim X As ClassName`, `Set X = New ClassName`). `Class_Initialize`.
- `Type` records with fixed and dynamic arrays and nested records; `Enum`;
  `Const`.
- `Long`, `Boolean`, `Byte`, `String`, and `Integer` for storage of small
  values (record fields such as a kind number); dynamic and fixed arrays of
  these and of records and objects, with one or more dimensions.
- `If`, `Select Case`, `For`, `Do … Loop`, `While … Wend`, `With` (on a record
  or an object), `Exit For`, `Exit Do`, `Exit Sub`, `Exit Function`.
- `Sub`, `Function`, `Property Get/Let/Set`, `ByVal`, `ByRef`, `Optional` with
  a default value, `Private`, `Public`, `Friend`.
- Records are passed `ByRef` only (VB6 refuses `ByVal` on a record
  parameter, RB6). A class member with a parameter or result of a `Type`
  declared in a `.bas` module must be `Friend`: VB6 refuses it on a `Public`
  member ("Only public user defined types defined in public object modules
  …", RB6).
- Floating-point values are held as their IEEE bits in a `Whole` and worked
  on only by the shared module `SoftFloat` (section 3.9). Shared source has
  no `Double` and no `Single`.
- Large text (LLVM text, listings, messages in bulk) is built in the shared
  `TextBuffer` class, which grows a `String` by doubling and fills it with
  `Mid$ =`. Building text with `&` in a loop is quadratic in VB6 (RB7: 264 KB
  in 157 ms, 528 KB 1,281 ms, 792 KB 3,172 ms, 1.06 MB 5,625 ms; the buffer
  made 11 MB in 31 ms).
- String functions with binary comparison: `Len`, `Mid$`, `Left$`, `Right$`,
  `InStr` (binary), `AscW`, `ChrW$`, `String$`, `Space$`, `Replace` (binary),
  `Split`, `Join`, `StrComp` with `vbBinaryCompare`, `LCase$`/`UCase$` on
  ASCII text only. `Mid$(…) =` assignment. `&` between strings and `Long`
  values.
- `Hex$`, `CLng` on whole numbers (not on text), `Abs`, `Sgn`, `LBound`,
  `UBound`, `ReDim`, `ReDim Preserve`, `Erase`.
- `Is Nothing`, `Set … = Nothing`.

**Not allowed in shared source.**

| Not allowed | Why | Instead |
|---|---|---|
| `LongLong`, `LongPtr`, `&&` literals | VB6 has none | `Whole` |
| `CallNew`, `SyncLock` | VB6 has none and cannot run threads (M15) | `HostWork`; each work item writes only its own result slot |
| `Exit Loop`, `WasError`, `Intrinsic`, `Asm`, self-referencing types | VB6 has none | ordinary VB6; arrays of records with `Long` indexes for linked structures |
| `On Error`, `Resume`, `Err.Raise`, `Err.Clear`, any use of `Err` | VB6 stops on an unhandled error, UBE continues silently (spec 3.4); an `On Error` statement clears `Err` in UBE | expected failures are tested before they happen, or go through host procedures that return `Boolean`; unexpected ones are caught by the host (section 2.10) |
| Arithmetic whose intermediate result leaves the `Long` range; `Integer` or `Byte` arithmetic that could pass 32,767 or 255 | VB6 gives error 6, UBE works in 64 bits (spec 3.11) | `Long` for all counts; `Whole` beyond that |
| An expression with two calls that change the same state | VB6's order differs between its builds; UBE is left to right (spec 3.13) | one such call per statement |
| `Class_Terminate` | objects in a cycle: VB6 never terminates them, UBE does (section 4.7.10); an error inside it: VB6 reports 40040, UBE does not (section 4.7.8) | nothing; release resources through explicit calls |
| `Variant`, `Object`, late binding, `Currency`, `Date`, `Single`, `Decimal` | not needed; conversion and locale behaviour are a risk | typed variables |
| `Double` and `Single` variables and arithmetic | VB6 native code rounds `Double` results twice (x87 64-bit precision, then 53 bits) and differs from SSE2 in about 2 of 10,000 results (RB1); it also stops with error 6 or 11 on overflow and division by zero, which shared source cannot catch | `SoftFloat` on IEEE bits held in a `Whole` |
| `For Each` | VB6 requires a `Variant` control variable for `For Each` over arrays (RB2: `Long`, record and object arrays all refused) | `For` with `LBound`/`UBound` |
| Text accumulated with `&` in a loop | quadratic in VB6 (RB7) | `TextBuffer` |
| `ByVal` record parameters; records in `Public` class members | VB6 refuses them (RB6) | `ByRef`; `Friend` members |
| `Collection`, `Dictionary`, any reference or component | not needed; speed and case rules are a risk | the compiler's own hash tables over arrays |
| Locale-dependent functions: `CStr`, `Str`, `Format`, `Val`, `CDbl` on text or for floating point, `vbTextCompare`, `Date`, `Now` | the output must not depend on the machine | the compiler's own exact number scanning and formatting; `HostText` |
| VB6 file statements (`Open`, `Get`, `Put`, `Dir`, `Kill`, `MkDir`), `Shell`, `Command$`, `App`, `DoEvents`, `Declare` | ANSI paths, different failure behaviour; `Declare` needs 32-bit and 64-bit forms | `HostFiles`, `HostProcess`, `HostEntry` |
| `LenB`, `VarPtr`, `StrPtr`, `ObjPtr`, `LSet` between records of different layout | they show the host's 32-bit layout, not the target's | the compiler's target description; `WholeFromDoubleBits` |
| `GoSub`, `On … GoTo`, line numbers, `Static`, `As New`, `Implements`, events, default members, forms | not needed; a small profile brings the first self-build early | ordinary procedures and classes |
| Non-ASCII characters in the source text | VB6 reads source in the ANSI code page | `ChrW$(…)` |
| LF-only line ends | VB6 fails to build LF-only files | CRLF, enforced by `.gitattributes` for `*.bas`, `*.cls`, `*.vbp` |

**Rules for speed on many threads** (decided; they follow from section 4.9):

- Hot paths do not move `String`s around. Tables hold `NameId`s and text
  spans (file, offset, length); `String`s are made only for messages and
  output. Assigning a `String` copies it (section 4.3).
- Hot paths read shared frozen tables by index (`Symbols(i).Kind`). They do
  not pass an element of a shared array `ByRef`, use `With` on it, or walk it
  with `For Each`. In the UBE build each of those changes the array's lock
  count with an atomic instruction (section 4.5.6), and 32 threads doing that
  on one array fight over one cache line.
- Work items do not copy references to shared objects in loops. Each copy is
  an atomic count change in many-thread mode.

**Cross-compiling.** The seed is a 32-bit program that writes 64-bit code.
Shared source never takes a size, an alignment or a pointer width from the
program it runs in. Every target fact comes from the compiler's target
description. This rule also lets the compiler target other systems later.

**Sizes.** Modules stay below 5,000 lines and procedures below 300 lines.
VB6's limits (M16, M17) are then far away, and the VB6 build stays fast.

**Enforced by:**

- VB6 itself, which refuses UBE-only syntax (gate "seed builds").
- The chain's comparison of generation 1 with generation 2, which catches the
  subtle cases (order of evaluation, overflow, locale, floating point): any of
  them changes one build's output and not the other's.
- Gate "shared source profile": scans shared source for the forbidden words
  (`On Error`, `Err.`, `Variant`, `Declare`, `Open `, `Command$`,
  `Class_Terminate`, `LongLong`, `Double`, `Single`, `For Each` and so on),
  non-ASCII bytes and LF-only line ends, and reports file and line.

### 2.10 Errors inside the compiler

The compiler must never crash and never write a wrong program silently. One
rule works in both builds:

1. **Shared source contains no `On Error`, `Resume`, `Err.Raise`, `Err.Clear`,
   `WasError` and no other use of `Err`.** An error the code expects (a
   number that may not fit, a file that may not exist) is tested before it
   happens, or handled by a host procedure that returns `Boolean`. So a
   run-time error in shared source is always a bug in the compiler.
2. **VB6 build:** the error travels up the calls to `HostEntry`'s
   `On Error GoTo` handler, which prints "internal compiler error", the error
   number and description, and the phase, and exits with code 3. Nothing is
   published. Error 7 is reported as "the compiler ran out of memory", not as
   an internal error, because it is not a bug.
3. **UBE build:** the error is silent (spec 3.4). The failed statement is
   abandoned and `Err.Number` stays set, because nothing in shared source
   clears it and library procedures never clear a caller's `Err` (section
   5.2). The UBE host checks `Err.Number`:
   - in `HostWork`, on each worker thread, after every work item (`Err` is
     per thread, section 4.1.2). A non-zero value is recorded with the job and
     the item (for example "binding `Module1.Foo`"), and cleared on that
     worker so the next item starts clean;
   - in `HostWork.PhaseSucceeded`, which the shared driver calls at the end of
     every sequential phase and before anything is published;
   - in `HostEntry`, after `CompilerCommand.Run` returns.
   Any recorded error stops the build with the same "internal compiler error"
   message and exit code 3. Nothing is published.
4. **A hang instead of a crash.** In the UBE build, a silent failure could in
   principle leave a loop that never ends (a failed `i = i + 1`), in a work
   item or in a sequential phase. The UBE host runs one watchdog thread for
   the whole process. Shared code calls `HostWork.Heartbeat` at the start of
   every phase and every work item (it is a cheap counter). If no heartbeat
   comes for the time limit (default 300 s, option `/timelimit`), the watchdog
   reports an internal error naming the phase and the items still running,
   and ends the process with code 3. The limit is far above the honest time
   of any phase (section 7.2), so it never fires on a working compiler. The
   seed has no watchdog: VB6 errors are not silent, so a silent failure cannot
   start such a loop there.
5. **Deep nesting.** The parser and the binder are recursive. Nesting deeper
   than fixed limits (256 nested blocks, 512 nested expression levels) is a
   diagnostic (`UBE1xxx` "nesting too deep") in both builds, so the seed's 1
   MiB VB6 stack can never overflow into error 28 and an "internal error"
   (RB11). Whether VB6 itself has smaller limits is measured (section 10) and,
   if so, the limits follow VB6.
6. **A host procedure that expects an error** (for example `FileExists`, which
   may use `On Error` inside) first copies any pending `Err.Number` into the
   host's internal-error record, so that its own `On Error` cannot erase the
   evidence of an earlier bug.

Why not `WasError` at the end of each work item, as the compiler draft
proposed: `WasError` is not VB6, so it cannot appear in shared source, and
reading it clears it. The host's check of `Err.Number` gives the same
protection, in the host, in both builds.

**Tests.** A test option (`/testfault:<phase>`, available only in test builds
of the host) makes the host raise error 5 inside a chosen job. The gate
checks exit code 3, the message, and that no output file was written, for the
VB6 build and the UBE build. Every crash found later gets its own regression
test (root `CLAUDE.md`).

### 2.11 How the compiler finds the library, the runtime and LLVM

**The question.** A built program needs the standard library and the
runtime. Today a built compiler also needs template catalogs, a hand-written
LLVM runtime file, a `.def` file and generated modules, made by scripts.
Where should these come from?

**What VB6 does.** VB6 programs use the VB runtime DLL, found by Windows. UBE
has none: "Library code is compiled into the program" (spec section 4). VB6
finds its libraries through the registry; UBE must not need installation.

**Options.**

1. Embed everything in the compiler executable. The compiler would need its
   library as data at build time: a generating script (against the vision) or
   a resource file the VB6 seed cannot make without another tool. The IDE
   needs the library's source files on disk anyway, to step into library code.
   An embedded copy drifts from the files people edit.
2. Next to each project. Every project would need a copy. Rejected.
3. Files found from the compiler's own location, as Go finds its library.
   One rule for the seed, every generation, a clone and an installed copy.

**Choice: 3.**

- **The UBE root** is the nearest folder, starting at the folder of the
  running compiler and going up at most three levels, that contains
  `std-lib\UBECore.UBE`. For `bootstrap\bin\UBE.exe` and
  `bootstrap\bin\generation-2\UBE.exe` in a clone, that is the clone. For an
  installed copy laid out as `UBE.exe` beside `std-lib\`, it is that folder.
  `/root <folder>` overrides the search (tests use it). If no root is found,
  the message names every folder tried. No environment variable, no registry:
  no hidden state. (The library's project file keeps the name `UBECore.UBE`
  because the owner's root `CLAUDE.md` calls the library UBECore.)
- **The standard library** is `std-lib\UBECore.UBE` and the sources it lists.
  Every program gets it without listing it. Each library module is compiled
  whole and cached (section 3.16.2); the linker drops the procedures no
  program code reaches.
- **The runtime is part of the standard library**: UBE source that uses
  `Declare` for the operating system and `Intrinsic` procedures for the few
  operations only the compiler can produce (atomic operations, reading the
  thread context, a call through an address). Nothing is joined by a script.
- **The few pieces below UBE** (process entry, thread entry, `AddressOf`
  callback entries, `memcpy`, `memmove`, `memset`, `memcmp`, `__chkstk`,
  `_fltused`; section 5.1) are written by the compiler itself. Their LLVM
  text is ordinary code in one compiler module, `StartCode`, in
  `compiler\src\`. At each build the compiler writes them into one extra LLVM
  module, `ube-start.ll`, in the build folder, and compiles and links it with
  the rest. `AddressOf` entries are written into the module of the procedure
  they call. Nothing below UBE is checked in as a file, and nothing is
  generated by a script.
- **LLVM text and messages** are ordinary code and `String` constants in the
  compiler. No catalog files, no generated modules. (They existed only because
  the old subset had no `String`.)
- **Import libraries** are made during each build for the DLLs the library's
  own runtime uses (`kernel32.dll`, `oleaut32.dll`). The compiler writes a
  `.def` file for each, in the build folder, and runs `llvm-dlltool` on it.
  Each is cached by a hash of its text. No Windows SDK is needed. Nothing is
  checked in. A program's own `Declare` statements are bound when first
  called, as in VB6 (section 5.4), so they need no import library.
- **LLVM** is found in this order: the `/llvm <folder>` option; `llvm\bin`
  under the UBE root (for a future release that carries its own LLVM, as
  `Dependencies.md` asks); `%ProgramFiles%\LLVM\bin`; the folders in `PATH`.
  `clang.exe`, `lld-link.exe` and `llvm-dlltool.exe` must come from the same
  folder. The compiler runs `clang --version` once. LLVM's text format
  changes between major versions, so a different major version than the one
  the compiler is tested with is refused, naming the version found and the
  one needed (`Dependencies.md`).

**Tests.** A gate for each rule: a compiler copied to a folder with no root
above it (clear error naming the folders tried); `/root`; LLVM missing; a
fake `clang.exe` that prints another major version; a `Declare` of a function
in a second DLL produces and links its import library.

### 2.12 Project files and sources outside the project folder

- `compiler\Compiler.UBE` lists the shared source (`src\*.bas`, `src\*.cls`)
  and the UBE host (`host\*.bas`). It does not list the standard library: the
  compiler gets it like any program. It also lists
  `std-lib\src\portable\OperatorRules.bas` (section 3.9), which is shared by
  the library and the compiler.
- `bootstrap\UBE-Bootstrap.vbp` lists the same shared source as
  `Module=Name; ..\compiler\src\Name.bas` and `Class=Name; …` (outside its
  folder, M6), the same `OperatorRules.bas`, and the VB6 host (`host\*.bas`).
  It sets `CompilationType=0` (native code), "optimize for fast code", and
  leaves every advanced optimisation off: bounds and overflow checks stay on,
  so a bug in the seed becomes an internal-error message, not memory
  corruption.
- The two lists must name the same shared files in the same order. Gate
  "project lists agree" reads both and compares them. This is the one edit
  the bootstrap needs when the compiler gains a module. (One project file
  read by both would need UBE to read `.vbp` files; two short lists and a
  gate are simpler.)

Sources outside a project's folder (spec section 4):

- A relative path is relative to the project file's folder. An absolute path
  is allowed.
- A file is identified by its full path after resolving `.`, `..` and links,
  so the same file listed twice under two spellings is a duplicate.
- Diagnostics show the path as written in the project file.
- Debug information records the path relative to the project folder (with
  `..\` where needed), so the output does not depend on where the clone is.

### 2.13 The command line

`UBE.exe <project.UBE> [options]`. One option style, VB6's own (`/make`):

| Option | Meaning |
|---|---|
| `/out <file>` | the executable to write |
| `/opt:0`, `/opt:2`, `/opt:s` | optimisation level (overrides the project's `Optimization` key; section 3.16.4) |
| `/jobs <n>` | number of worker threads (default: the processor's threads) |
| `/root <folder>` | the UBE root (section 2.11) |
| `/llvm <folder>` | the LLVM `bin` folder |
| `/timings` | print the time of each pass |
| `/dump:tokens`, `/dump:syntax`, `/dump:bound`, `/dump:lowered` | write a pass's result as text (tests) |
| `/nocache` | do not use the object cache (section 3.16.2) |
| `/timelimit <s>` | the internal-error time limit per job (section 2.10) |
| `/maxerrors <n>` | stop after n errors (default 100) |

Exit codes (decided): 0 built; 1 the program has errors; 2 the build could not
run (a tool or file problem, reported with its cause); 3 internal compiler
error.

### 2.14 What this means for today's files

Not an argument for or against them; a list for the step that judges the
existing code (section 8).

- `bootstrap\src\` (the separate bootstrap compiler) and `runtime\bootstrap\`
  have no place in this design. `bootstrap\host\` replaces them.
- `bootstrap\tools\self-host-sources.ps1`, `compiler-text.ps1`,
  `llvm-templates.ps1`, `build-compiler.ps1`, `std-lib\tools\build-runtime.ps1`
  and `runtime\package-managed-support.ps1` copy, generate or assemble parts.
  Under this design there is nothing to copy, generate or assemble. Test
  scripts stay PowerShell, as the root `CLAUDE.md` allows.
- `compiler\llvm\templates.json`, `templates.bin`, `windows-runtime.ll`,
  `kernel32.def`, `compiler\text\catalog.json` and the generated
  `CompilerText.bas` and `LLVMTemplates.bas` become ordinary compiler code or
  library source.
- `lang-doc\bootstrap-profile.md` would describe the shared-source profile of
  section 2.9 instead of a bootstrap compiler's subset.
- The compiler's shared source must be valid VB6. Today it is not (`LongLong`
  throughout, `&&` literals).

---

## 3. The compiler

### 3.0 The decisions in short

| # | Question | Decision |
|---|---|---|
| D1 | Passes | Read, select `#If` lines, scan, parse, collect declarations, declare, bind, whole-program facts, lower, write LLVM text, Clang, lld-link. Every pass runs once per build. |
| D2 | Syntax tree | A full tree per file, never rewritten. Every node keeps its tokens; every token keeps its place. `Select Case`, `With` and the file statements stay what they are. |
| D3 | Forms between the tree and LLVM | Two: the **bound tree** (names resolved, values typed, conversions written out) and the **lowered form** (a control-flow graph with an explicit order of work and a failure edge on every operation that can fail). |
| D4 | Types and symbols | One type table and one symbol table per build, complete and frozen before any procedure body is bound. |
| D5 | Conversion and result-kind rules | One rule module, `OperatorRules`, shared by the compiler and the library. Constant values are worked out by the compiler's exact routines and checked against the library's run-time routines by a generated agreement test. |
| D6 | Build-time errors | Only in a `Const`, an `Optional` default, an `Enum` value and `#If`/`#Const`, as VB6. Elsewhere a failing constant operation is a run-time error, with a warning. |
| D7 | LLVM | LLVM text, one module per UBE source module plus `ube-start.ll`, compiled by parallel `clang.exe` processes, linked by `lld-link.exe`. ThinLTO at the optimised levels. |
| D8 | Silent errors | A procedure that can fail returns its value plus a one-bit "failed" status in registers. Each operation that can fail branches to its statement's failure block. |
| D9 | Debug information | CodeView and a PDB from the first day, at every optimisation level. |
| D10 | Threads | Numbered work items handed out by the host's work runner (`HostWork`). Each item writes only its own result slot. Results are merged in project order. |
| D11 | Determinism | Nothing in the output depends on thread timing, hash order, addresses, time or the build folder. `.exe` and `.pdb` are byte-identical between builds (L3). |
| D12 | Diagnostics | `file(line,column): error UBEnnnn: text`, VB6's wording where VB6 has a message. Many errors per build. |
| D13 | IDE | The IDE uses the same front end in its own process. The parser never gives up. The unit of re-parsing and re-binding is one procedure. |
| D14 | Speed | Front end at most 4 s for the compiler plus library (about 100,000 lines) on the owner's 32-thread machine; self-build at the chain's level 2 at most 60 s (section 7.2). |
| D15 | The compiler's own source | Ordinary readable VB6 within the profile of section 2.9. UBE's additions only in the UBE host. |

### 3.1 What the compiler must achieve

From `language-spec.md`, the root `CLAUDE.md` and the brief: accept every
valid VB6 source file with VB6's meaning except where the spec says
otherwise; never crash whatever the input; fast 64-bit native code through
LLVM; build itself on many threads with the same result every time;
source-level debug information; serve a VB6-like IDE later; a watched build
time.

Today's compiler fails the first (about sixty places differ from VB6, several
because the parser rewrites statements before types are known), the fifth
(no debug information) and the last in spirit (about 25,000 lines in about
55 s, roughly 450 lines a second).

### 3.2 The passes

```
project file (.UBE)
   |
[P0 Load]        read the project, list source files, read each file's bytes   per file, parallel
[P1 Text]        decode to UTF-16, build the line table                         per file, parallel
[P2 Directives]  find #If/#Const lines, choose the live lines                    per file, parallel
[P3 Scan]        tokens of the live lines, file-local name table                 per file, parallel
[P4 Parse]       syntax tree                                                     per file, parallel
[P5 Collect]     declarations of the file, locals included                       per file, parallel
   |  barrier
[P6 Declare]     one name table, one symbol table, one type table; Type layouts;  sequential,
                 Const and Enum values; Declare/Implements checks; class graph    project order
   |  barrier: tables frozen from here on
[P7 Bind]        bound tree of one procedure; its local facts                    per procedure, parallel
   |  barrier
[P7b Facts]      whole-program facts: reachability, thread mode, which           sequential
                 procedures can fail, borrowed parameters, member numbers
   |  barrier
[P8 Lower]       lowered form of one procedure, cleanup inserted                 per procedure, parallel
   |  barrier
[P9 Emit]        LLVM text of one source module; ube-start.ll                    per module, parallel
[P10 Backend]    clang of each module (separate processes, object cache)         per module, parallel
[P11 Link]       lld-link: executable + PDB                                      one process
```

Every pass reads only what earlier passes produced and writes only its own
results. No pass runs twice. (Today's compiler binds declarations at least
three times per build; Appendix C.)

After P6 the symbol table, the type table and every syntax tree are
read-only. That is what makes P7 to P9 safe on many threads without locks.

P7b is new compared with the compiler draft. It exists because three things
that P8 needs depend on other procedures' bodies, which are known only after
P7: whether a callee can fail (section 3.14.1), whether a callee keeps a
`ByVal` `String` or object argument without copying it (section 4.3.3), and
whether the program can ever have a second thread (section 4.1.3). P7b is
small: a walk over the call graph that P7 recorded.

### 3.3 Source text and scanning

#### 3.3.1 Reading the file

**VB6 and the spec.** VB6 reads files in the Windows code page. The spec
(section 4) adds UTF-8.

**Decided.** P1 decodes each file once into a UTF-16 buffer:

1. A UTF-8 byte-order mark: UTF-8.
2. Otherwise, if the whole file is valid UTF-8: UTF-8.
3. Otherwise: the project's code page (a project key), or the system's ANSI
   code page (`HostText.SystemCodePage`) when the project names none.

The decoded text, a line-start table (one `Long` per line) and the file's
index are kept in a `SourceFile` record. Every position from here on is a
pair (file index, UTF-16 offset). Line and column are worked out only when a
message or a debug record needs them, by a binary search of the line-start
table. Columns count characters from 1, as VB6's editor shows them.

**Why UTF-16.** The program's `String` is UTF-16 (section 4.3). The IDE edits
`String`s. If the compiler also works in UTF-16, the IDE and the compiler
share positions with no conversion, and literals need no re-encoding. The
cost is about 2 MB of memory for the compiler's own source.

**Tests.** Files in UTF-8 with and without a mark, in Windows-1252 with
characters above 127, and an invalid UTF-8 file; positions in messages
compared with VB6's editor.

#### 3.3.2 Logical lines

- ` _` at the end of a physical line joins it to the next. A comment that ends
  in ` _` also continues (measured, `CONTROL-AND-SOURCE.md` S2). A comment
  after the `_` is an error (S3).
- `:` separates statements on one line. It is a token, not a line break, so
  that `If c Then a: b` keeps its VB6 meaning.

#### 3.3.3 Tokens

One array of tokens per file, 12 bytes each:

| Field | Type | Bytes |
|---|---|---|
| `Kind` | `Integer` (an `Enum` value) | 2 |
| `Flags` | `Integer` (type character, "space before", "first on line", "continued line") | 2 |
| `Start` | `Long`, UTF-16 offset in the file | 4 |
| `Length` | `Long` | 4 |

A name's spelling is not copied. It is read from the file text when needed,
and its `NameId` is found once (section 3.6.1).

Rules from measurements, each a scanner test:

- Operator words need no space next to a bracket, a number or a name:
  `(a)Mod(2)`, `Not(a)` (E8).
- `D` is an exponent letter like `E` (S11).
- Names may be 255 characters long and may hold letters outside ASCII (S6,
  S7).
- `&H`, `&O`, the type characters `% & ! # @ $`, the `LongLong` suffix `&&`
  (spec 3.3), date literals `#...#`.
- `#` is a date literal only if the text up to the next `#` on the same line
  reads as a date; otherwise it is a `#` token (`Print #1, x`). Tested against
  VB6 with lines such as `Put #1, , #1/1/2000#`.
- Keywords are not reserved by the scanner. Every word gets the kind `Word`
  plus a keyword number; the parser decides from its position whether it is a
  keyword or a name. Required by S4 (VB6 allows `Name`, `Line`, `Error`,
  `Step` and many more as names) and spec 3.14.

#### 3.3.4 `#If` and `#Const` (pass P2)

**VB6 and the spec.** `#Const` and `#If` work on whole lines before the code
is compiled. A constant never defined is `Empty`, so `#If Undefined Then` is
False (S8). Operators work as in code, including `Not(0)`, `(1)And(1)` and
chained comparisons (E8, E12). Project-level constants come from the project.
`IS_IN_IDE` is supplied by the compiler (spec 3.14).

**Options.** Directives as statements in the parser (then code in a false
branch must parse, which VB6 does not require), or a separate pass on logical
lines before scanning the rest.

**Decided: a separate pass.** P2 finds every logical line whose first token is
`#`, scans it with the ordinary scanner, parses its expression with the
ordinary expression parser, and works it out with the ordinary constant
folder (section 3.10) over `Variant`-like constant values. So `#If` has
exactly the operators, precedence and conversions of code. (Today's compiler
has a separate `#If` evaluator whose rules differ from the binder's.)

The result is a list of live line ranges. P3 scans only those. Each dead range
is kept as one `InactiveText` token, so the IDE can grey it and positions stay
exact.

**Tests.** The `#If` tables of E8, E12 and S8 against VB6; a test that every
operator gives the same answer in `#If` and in a `Const`.

#### 3.3.5 `Asm` blocks

The spec (3.7) has `Asm` … `End Asm` holding text that is not UBE; its design
is open (section 9). A program may also have its own procedure named `Asm`
(spec 3.14).

**Decided.** In P3, a logical line consisting only of the word `Asm`, inside a
procedure, starts an assembly block if a later line of the same procedure
consists only of `End Asm`. The lines between become one `AsmText` token.
`End Asm` is not valid VB6 (`End` takes nothing after it), so a valid VB6
program that calls its own `Sub Asm` is never misread. Without a matching
`End Asm` the line is an ordinary statement. Until the owner designs
assembly, the binder reports "Asm blocks are not supported yet" at the block.
The later lowering will use LLVM inline assembly (`call void asm sideeffect
inteldialect "..."`), which LLVM supports for x86-64 in Intel syntax.

### 3.4 Parsing

#### 3.4.1 The tree

**What went wrong.** Today's parser turns `Select Case` into a chain of `If`
with `=`, `>=`, `<=`; `With` into a hidden variable; file statements into
library calls; `Enum` members into constants, all before any type is known.
VB6 converts each `Case` value to the type of the tested value
(`CONTROL-AND-SOURCE.md` C1). After the rewrite the type is gone, so this rule
could not be applied: 30 of the 68 measured `Select Case` tests differ.

**Decided.** The parser builds a tree that says only what was written. It
rewrites nothing. One tree per file, in one array of 20-byte nodes:

| Field | Type | Bytes |
|---|---|---|
| `Kind` | `Integer` (`SyntaxKind` `Enum`, about 150 kinds) | 2 |
| `Flags` | `Integer` (small facts such as "has `ByVal`") | 2 |
| `FirstToken` | `Long` | 4 |
| `LastToken` | `Long` | 4 |
| `FirstChild` | `Long`, index into the file's child list | 4 |
| `ChildCount` | `Long` | 4 |

Children are node numbers in one `Long` array per file, in order. Nodes are
made bottom-up, so a parent is always after its children; no parent links are
stored (the IDE builds them on request). Every node knows its first and last
token, so its exact source span. Comments and continuation marks are tokens
too, so tree plus tokens plus text reproduce the file exactly: the IDE can
re-case names (VB6's "pretty listing") without losing anything.

**Why not one class per node kind.** Many small objects cost an allocation and
a reference count each, and a tree of objects shared across threads makes
every read touch a count. Plain arrays of records cost nothing to share once
frozen.

#### 3.4.2 Expressions

A hand-written precedence parser with VB6's measured rules, each a test:

- `^` is left-associative. A sign after `^` takes the rest of the `^` chain:
  `2 ^ -1 ^ 2` is `2 ^ (-(1 ^ 2))` = 0.5; `2 ^ -2 * 3` is 0.75 (E7).
- Comparisons chain from left to right: `1 = 1 = 1` is `(1 = 1) = 1`, False
  (E12).
- `Not` may stand after any operator. Its operand is everything to its right
  that binds more tightly than `Not`; it stops at `And`, `Or`, `Xor`, `Eqv`,
  `Imp` (E12).
- `a(1)` is one node, `Index`. Whether it is an array element, a call or a
  default member is decided by the binder.

#### 3.4.3 Statements and blocks

Statement parsing is line-driven. Block statements (`If`, `For`, `Do`,
`Select`, `With`, `SyncLock`, procedures, `Type`, `Enum`) are matched with
their closing line. All of VB6's forms are accepted, including the gaps listed
in `compiler/Roadmap.md` (`:` after a block header, `If c Then 100`,
`If c Then Else x = 5`, named arguments, `Static Function` and so on).

#### 3.4.4 Errors in the source

The parser never stops. Nesting deeper than the limits of section 2.10 rule 5
is a diagnostic, never a stack overflow. On an error it records a diagnostic,
makes an `Error`
node that covers the rest of the logical line, and goes on with the next line.
A missing `End If` is reported at the `If`, and the block is closed at the end
of the procedure. One wrong line gives one message. The binder treats an
`Error` node as "type unknown" and reports nothing further about it, so there
are no cascades. This serves the IDE and gives a batch build all its syntax
errors at once.

**Tests.** For each grammar rule, a broken form with the expected code and
position. A fuzz test (section 6.5) feeds cut, shuffled and random lines and
checks that every run ends with diagnostics and no crash.

### 3.5 Modules

A module is a symbol with its kind (`.bas`, `.cls`, `.frm`, `.ctl`), its file,
its options (`Option Base`, `Option Compare`, `Option Private Module`,
`DefType` letters) and its member list. A class's members are its fields,
methods and properties, with an interface table for `Implements`. The
standard library is compiled as the ordinary modules of its project, added to
every program (section 2.11).

### 3.6 Names, symbols and scopes

#### 3.6.1 Names

All names are case-insensitive. Each file interns its own names in P3 into a
file-local table, so no thread shares a table while files are scanned. P6
merges the file tables in project order into one `NameTable`. The `NameId`s
are therefore the same in every build.

Case folding of names follows VB6. For ASCII it is plain. For letters outside
ASCII (VB6 allows them, S6, S7) the exact rule VB6 uses is to be measured
(section 10). The folding table is ordinary data in shared source, not a
locale call, so the result does not depend on the machine.

#### 3.6.2 Symbols

One symbol table for the build, an array of 48-byte records:

| Field | Type | Meaning |
|---|---|---|
| `Kind` | `Integer` | `Module`, `Class`, `Form`, `Procedure`, `Property`, `Variable`, `Parameter`, `Constant`, `EnumType`, `EnumMember`, `RecordType`, `Field`, `Declare`, `Event`, `Label`, `Library` |
| `Flags` | `Integer` | `Public`, `Private`, `Friend`, `Static`, `WithEvents`, `ByVal`, `Optional`, `ParamArray`, `Intrinsic` … |
| `Name` | `Long` | `NameId` |
| `Type` | `Long` | `TypeId` |
| `Owner` | `Long` | the enclosing module, type or procedure |
| `File`, `Node` | `Long`, `Long` | where it is declared |
| `Detail` | `Long` | index into a kind-specific table (signature, constant value, field offset …) |
| `NextInScope` | `Long` | next symbol of the same scope, in declaration order |
| (spare) | 12 bytes | |

**Locals are collected in P5.** In VB6 a local exists from the start of its
procedure, and `Dim` does nothing when it is passed (S1). So `Dim`, `Static`
and a declaring `ReDim` are declarations, collected per procedure like
module-level ones. The type table is then complete before P7, and a use
before the `Dim` line can be refused by position (S1).

#### 3.6.3 Scopes and lookup

VB6 looks a name up in the procedure, the module, the public names of the
other modules, then referenced libraries. Two public names of the same
spelling in two modules are "Ambiguous name detected" when used unqualified.
A module name used as a qualifier loses to a member of the same name (S14).
Spec 3.14: a program's own declaration wins over everything the language or
the library supplies.

Lookup goes through these levels; the first that has the name wins:

1. The procedure (parameters, locals, labels, the function's own name).
2. The module.
3. The project (public members of all its modules, then module names).
4. The standard library (its public members).
5. Names the compiler supplies (`IS_IN_IDE`, the intrinsic type names where
   used as names).

Level 3 before 4 makes spec 3.14 work: `CallNew`, `SyncLock`, `LongLong` and
library procedure names are found in levels 4 and 5 only if the program has
not declared them. Each level is a hash index from `NameId` to the first
symbol of that name in that scope, built once in P6 and frozen. A lookup is at
most five hash probes.

### 3.7 Types

**What went wrong.** Today a type is the keyword token that spelled it, plus a
symbol, plus a rank. There is no type table, so "the type of this value"
cannot be compared or stored as one number.

**Decided.** One `TypeTable` per build. A type is a `TypeId` (`Long`). Every
type is interned, so two values have the same type exactly when their
`TypeId`s are equal. Record of 24 bytes:

| Field | Meaning |
|---|---|
| `Kind` (`Integer`) | `Boolean`, `Byte`, `Integer`, `Long`, `LongLong`, `LongPtr`, `Single`, `Double`, `Currency`, `Decimal`, `Date`, `String`, `FixedString`, `Variant`, `Object`, `Class`, `Interface`, `Record`, `RecordLink` (section 4.6.6, if the owner accepts it), `Enum`, `Array`, `Error` (unknown, after a reported error) |
| `Element` (`Long`) | element type of an array; length of a `String * n` |
| `Rank` (`Integer`) | dimensions of an array; 0 = not fixed (dynamic) |
| `Symbol` (`Long`) | the declaring symbol of a `Class`, `Record`, `Enum`, `Interface` |
| `Size`, `Align` (`Long`, `Integer`) | from the target description, `ValueLayouts`, which follows section 4 |

The first ids are fixed (1 `Boolean` … 13 `Variant`, and so on). The bounds
of a fixed array are not part of its type, as in VB6; they belong to the
variable. All types a program can name are made in P5 and P6 from
declarations, locals included. Expressions make no new types. So the table is
complete and frozen before P7.

Record layout is done in P6 in dependency order (section 4.6.2); a cycle is
found by a depth-first walk. Until the owner decides the design of
self-referencing types (section 9), P6 refuses a record that contains itself
with the message "self-referencing types are not supported yet".

### 3.8 The kind of whole-number arithmetic (spec 3.11)

`i + i` with two `Integer`s is worked out in 64 bits, but VB6's kind of the
result is `Integer`, and `Hex(i - 2)` must show `FFFF` (E9). The bound tree
gives such an operation the kind `Integer` with the flag `Wide64`: the value
is held in 64 bits. When it is used:

- given to a variable or parameter of a declared type: converted with a range
  check (error 6 when it does not fit);
- given to a `Variant`, or to a procedure such as `Hex` whose answer depends
  on the kind: VB6's kind if the value fits, otherwise the next wider kind
  that holds it (`Byte`, `Integer`, `Long`, `LongLong`). This is one library
  routine, `NarrowestKind(value, nominal)`, inlined as a short chain of
  compares, emitted only where the kind is used.

The lowering uses the narrowest width that gives the same answer (spec 3.11
allows it). A single `Long` operation whose result goes straight into a
`Long` uses the 32-bit overflow intrinsic: if the 32-bit add overflows, the
64-bit answer does not fit a `Long` either, so both fail together with error
6. Chains such as `L = I * 1000 + J` stay in 64 bits with
`llvm.sadd/ssub/smul.with.overflow.i64` and one range check at the store. The
values themselves are in section 4.2.

**Tests.** The E9 and E11 tables of `NUMBERS.md` and `EXPRESSIONS.md`, built
by VB6 and UBE, with UBE's expected values changed only where spec 3.10 and
3.11 say so.

### 3.9 One rule table for conversions and result kinds

**The problem.** Today the rule "what kind does `a + b` have, and how are `a`
and `b` converted" lives in at least five places (binder, constant folder,
`#If` evaluator, two emitters), and the copies disagree: the binder reads text
beside a number as a `Double`, the `#If` evaluator refuses the same mix.

**Decided.** One module, `OperatorRules`, answers for each operator and pair
of value kinds:

```vb
Public Type OperatorRule
    ResultKind As ValueKind      ' VB6's kind of the result
    OperandKind As ValueKind     ' the kind both operands are converted to
    Method As OperationMethod    ' IntegerChecked64, DoubleIEEE, TextJoin,
                                 ' TextCompare, CurrencyScaled, DecimalExact,
                                 ' VariantDynamic, ...
    WidensOnOverflow As Boolean  ' spec 3.10 / 3.11
End Type

Public Function RuleFor(ByVal Op As OperatorCode, ByVal Left As ValueKind, _
                        ByVal Right As ValueKind, _
                        ByVal Compare As CompareMode) As OperatorRule
```

`ConversionRule(From, To)` does the same for conversions: whether it is
allowed, whether it can fail, which errors (6, 13, 94) it can raise.

`Compare` is the module's `Option Compare` (`Binary` or `Text`). It changes
`=`, `<`, `>`, `<>`, `<=`, `>=` and `Like` on text. The binder passes the
mode of the module being bound. A run-time `Variant` comparison, and the
library's `Like`, `InStr`, `StrComp` and `Replace` when called without an
explicit compare argument, receive the calling module's mode as a hidden
argument from the compiler, as VB6 compiles it into each call.

The file is `std-lib\src\portable\OperatorRules.bas`. It is written within the
shared-source profile (section 2.9): it is only `Enum`s, records and
`Select Case`. It is listed in the library project, in `compiler\Compiler.UBE`
and in `bootstrap\UBE-Bootstrap.vbp`. One file, read by:

1. the binder (P7), on static kinds, to type every operator and insert every
   conversion as an explicit node;
2. the constant folder (section 3.10), in declarations, statements and `#If`;
3. the run-time `Variant` operations in the library, on the kinds the
   `Variant`s hold at run time.

The compiler draft wanted the compiler to call the library's run-time
routines directly, so that build time and run time share one copy. That is
not possible for the seed: the seed is built by VB6 from shared source and
the VB6 host, and the library is UBE source that VB6 cannot build. So only
the *kinds* are one file. The *values* have two implementations: the
compiler's exact routines in shared source (on `Whole`, and on IEEE bits
through `SoftFloat`), and the library's run-time routines (on `LongLong` and
the machine's SSE2 arithmetic).

**The agreement test** keeps them equal. A generated test program covers every
operator, every pair of kinds, and a set of edge values (0, -1, the limits of
each kind, NaN and infinities where they can arise, ties at .5). For each
case it compares three answers, value and error number: the compiler's folded
constant, the inline form the code generator emits, and the library routine.
"A value worked out when the program is built must be the same as the value
worked out when the program runs" (`LANGUAGE-SURFACE.md`).

**Floating point is folded in software (decided, from a measurement).** VB6
native code works in the x87 unit with 64-bit precision and rounds each
result twice, first to 64 bits, then to 53. Measured on 600,000 random pairs
against SSE2 (RB1): 1.8 to 2.8 results in 10,000 differ by one unit in the
last place (add 53, subtract 53, multiply 75, divide 83 of 300,000
normal-range pairs). The process starts with precision control at 64 bits
(`_controlfp(0, 0)` = `&HC001F`), and forcing 53 bits changed nothing. The
generation-1 against generation-2 check would not catch this, because the
compiler's own source folds few floating-point constants; but wrong values
would reach user programs built by the seed. VB6 also stops with error 6 or
11 on a floating overflow or division by zero, which shared source cannot
catch (`Const X As Double = 1E308 * 10` would end the seed).

So the compiler never uses the host's floating-point unit. A shared module,
`SoftFloat`, works on IEEE `Single` and `Double` values held as bits in a
`Whole`, from integer mantissas and exponents: add, subtract, multiply,
divide, compare, round to even, conversions to and from whole numbers, with
VB6's error 6 and 11 reported as results, not raised. `Currency` folding uses
`Whole` (128-bit products through 64-bit halves). Decimal text to binary
(literals) and binary to decimal text (for messages and `CStr` of constants)
are exact multi-precision routines on `Long` arrays with 15-bit limbs, so no
intermediate result leaves the `Long` range. Both builds run this same code,
so they give the same bits; the agreement test compares those bits with the
library's SSE2 results at run time. This is a required step before the
constant gate of S2 (section 8).

### 3.10 Constant folding and build-time errors

**VB6** (`EXPRESSIONS.md`, summary table): VB6 refuses a wrong constant value
only in a `Const`, an `Optional` default and an `Enum` value. In every other
statement the same expression is built, and the error comes when the
statement runs (`i = 40000` is error 6 at run time; `5 \ 0` is error 11 at run
time).

**Decided.** The folder works on `ConstantValue` records (a kind, a `Whole`, the
IEEE bits of a floating value in a `Whole`, or a `String`), with the routines of section 3.9.

- **In a declaration** (`Const`, `Optional` default, `Enum` member, `#Const`,
  `#If`): a failed operation is a build error with VB6's message: "Overflow",
  "Division by zero", "Type mismatch", "Invalid procedure call or argument".
  Spec 3.10 applies: an overflowing whole-number result widens; the declared
  type still sets the limit (`Const K As Integer = 30000 + 30000` is
  refused).
- **In a statement**: an operation that fails at build time is not folded.
  The lowering turns it into "raise error n" for that statement. The compiler
  adds a warning ("This statement always fails with error 6 (Overflow)"). A
  warning does not change the program; VB6 gives none, and it can be switched
  off.
- **Text and regional settings.** Text-to-number and number-to-text depend on
  the regional settings (E10, N1). In declarations VB6 converts at build time
  (whether with the building machine's settings is to be measured, section
  10); the folder does the same with the settings read once per build through
  `HostText.RegionalSettings`, so every thread uses the same ones. In
  statements such conversions are never folded: the program converts when it
  runs, on the machine where it runs.
- **Number literals** are scanned by the compiler's own exact routine: whole
  numbers into `Whole`, decimals through the multi-precision routine of 3.9.
  VB6 does not always give the nearest `Double` for a decimal literal
  (`lang-doc/conversion-table.md`). Whether UBE reproduces VB6's exact result
  or gives the nearest `Double` is an owner question (section 9, Q15); the
  recommendation is VB6's result, once probes have pinned down its rule.

**Tests.** Every row of the `EXPRESSIONS.md` summary table in all four places
(`Const`, `Optional`, `Enum`, statement), with VB6's results as expected
values except where spec 3.10 and 3.11 change them; every `Const` row of E10.

### 3.11 The bound tree (pass P7)

The bound tree is the syntax tree's meaning:

- every name points to a symbol;
- every value has a `TypeId`;
- every implicit conversion is an explicit `Convert` node with its
  `ConversionRule`;
- `a(1)` is resolved to `ArrayElement`, `Call`, `PropertyGet` or
  `DefaultMemberCall`;
- `Select Case`, `With`, `For`, `For Each`, file statements, `Print #`, `Mid`
  assignment, `Open` and the rest keep their own node kinds, now typed.

One bound tree per procedure (plus one per module for module-level work), in
an array of 32-byte records:

| Field | Bytes | Meaning |
|---|---|---|
| `Kind` | 2 | `BoundKind` `Enum` |
| `Flags` | 2 | `Wide64`, `IsConstant`, `MayFail`, `IsLValue` … |
| `Type` | 4 | `TypeId` |
| `Syntax` | 4 | the syntax node (for positions) |
| `A`, `B`, `C` | 12 | operands, symbol, or index into the child list |
| `Constant` | 4 | index into the procedure's constant pool, or 0 |
| `Rule` | 4 | operator or conversion rule, or intrinsic number |

Binding one procedure needs only the frozen tables and its own syntax, so
procedures are bound in parallel. VB6 has no type inference across
procedures, so this is always possible.

P7 also records, per procedure, its **local facts** for P7b: the procedures it
calls (direct, interface, late by member number), whether it contains
`Err.Raise` or `Error n`, whether it calls anything at all, its frame size,
whether it uses `CallNew` or `AddressOf`, and for each `ByVal` `String` or
object parameter whether the body assigns it, passes it `ByRef`, or takes its
`StrPtr` or `VarPtr`.

**`Select Case`**, the case that was impossible today: a `SelectCase` node
holds the tested value and its type T. Each `Case` item is a `CaseValue`,
`CaseRange` or `CaseIs` node whose value has a `Convert` node to T when T is
not `Variant` (C1, rule 1), or no conversion when T is `Variant` (rule 2). The
lowering then needs no type knowledge of its own.

The bound tree is also what the IDE asks: the type of the value under the
cursor, where a name is declared, the members after `.`.

### 3.12 Whole-program facts (pass P7b)

A sequential pass over the local facts of every procedure. It decides:

1. **Reachability.** Starting from `Main`, follow direct calls; for an
   interface call, every class that implements the interface; for a class
   that can be created (`New` reachable), its `Class_Initialize`,
   `Class_Terminate`, event handlers and, if any late call is reachable, all
   its public members (the class's `Invoke` routine can reach them by name).
   Procedures named by `AddressOf` and `CallNew` are roots too.
2. **The thread mode** (section 4.1.3): many-thread mode if any reachable
   procedure uses `CallNew` or `AddressOf`; otherwise single-thread mode.
3. **Which procedures can fail** (section 3.14.1).
4. **Borrowed parameters**: for each `ByVal` `String` or object parameter,
   whether callers may pass their own local or temporary without a copy or a
   count (sections 4.3.3 and 4.7.4).
5. **Late-bound member numbers**: every public member name of every class
   gets a program-wide number, in `NameId` order (section 4.7.6).

The class graph and the list of cycle-capable classes (section 4.7.10), and
the numbers of polymorphic interfaces, depend only on declarations and are
made in P6.

Unreachable procedures are still bound and lowered (they may hold errors the
programmer must see), and still emitted, so that a module's LLVM text does not
depend on which program uses it (this keeps the object cache of section
3.16.2 useful). The linker drops them (`/opt:ref` with one section per
function).

### 3.13 The lowered form (pass P8)

**Options.** Bound tree straight to LLVM text: fewer parts, but the emitter
then works out, while writing text, the order of work, the temporaries alive
at each failure point, where each failure goes, where `Resume Next`
continues, and the cleanup on every exit. Today's compiler did this and ended
with a 650-line failure dispatcher and checks spread over ten emitter modules.
Or a control-flow form in between, where VB6's meaning is turned into plain
steps once, in one pass, and LLVM text becomes a mechanical translation.

**Decided: the control-flow form.** The lowered form of one procedure is:

- a list of temporaries and locals (`TypeId`, kind, "needs cleanup");
- a list of blocks; each block is a list of instructions and ends with one
  jump, branch or return;
- a statement table: for each source statement, its span, its first block,
  its "next statement" block (for `Resume Next` and silent errors), and its
  line for the debug line table.

Instruction record, 32 bytes:

| Field | Bytes | Meaning |
|---|---|---|
| `Op` | 2 | `LowOp` `Enum`: `Load`, `Store`, `AddChecked64`, `Convert`, `CallUbe`, `CallForeign`, `StringCopy`, `ObjectAddRef`, `ObjectRelease`, `ArrayLock`, `ArrayUnlock`, `Poll`, `Raise`, … |
| `Flags` | 2 | |
| `Type` | 4 | `TypeId` of the result |
| `Result` | 4 | temporary number, or 0 |
| `A`, `B`, `C` | 12 | operands (temporaries, constants, symbols) |
| `FailBlock` | 4 | where to go if it fails; 0 if it cannot fail |
| `Statement` | 4 | statement number (gives the source position) |

It is not SSA. Locals and temporaries are memory slots; LLVM's `mem2reg` turns
them into registers. This keeps the lowering simple and costs nothing at run
time at level 2.

What happens in the lowering, and only there:

- the order of evaluation (section 3.14.5);
- silent errors: every instruction that can fail gets its `FailBlock`
  (section 3.14);
- `Select Case`: tested value once, items left to right, stop at the first
  match, a failed item counts as not matching (C1, spec 3.4);
- `For`: end, step, start, then the counter (spec 3.13); a failed `For` line
  skips the loop;
- `For Each` over an array locks it for the loop and unlocks it on every exit
  (C2, section 4.5.6); `With` on an array element, and a call that receives
  an element `ByRef`, lock it likewise;
- `With`: the object or record is worked out once and held for the block;
- `Exit For`, `Exit Do`, `Exit Loop` (to after the outermost loop of the
  procedure, spec 3.12), `GoTo`, `GoSub`/`Return` (section 4.8.4),
  `On … GoTo`;
- `On Error`, `Resume`, `Resume Next`, `Resume label`, `Erl` (the last
  numbered line passed is kept in a frame slot only in procedures that have
  numbered lines);
- `SyncLock` enter and leave, on every exit (section 4.9.5);
- in many-thread mode, a poll at every backward jump: loop back-edges, and
  also `GoTo`, `Resume`, `GoSub`/`Return` and `On … GoTo` that jump backwards
  (section 4.9.4);
- locals over 64 KiB moved to the heap, and procedures whose frame is over 4
  KiB marked `noinline` (section 4.8.3);
- cleanup (section 3.14.4).

Then two small passes on the lowered form: removing blocks that cannot be
reached, and removing failure edges of instructions proven not to fail (a
`Long` add of two constants that fit). Everything else is left to LLVM.

The lowered form can be printed (`/dump:lowered`), which gives tests a
readable view of the order of work and the failure paths.

### 3.14 Silent errors, calls and order of work in generated code

Spec 3.4, in short: a failure abandons the rest of its statement (nothing
more is worked out, nothing is stored, no later call is made); execution
continues with the next statement, or at the `On Error GoTo` label if one is
active; a failed condition is False; a failed `While`/`Until` ends its loop; a
block whose opening line fails is skipped; `Err.Raise` records the error and
goes to the nearest active handler (rule 4, decided by the owner on
2026-12-05: an enabled `On Error GoTo` handler that is not running receives
it; an `On Error Resume Next` written in the procedure continues with the next
statement; otherwise the procedure is left at once and the caller's statement
fails); a failure inside a running handler abandons the statement and the
handler goes on.

Errors are not rare in UBE: they are the normal way to learn that `CLng(s)`
did not work. So the failure path must be cheap, not only the success path.

#### 3.14.1 Which procedures can fail

Spec 3.4: a procedure fails only by `Err.Raise` (or `Error n`) in its own body
when no handler of its own takes the error (rule 4), or when the call itself
cannot be made (error 28). A failing statement inside it does not make it fail
(rule 5).

So a procedure **can fail** if its body contains `Err.Raise` or `Error n`
outside the reach of a handler (the lowering knows the `On Error` state at
each statement where the flow shows it; where it cannot, it assumes the
procedure can fail), or if it needs a stack check (it calls another
procedure, or its frame is over 4 KiB; section 4.8.3). P7 records this, P7b
publishes it, P8 uses it for the callers. A leaf procedure without
`Err.Raise` cannot fail: it returns a plain result and its callers test
nothing.

#### 3.14.2 The calling convention

**Options.**

1. Zero-cost exceptions (Windows SEH or C++-style unwinding). Nothing on the
   success path, but a failure costs thousands of cycles, every statement
   needs a landing pad, LLVM's Windows funclet model is complex, and
   unwinding must never pass through Windows frames (`AddressOf` callbacks).
   Too costly where failures are ordinary.
2. A flag in the thread context, tested after every call: a memory load and a
   test after each call.
3. A status bit returned in a register.

**Decided: 3.**

- Every UBE procedure takes the thread context as a hidden first parameter
  (`RCX` on Windows x64; section 4.1.2), then `Me` for methods, then its
  parameters in order. `ByRef` parameters are pointers; `ByVal` parameters
  are values (records are never `ByVal` in VB6).
- A procedure that can fail returns an LLVM pair `{ T, i1 }`; a `Sub` that
  can fail returns `i1`. The `i1` is the **failed** bit: 1 means the call
  failed. Measured (L1): `{ i32, i1 }` comes back in `EAX` and `DL`,
  `{ double, i1 }` in `XMM0` and `AL`; the caller tests `DL` and branches. A
  `String` or object result is a pointer and fits. Larger results (`Variant`,
  records) go through a hidden result pointer, with the failed bit in `AL`.
- A procedure that cannot fail returns its result alone.
- The x64 Windows convention (System V on Linux and macOS) is used
  underneath, so `Declare` calls and `AddressOf` callbacks need no change of
  convention, only of the context parameter.
- `Declare`d functions cannot fail in the UBE sense; `Err.LastDllError` is
  saved after each call.
- A procedure passed with `AddressOf`, or called from outside UBE, gets an
  entry stub with the plain convention (section 5.1 gives its full duties).
  It fetches the context from the OS thread-local slot (making one for a
  thread UBE did not start), switches the thread from "in native code" to
  "running", calls the procedure, drops the failed bit, switches back, and
  returns 0 to the foreign code where the procedure failed
  (`lang-doc/foreign-abi.md`). The error stays in `Err`.

`Err.Raise` (and `Error n`) lowers to: call the library to record the error
in `Err` and set the `WasError` flag (after checking `n`, below); then go to
the procedure's error dispatch, which looks at the frame's `ErrorMode`
(section 3.14.3):

- `Handler` (an `On Error GoTo` is enabled and its handler is not running):
  jump to the handler, as a failed statement does. The flag is reset when the
  handler takes the error (spec 3.4).
- `ResumeNext` (an `On Error Resume Next` written in this procedure is in
  effect): continue with the next statement. `Err` and the flag stay set.
- `None` (no `On Error` statement has run, so only the silent default of rule
  2 applies) or `HandlerRunning` (a running handler is not active): run the
  procedure's cleanup and return with the failed bit set. The return value is
  left undefined; the caller never reads it ("returns nothing"). This is how a
  handler passes an error on after cleaning up, as in VB6.

Where the lowering knows the mode at the `Err.Raise` statement, it branches
straight to the right place.

#### 3.14.3 Where a failure goes inside a procedure

Every instruction that can fail (a call of a procedure that can fail, a
run-time check such as overflow or bounds, a conversion, a runtime routine
that returns failure) has a `FailBlock`:

```
  %r = call { i32, i1 } @Module.F(ptr %ctx, i32 %a)
  %failed = extractvalue { i32, i1 } %r, 1
  br i1 %failed, label %statement.17.failed, label %continue, !prof !cold
```

That block:

1. releases the statement's temporaries that are alive at that point
   (section 3.14.4; a separate entry per point where they differ);
2. goes to the statement's failure destination:
   - for a condition (`If`, `ElseIf`, `While`, `Until`, a `Case` item): where
     a False condition goes (rule 3);
   - for a block opening line (`For`, `For Each`, `Select Case` value,
     `SyncLock`, and `With` if the owner confirms it, section 9 Q14): the
     statement after the block;
   - for a failing `Next` (the counter's increment overflows): after the
     loop, the same as a failed `Until` (to be confirmed against VB6, section
     10);
   - for any other statement: the next statement;
   - **but** if the procedure contains `On Error GoTo`, first to the
     procedure's dispatch block, which reads the frame's `ErrorMode` slot
     (`None`, `ResumeNext`, `Handler`, `HandlerRunning`). `None` or
     `ResumeNext`: continue as above. `HandlerRunning`: the handler goes on
     with its next statement (spec 3.4). `Handler`: store the statement number
     in the frame (for `Resume`), set the mode to `HandlerRunning`, reset the
     `WasError` flag (spec 3.4), and jump to the label. Where the lowering can
     see the mode at a statement by following the flow, it branches directly
     and skips the dispatch block.

A procedure without `On Error GoTo` has no dispatch block: a failure is a
direct branch. The same dispatch serves `Err.Raise` (section 3.14.2), with
the one difference that `None` and `HandlerRunning` leave the procedure
instead of continuing. `Resume` and `Resume Next` are a `switch` on the stored
statement number; only statements that can fail are cases. Nothing is stored
after a failure: the store is the last step of a statement, after every
check. Failure blocks are marked cold (LLVM branch weights).

The rest of the error machinery:

- `On Error` clears `Err` and the `WasError` flag (spec 3.4) and sets the
  frame's `ErrorMode`: `On Error GoTo label` gives `Handler`, `On Error Resume
  Next` gives `ResumeNext`, `On Error GoTo 0` gives `None`.
- `Resume`, `Resume Next`, `Resume label` clear `Err`, end the handler and
  jump through the `switch`. Where `Resume Next` continues after an error in
  an `If` condition handled by `On Error GoTo` is VB6 behaviour still to be
  measured (section 10).
- `WasError`: load the flag and clear it, two instructions.
- `Erl`: when a procedure has line numbers, each failure block stores the line
  number of its statement.
- `Err.Raise n` checks `n` as VB6 does (`RUNTIME-ERRORS-FILES.md` section 7:
  error 5 for 0 and for 65536 to 2147483647, error 6 outside a `Long`).
- A run-time error raised by a check stores only the number (and `Erl`): no
  allocation. `Err.Description` produces VB6's text for the number when it is
  read and no description was set. So recording an error never needs memory
  (`lang-doc/managed-memory.md`).

Special places:

| Where the failure happens | What happens |
|---|---|
| `Class_Initialize` | `New` fails; the object is freed without `Class_Terminate` (measured, V7) |
| `Class_Terminate` | recorded in `Err` as 40040; the releasing statement continues (section 4.7.8; owner question Q4) |
| An event handler | the `RaiseEvent` statement fails; later handlers are not called. VB6 ends the process here (RF13); this is a UBE choice (owner question Q4) |
| A `Property Get` in an expression | the statement fails |
| An `AddressOf` callback | the entry stub drops the failure; the foreign code sees 0 |
| A worker's entry procedure | `lang-doc/threading.md`, "When a worker fails" |

Cost on success: one test and a branch not taken after each call of a
procedure that can fail and after each check VB6 also makes. No tables, no
unwinding, no work at procedure entry. LLVM removes more tests after inlining.

#### 3.14.4 Cleanup

Temporaries that own something (a `String`, an object reference, a `Variant`,
an array, an array lock, a `With` reference, a `SyncLock`) are released on
every path out of their statement: success, failure, `Exit`, `GoTo`,
`Resume`. The cleanup pass walks the lowered form once, knows for each
instruction which temporaries are alive, and adds the releases on each edge.
Each procedure has one cleanup block for its locals, used by every return
path (including `Err.Raise`): it frees managed locals in reverse order of
declaration (measured, V6), releases array locks and `SyncLock`s still held,
and returns. This gives VB6's timing for `Class_Terminate` (section 4.7.4).

Cleanup must never fail. Unlocking an array, leaving a `SyncLock`, releasing
a reference and destroying an object are runtime-core procedures without a
stack check (section 4.8.3), so error 28 can never leave an array locked or a
lock held. The part of the stack margin they may use is reserved.

#### 3.14.5 Order of evaluation (spec 3.13)

The lowering visits operands strictly left to right and puts each into a
temporary once. Converting an operand is part of working it out (E6: `t +
F(1)` with `t = "abc"` fails before `F` is called); this reading of spec 3.13
is recorded for the spec (section 9, Q16). The exceptions, each one place in
the lowering:

- `For`: end, step, start, then the counter.
- A method or property call on an object: the arguments first; then the
  object is read and checked for `Nothing` (error 91). An object held in a
  variable is read after the arguments (E4, E5).
- `Select Case`: the tested value once; `Case` lines after a match are not
  worked out; within a line, items left to right, both ends of a `To` range,
  lower first (C1).

An assignment works out the place (indexes, the object) first, then the
value, then checks the place again and stores (E14). For an array element the
index is checked against the array *as it is then*, which gives VB6's
measured `A(1) = G()` result, where `G` does `ReDim A(5)`: the new array gets
the value (V3). Because the order is fixed in the lowered form, nothing later
may move a call or a store across another; LLVM never reorders calls with
side effects or stores others can see.

**Operand temporaries own their value.** An operand that is a `String`,
object, `Variant` or array is read into a temporary that owns it (a copy, or
a count up), unless the lowering proves that no user code runs between the
read and the operand's last use (no call, no property, no default member, no
release that could run a `Class_Terminate`). Without this rule, `s & F(s)`
where `F` assigns its `ByRef` parameter, or `g & F()` where `F` assigns the
global `g`, would use a freed block (RS3). In the same way, a method called on
an object read from a global, a field, an array element or a `ByRef`
parameter holds a count on that object for the call: VB6 keeps the object
alive until the statement ends when the method does `Set G = Nothing` (RS3).
A method called on `Me`, a local or a temporary needs no extra count.

**Tests.** The probes of `ORDER-AND-CALLS.md` (E3, E4, E5, E14) and
`CONTROL-AND-SOURCE.md` C1 with tracing functions. One probe per silent-error
rule (failed assignment, condition, `Until`, `For` line, `Select` value,
failure inside a handler, `Err.Raise` in a callee, `Err.Raise` with the
procedure's own enabled handler, with `On Error Resume Next`, with no `On
Error` and inside a running handler, the same for `Error n`, `WasError` reset
rules), the operand-ownership cases above,
`Resume`, `Erl`, and the special places above, at levels 0 and 2 with
identical expected output.

### 3.15 Calls into the runtime, and `Intrinsic`

Generated code calls the standard library like any UBE procedure, plus a list
of **runtime entry points** the compiler needs by role: string copy and free,
object count up and down, `Variant` copy and clear, array create and lock,
the bounds-failure path, recording an error in `Err`, thread start for
`CallNew`, `SyncLock` enter and leave, the poll slow path, and so on. They are
ordinary UBE procedures in one library module, `CompilerSupport`. P6 finds
each by name and checks its signature; a missing or wrong one is a clear
diagnostic ("the standard library lacks CompilerSupport.StringCopy"), not a
crash and not an LLVM error.

`Intrinsic` procedures (spec 3.3) are bound in P7 to an `IntrinsicId` from one
table in the compiler; the lowering emits their LLVM form directly. The
intrinsics the library needs (section 5.1): load and store of a given width
at an address, atomic exchange, compare-and-exchange of 8 and 16 bytes,
fetch-and-add, fences, `pause`, the stack pointer, a call through an address,
and reading the thread context.

### 3.16 LLVM emission

#### 3.16.1 LLVM text, run out of process

**Options.**

1. LLVM's C interface in process (`LLVM-C.dll`, 70 MB, is installed). No text
   to parse, but hundreds of foreign declarations to keep in step with each
   LLVM version; any LLVM fault kills the compiler, against the never-crash
   rule; and the IDE process would load all of LLVM.
2. Bitcode written directly. A complex binary format that changes between
   versions.
3. LLVM text, compiled by `clang.exe`. Text is easy to read, diff and test. A
   crash of Clang is a failed child process, reported as a controlled error
   with Clang's message. Many Clang processes run in parallel, in the seed too
   (they are processes, not threads).

**Decided: 3.** Cost: Clang must parse the text. Measured (L4): 30 MB of LLVM
text (today's compiler's own build) takes 3.7 s at level 0 in one Clang
process, almost all of it code generation, not parsing.

All text is written by one module, `LlvmText`, so a new LLVM version changes
one module. The below-UBE pieces are written by `StartCode` (section 2.11).

#### 3.16.2 One LLVM module per source module, and the object cache

Each UBE source module, library modules included, becomes one `.ll` file and
one object file. Reasons:

- Clang runs on all modules at once, one process each. The back end is the
  most expensive part of a build (M2, M3: two thirds of the time), so this is
  where parallel work pays most.
- Debug information is per compile unit: one source file, one unit.
- Numbering inside the text (`%5`, `!12`) is local to one module and written
  by one thread, so it is the same in every build.
- An unchanged module gives the same `.ll` text. The build keeps a cache of
  object files keyed by a hash of the `.ll` text, the Clang arguments and the
  Clang version. A cached object is used only when all three match, so the
  cache can make a build faster, never different. The library, which seldom
  changes, is compiled once per thread mode (the text differs between modes,
  so the key differs).

The cache lives in the build folder (section 3.16.5). It is never required.
The chain and the self-build time measurement run without it (`/nocache`), so
that the comparison of generations and the reported time are honest.

Procedures within a module are emitted in declaration order. Calls to other
modules use `declare` lines written from the frozen symbol table.

`ube-start.ll` is always compiled to a plain object, never to LTO bitcode, and
its functions carry the `"no-builtins"` attribute, so that LLVM never turns
the copy loop inside `memcpy` back into a call to `memcpy`.

#### 3.16.3 Optimisation across modules

At level 2, inlining the library's small routines (`Len`, `Mid$`, `Asc`) into
the program is a large part of rivalling VB6. Separate objects prevent that.
So at levels 2 and s the modules are compiled to ThinLTO bitcode
(`clang -flto=thin`) and lld-link optimises across them in parallel
(`/opt:lldltojobs=N`). Measured (L5): lld-link 23.1.3 links such objects into
a working Windows executable with a PDB. At level 0 there is no LTO: plain
objects, the fastest build, the best debugging.

#### 3.16.4 Optimisation levels

| VB6 project option | UBE `Optimization` | Clang |
|---|---|---|
| No Optimization | `0` | `-O0`, no LTO |
| Optimize for Fast Code | `2` (the default for a release build, and the chain's level) | `-O2 -flto=thin` |
| Optimize for Small Code | `s` | `-Os -flto=thin` |
| Favor Pentium Pro; Create Symbolic Debug Info | — / always | the target is x86-64; debug information is always made |

VB6's "Advanced Optimizations" (remove array bounds checks, remove integer
overflow checks, remove floating-point error checks, assume no aliasing,
allow unrounded floating-point operations) change what a program does. They
are a question for the owner (section 9, Q1). Until it is answered, the
compiler reads them from a project, warns that they are not supported, and
keeps every check. The warning says what that means: a program that relies
on whole numbers wrapping around (hashes, CRCs) now gets error 6 where it
wrapped before, and those statements do nothing.

#### 3.16.5 Linking, tools and the build folder

The compiler calls `lld-link.exe` itself, not through Clang's driver, so
every argument is explicit:

```
lld-link <objects> <import libraries> /entry:UbeStart /subsystem:console|windows
         /nodefaultlib /stack:8388608 /debug /pdb:out.pdb
         /pdbaltpath:<name>.pdb /pdbsourcepath:<fixed placeholder> /Brepro /opt:ref
         [/opt:lldlto=2 /opt:lldltojobs=all]  /out:out.exe
```

Clang and lld-link both run with the build folder as their working folder,
and every path on their command lines is relative to it, with fixed names
(`out.exe`, `out.pdb`, `<module>.ll`, `<module>.obj`). The reason is
measured (RB3): Clang writes its working folder, its own path and its full
command line into the CodeView build information, and lld-link writes its
command line into the PDB, so an absolute path or a different
`/opt:lldltojobs` value changes the bytes. Clang always gets
`-fdebug-compilation-dir=.`; lld-link always gets `/opt:lldltojobs=all`
(accepted and run, RB3), never a number that depends on the machine. With
these, two builds in two differently named folders are identical (RB3). The
PDB name written into the `.exe` is set with `/pdbaltpath:<name>.pdb`, where
`<name>` is the file name `/out` asks for (a file name only, never a folder,
so it is the same in every build). After the link, `out.exe` and `out.pdb`
are copied to `<name>.exe` and `<name>.pdb` in the output folder.

- `/nodefaultlib`: no C runtime. The runtime supplies what LLVM itself may
  call: `memcpy`, `memmove`, `memset`, `memcmp`, `__chkstk` (frames over 4
  KiB) and the symbol `_fltused` (measured, L2: lld-link refuses a program
  with floating point and without it). All are in `ube-start.ll`.
- `/stack:8388608`: an 8 MiB reservation for the main thread (section 4.8.3).
- Import libraries are made by `llvm-dlltool.exe` (section 2.11).
- The tools are `clang.exe`, `lld-link.exe`, `llvm-dlltool.exe`, all in the
  standard LLVM for Windows installation. A missing tool is a clear error
  naming it.
- **The build folder** is `<output folder>\<program>.ube-build\`. It holds the
  `.ll` files, objects, `.def` files, import libraries and the object cache.
  Temporary names never reach the output. The executable and the PDB are
  written to a temporary name in the output folder and renamed into place
  only after the link succeeded and the host's checks passed (section 2.10).

#### 3.16.6 Every function

Every generated function gets `uwtable` (Windows unwind tables, for debuggers
and stack walks), the hidden context parameter, and `!dbg` locations.
Procedures are `internal` within a module where they are private, `dso_local`
across modules, so LLVM may change their calling convention after inlining.

### 3.17 Determinism

The `.exe` and the `.pdb` must be byte-identical between builds of the same
input: between generations 1, 2 and 3, and between two folders.

| Source of difference | Removed by |
|---|---|
| Thread timing | Each work item writes only its own slot; results are merged in project order |
| Hash-table order | Nothing is emitted by walking a hash table; output order is declaration order, from the symbol table's `NextInScope` lists |
| `NameId`/`TypeId` numbering | Assigned in P6 in project order, not as threads meet names |
| Addresses | Never written |
| Time | `/Brepro`: lld-link writes a content hash where the COFF time stamp was (today's self-builds differ at byte 128, the time stamp) |
| Build folder | Clang and lld-link run in the build folder with relative paths and fixed names; `-fdebug-compilation-dir=.`; `/opt:lldltojobs=all`; `/pdbaltpath:<name>.pdb` writes only a file name into the `.exe`; `/pdbsourcepath:` fixes the folder written into the PDB; source file names in debug records are relative to the project folder (measured, RB3) |
| Regional settings | Read once per build, used only for declaration constants; the compiler's own source has no text constants that depend on them |
| The machine running the compiler | The profile of section 2.9 (no locale functions, no host sizes); the generation-1 against generation-2 check |
| Object cache | Keyed by content, so a hit gives the same bytes as a miss |

**Measured** (L3): the same object linked in two folders with
`/debug /Brepro /pdbaltpath:%_PDB% /pdbsourcepath:...` gives byte-identical
`.exe` and `.pdb` files (SHA-256 equal). Without `/pdbsourcepath` the PDBs
differ (they hold the object's full path).

**Tests.** (1) The chain (section 2.5). (2) A schedule test: a test option
makes `HostWork` hand out items in reverse order, or use one worker; the
output must be byte-identical to a normal build. (3) The same project built
in two differently named folders, at levels 0 and 2, compared byte for byte
(RB3 showed that only this catches the paths Clang and lld-link record).

### 3.18 Debug information

From the first version, at every optimisation level:

- Each LLVM module carries `!{i32 2, !"CodeView", i32 1}`, so LLVM writes
  CodeView and lld-link `/debug` writes a PDB. Verified on a probe:
  `llvm-pdbutil dump` shows the module and its line records.
- One `DICompileUnit` per module; one `DISubprogram` per procedure, named
  `Module.Procedure` as VB6's call stack shows it; one `DILocation` on every
  instruction, from its statement number. A statement starts a new line
  record, so a debugger steps statement by statement, as in VB6.
- Every local and parameter gets a `DILocalVariable` and `llvm.dbg.declare`
  on its slot. At level 0 every local stays in memory, so every variable is
  visible.
- Types: numbers as base types with their VB names; `Boolean` as a 16-bit
  value named `Boolean`; `String`, `Variant`, arrays and objects as
  structures with the layouts of section 4, so a debugger can show them;
  records and classes as structures with their fields.
- Not settled: CodeView has a language number for Basic, but LLVM maps only
  the DWARF language codes it knows. Which code gives the best result is
  tried when this is built (section 10). The IDE's own debugger reads the PDB
  itself, so this affects only outside debuggers.

The IDE's debugger needs more than the PDB: the statement table (for "set next
statement") and the scopes of `With` and `For Each` temporaries. The compiler
writes these as a small side file, `<program>.ubd`, from the lowered form. Its
format is designed with the IDE.

**Tests.** Build a probe at levels 0 and 2; check with `llvm-pdbutil` that
every procedure and local is present and that the line table has one record
per statement; set a breakpoint by file and line with `lldb.exe` (part of the
LLVM installation) and read a `Long`, a `String` and a record field.

### 3.19 Multithreading inside the compiler

| Pass | Unit of work | Why it is independent |
|---|---|---|
| P0–P5 | one source file | A file's text, tokens, tree and declarations depend only on the file and the project's `#Const` values |
| P6 | — (sequential) | Merges and checks the whole project; tens of milliseconds (estimate) |
| P7 | one procedure | Needs only frozen tables and its own syntax |
| P7b | — (sequential) | A walk over the call graph |
| P8 | one procedure | Needs frozen tables, its bound tree and P7b's facts |
| P9 | one module | Writes one `.ll` |
| P10 | one module | Separate Clang processes, through `HostProcess` |
| P11 | — | One lld-link process, itself running ThinLTO on many threads |

Procedures are a finer unit than modules for P7 and P8 because module sizes
differ a lot (today: 100 to 3,000 lines).

**How work is shared.** The shared driver sizes a results array for a job,
then calls `HostWork.RunWork(Job, Count)`. The host calls the shared
`CompilerWork.DoWork(Job, Index)` once for each index, which works on item
`Index` of job `Job` (a `Select Case` on the job) and writes only slot
`Index` of that job's results. When `RunWork` returns, the driver reads the
results in slot order.

- In the VB6 build, `RunWork` is a `For` loop on the calling thread (M15).
- In the UBE build, from step S7 on (section 8; until then it is the same
  plain loop as in VB6), `RunWork` starts `/jobs` workers with `CallNew`. Each
  worker repeats: take the next index with the library's atomic add on one
  shared counter; stop when it is beyond `Count`; call `DoWork`; check
  `Err.Number` (section 2.10). The main thread waits for every worker with the
  library's wait procedure. The wait is the barrier: everything a worker
  wrote is visible to the main thread after it.
- The only shared mutable value is the counter. Shared tables are only read
  after the barrier that froze them.
- Diagnostics are collected per item and sorted by (file order, position) at
  the end.
- A cancel request (from the IDE, or Ctrl+C) is a flag that `DoWork` reads
  through `HostWork.CancelRequested` between items and between statements of
  long items.

Because the design gives the same result when every item runs on the calling
thread, the seed is single-threaded and still produces the same bytes.

The compiler built by UBE runs in many-thread mode (section 4.1.3). Its
allocator must not take one global lock per block; section 5.3's per-thread
allocator gives that. The compiler depends on it for speed, not correctness.

### 3.20 Diagnostics

- A diagnostic is a record: severity (error, warning, note), a code from the
  `DiagnosticCode` `Enum`, file, start and length (UTF-16 offsets), and up to
  three text arguments.
- All message texts are in one module, `DiagnosticText`, one line per code.
  Where VB6 has a message for the same case, its words are used: "Variable
  not defined", "Expected: End If", "Ambiguous name detected: Foo",
  "Duplicate declaration in current scope", "Overflow", "Type mismatch",
  "Sub or Function not defined", "Invalid use of property".
- Output, one line each, in the form Windows tools and editors read:

  ```
  Module1.bas(12,9): error UBE1203: Variable not defined: Countr
  ```

- Codes are stable: `UBE1xxx` source text and syntax, `UBE2xxx`
  declarations, `UBE3xxx` binding and types, `UBE4xxx` constant values,
  `UBE5xxx` back end and tools, `UBE9xxx` internal errors (section 2.10).
  Tests assert codes and positions, not wording.
- A build reports all errors up to `/maxerrors` (default 100), then stops.
- A failing tool (Clang, lld-link, llvm-dlltool) is reported with its name,
  its exit code and the first lines of its output. A Clang failure on text the
  compiler wrote is an internal error (`UBE9xxx`), because the compiler must
  always write valid LLVM text.

**Tests.** One test per code: a minimal source that produces it, with the
expected code, line and column.

### 3.21 The IDE uses the same front end

- P1 to P8 are a set of shared modules with one entry object, `Workspace`,
  which holds the project's files, their trees and the frozen tables. The
  batch compiler is a small driver around a `Workspace`. The IDE is another
  driver, in its own process, with its own host (it checks `Err.Number`
  after each request as the UBE host does).
- **Error-tolerant.** The parser always gives a tree; the binder gives types
  where it can and `Error` where it cannot, with no cascades.
- **Incremental by procedure.** VB6 code is divided by procedure lines, easy
  to find. After an edit, the IDE re-scans and re-parses the changed
  procedure (or the declaration section); if no declaration changed, it
  re-binds just that procedure; if a declaration changed, it re-runs P6 and
  re-binds the procedures that can see it, in parallel, cancelling work for
  an older edit. One procedure is at most a few thousand tokens.
- What the IDE gets: VB6's line-by-line syntax check, re-casing of names, the
  member list after `.`, quick information, go to definition, and red
  underlines from the same diagnostics as the batch build.
- The IDE builds the program with the batch driver and debugs it in a
  separate process (`IDE-CONTEXT.md`), using the PDB and the `.ubd` file.
- Not designed here: VB6's edit-and-continue. VB6 can do it because its IDE
  runs P-code. Native code with incremental relinking is a large topic for
  the IDE design. Nothing here blocks it: procedures are compiled
  independently up to P8.

---

## 4. Values, memory and the runtime

How every kind of value is stored, copied, freed and checked at run time.
VB6 facts come from `compiler/vb6-measurements/` and from the probes V1-V8
(Appendix A.1). Pointer facts measured in VB6 are 32-bit.

### 4.0 The decisions in short

| Subject | Decision |
|---|---|
| Target | x86-64 Windows first. Pointers are 8 bytes. Layouts are written so that Linux and macOS (x86-64 and ARM64) need only a new OS layer. |
| Thread context | Every UBE procedure gets one hidden first parameter: a pointer to its thread's context (`Err`, the allocator cache, the stack limit, the poll word). |
| Two build modes | P7b decides from the whole program whether it can ever run a second thread (`CallNew` or `AddressOf` reachable). A program that cannot pays nothing for threads. |
| `String` | A pointer to UTF-16 text with VB6's BSTR layout (4-byte byte length before the text, two zero bytes after it). Own allocator. One owner per string; assignment copies, as in VB6. Copies that no program can observe are avoided. |
| `Variant` | 16 bytes, VB6's layout and tag numbers, plus `vbLongLong` = 20. A reference variant (`&H4000`) exists only to pass a typed variable to a `ByRef … As Variant` parameter, as VB6 does. |
| Arrays | An 8-byte pointer to a descriptor with 64-bit bounds, up to 60 dimensions, column-major elements, and a lock count that gives VB6's error 10 and keeps every element pointer valid. |
| `Type` | Natural alignment up to 8 bytes (the x64 C layout), so a record is passed to an API in place. `LenB` is the real size; `Len` keeps VB6's numbers, so record files stay compatible. |
| Self-referencing types | Proposal for the owner: a field whose type contains the record again is a counted link (8 bytes) used with `Set`, `New`, `Nothing` and `Is`. |
| Objects | 32-byte header. Reference counting as VB6: `Class_Terminate` runs at once when the last reference goes. Direct calls when only one class can be behind a variable; one table lookup for interfaces; a per-class `Invoke` routine for late calls. |
| Cycles | Trial deletion (Bacon and Rajan's synchronous cycle collector) over objects whose count went down but not to zero. No stack scanning, no root maps. |
| Numbers | Native machine kinds. Whole-number arithmetic gives the 64-bit answer (spec 3.11); the check is one overflow flag in the common case. `Currency` is a scaled 64-bit integer; `Decimal` lives only in a `Variant`. |
| Frames | Real typed stack slots, kept in registers by LLVM. Locals start empty once, at entry. Stack overflow is found by comparing the stack pointer with a per-thread limit (error 28), not by counting calls. |
| Errors | No exceptions, no unwinding: the failed bit of section 3.14. |
| Runtime | Almost all UBE source in the library. Below UBE: a few dozen lines that the compiler writes (section 5.1). No C runtime. Windows facilities from `kernel32`, plus `oleaut32` for VB6's locale-dependent conversions (section 5.4). |

### 4.1 Ground rules shared by every value

#### 4.1.1 Sizes and alignment

Every pointer, handle, `LongPtr` and reference is 8 bytes. Every value is
aligned to its size, at most 8: the alignment of the x64 C compilers, the
Windows API and LLVM. One exception: a `Variant` (16 bytes) is aligned to 16,
so that one 16-byte atomic instruction can store it whole (section 4.4.4).

#### 4.1.2 The thread context

**Question.** Where do per-thread things live (`Err`, the `WasError` flag, the
allocator cache, the stack limit) so that generated code reaches them in one
load?

**Options.** Windows thread-local storage: four dependent loads per access
(`gs:[58h]`, `_tls_index`, the slot, the field), and a TLS directory that a C
runtime normally supplies. A global variable: wrong as soon as there are two
threads. A hidden first parameter in every UBE procedure: one register, kept
by LLVM across the procedure; each access is one load at a fixed offset.

**Decided: the hidden first parameter.** The Go and OCaml runtimes do the same
for the same reason. It works the same on every OS. Code entered from outside
(the process entry, a new thread, an `AddressOf` callback) gets the context
from the OS thread-local slot once, in its entry stub, and passes it on. The
compiler draft assumed exactly this (section 3.14.2); the two parts agree.

The context is one block per thread, made when the thread starts:

| Offset | Size | Field |
|---|---|---|
| 0 | 8 | Stack limit: the lowest stack address a UBE frame may reach (section 4.8.3). Also used to ask the thread to come to a poll (section 4.9.4). |
| 8 | 4 | `Err.Number` |
| 12 | 4 | Flags. Bit 0: the `WasError` flag. Bit 1: a description was set explicitly. |
| 16 | 8 | `Err.Description` (a `String`; null means "VB6's text for the number") |
| 24 | 8 | `Err.Source` |
| 32 | 8 | `Err.HelpFile` |
| 40 | 4 | `Err.HelpContext` |
| 44 | 4 | `Err.LastDllError` |
| 48 | 4 | `Erl` of the last error |
| 52 | 4 | Thread state: running, in native code, stopping |
| 56 | 8 | The thread's allocator heap (section 5.3) |
| 64 | 8 | Pending-release list (section 4.7.5) |
| 72 | 8 | Local epoch for deferred freeing (section 4.9.3) |
| 80 | 8 | Retired-block list (section 4.9.3) |
| 88 | 8 | Candidate list for the cycle collector (section 4.7.10) |
| 96 | 8 | Thread number |
| 104 | 4 | Stop requested |
| 108 | … | Runtime scratch (conversion buffers, the saved real stack limit, the release depth) |

The offsets may move while it is built. What is fixed: one block, one
pointer, every field read with one load.

#### 4.1.3 Two build modes: single thread and many threads

**Question.** How does a program that never starts a thread avoid paying for
threads?

Every safety rule for threads costs something: atomic reference counts (a
`lock`-prefixed instruction, about 20 cycles instead of 1), atomic 16-byte
`Variant` stores, deferred freeing, poll checks in loops. VB6 programs have
one thread, and most UBE programs will too.

**Options.** Always pay (simple, slower for every program). A run-time switch
tested at every count change (one predictable branch everywhere, which still
blocks some optimisations). Biased reference counting (fast but complex; each
count operation still needs a compare). Or decide at build time: the compiler
sees the whole program (there is no runtime DLL, spec section 4), and a
program can only get a second thread through `CallNew`, or through foreign
code calling back through an address from `AddressOf`.

**Decided: at build time, in P7b** (section 3.12). The library is compiled
with the program, so it follows the same mode.

| Operation | Single-thread mode | Many-thread mode |
|---|---|---|
| Object count up/down | `inc`/`dec` | `lock inc`/`lock dec` |
| `Variant` store into a shared place | two 8-byte stores | one 16-byte atomic exchange |
| Old string, array or object memory replaced in a shared place | freed at once | retired, freed after every thread has passed a poll (section 4.9.3) |
| Array lock count | `inc`/`dec` | `lock xadd` with a DEAD mark (section 4.5.6) |
| Poll at loop back-edges | none | `cmp rsp, [ctx]` and a branch (2 instructions) |
| Calls to `Declare` procedures | plain call | switches the thread state to "in native code" and back with locked instructions (`xchg`), about 20 cycles each way (section 4.9.4) |
| Loads of pointers from shared places | plain load | `load atomic unordered` (the same instruction on x86-64; it only stops LLVM from loading twice, section 4.9.3) |

`AddressOf` puts a program in many-thread mode because the foreign code may
call back on any thread (`lang-doc/foreign-abi.md`). Many common uses
(window procedures, `EnumWindows`) call back on the same thread; for them the
cost is the small many-thread costs above. If a measurement later shows it
matters, a project could state that its callbacks stay on one thread; that is
not needed now.

The compiler built by UBE is multithreaded, so it runs in many-thread mode.
Its build time shows the real cost of this mode; the benchmark of section 7.1
runs in both modes.

#### 4.1.4 What "never crash" means for values

The runtime keeps these invariants. Each is tested (section 6).

1. A reference (to a string, array descriptor, object or record box) held by a
   variable, field, element or temporary always points to live memory of the
   right kind, or is null.
2. A pointer into the inside of a value (an array element passed `ByRef`, an
   element under `With`, the element under a `For Each`) stays valid for as
   long as it is used. Arrays do this with their lock count; objects by
   holding a reference.
3. No runtime operation recurses without a bound. Releasing a long chain of
   objects, copying deeply nested `Variant` arrays and the cycle collector use
   explicit work lists.
4. A length is never larger than the memory behind it.
5. In many-thread mode, a race between threads without a lock can give a wrong
   answer, never a crash (`lang-doc/threading.md`).

The boundary, stated honestly: what a program does with raw addresses
(`VarPtr`, `StrPtr`, `ObjPtr`, `CopyMemory` through `Declare … As Any`, a
`Declare` procedure that writes where it should not) is outside these
guarantees, as in every language. The runtime keeps its own data well formed
where it can (string literals are in writable memory, so a write through
`StrPtr` of a literal gives a wrong answer, not an access violation). A
hardware fault inside a `Declare` procedure ends the program in the controlled
way of `lang-doc/error-handling.md` ("When the program cannot continue
safely"): it writes a diagnostic and exits. Continuing after a fault in
foreign code is not safe, because that code may hold its own locks.

### 4.2 Numbers

#### 4.2.1 Representation

| UBE type | Bytes | Machine form | Notes |
|---|---|---|---|
| `Byte` | 1 | unsigned 8-bit | |
| `Boolean` | 2 | signed 16-bit, `0` or `-1` | `True` is `&HFFFF` (V4) |
| `Integer` | 2 | signed 16-bit | |
| `Long` | 4 | signed 32-bit | |
| `LongLong` | 8 | signed 64-bit | spec 3.3 |
| `LongPtr` | 8 | signed 64-bit | spec 3.3; 8 bytes on every 64-bit target |
| `Single` | 4 | IEEE binary32 | |
| `Double` | 8 | IEEE binary64 | |
| `Currency` | 8 | signed 64-bit, value × 10,000 | `CCur(1.5)` is `98 3A 00 00 00 00 00 00` = 15000 (V4) |
| `Date` | 8 | IEEE binary64, days since 1899-12-30 | |
| `Decimal` | 16 | VB6's DECIMAL, only inside a `Variant` | section 4.4.3 |

These are VB6's own forms, so `Put`/`Get`, `CopyMemory` and APIs see the same
bytes as in VB6.

#### 4.2.2 Arithmetic

Spec 3.10 and 3.11: `+`, `-`, `*`, `\`, `Mod` and the minus sign on whole
numbers give the 64-bit answer; error 6 only when the answer does not fit 64
bits, or when it is stored into a variable too narrow for it. The kind of a
result, where a program can see it, is VB6's kind (tables in
`compiler/vb6-measurements/NUMBERS.md`) when the value fits, otherwise the
next wider kind (section 3.8).

- **Typed arithmetic into a typed variable.** `L = A + B` with `Long` values:
  a 32-bit `add` and a jump on overflow, two instructions; the 64-bit answer
  then does not fit a `Long` either, so the result is the same error 6.
- **A chain** (`L = I * 1000 + J` with `Integer`s): 64 bits, one range check
  at the store.
- **Where the kind is visible** (a `Variant`, `Hex`): the 64-bit operation,
  then a short chain of compares that picks the kind (section 3.8).
- **`\`, `Mod` and the logical operators on `Single`, `Double`, `Currency`,
  `Decimal`**: rounded to even into 64 bits, error 6 if it does not fit, then
  as above. The range (and NaN, which can arrive from foreign code or
  `CopyMemory`) is tested *before* the conversion; then `cvtsd2si` (the
  `llvm.x86.sse2.cvtsd2si64` intrinsic, whose result LLVM defines) rounds to
  even. LLVM's `fptosi` gives poison out of range and `llvm.lrint` is not
  specified there, so neither is used (RS14).
- **Whole-number `\` and `Mod`**: a divisor of 0 is error 11, and the
  smallest value divided by -1 is error 6, both tested *before* the divide
  instruction. In LLVM that case is undefined behaviour, and on x86 the
  `idiv` instruction faults and ends the process (RS14).
- **Floating point**: VB6 never produces infinity or NaN. After each
  operation the result is tested (`ucomisd` against infinity, and the
  unordered flag for NaN; 2 to 3 instructions). `0 / 0` is error 6, `x / 0`
  is error 11 (NUMBERS.md N2). The test is per operation, because an overflow
  in the middle can vanish later (`1 / (x * x)` is 0 when `x * x`
  overflowed).
- **`Currency`**: add and subtract are 64-bit with an overflow check.
  Multiply is a 64×64→128-bit product divided by 10,000 (a multiply by a
  reciprocal constant), rounded as VB6 rounds; about 15 instructions. Divide
  uses a 128-bit intermediate. Library routines, inlined.
- **Conversions to whole numbers** round to even, as VB6: one instruction and
  a range check.

Cost of the common case: one arithmetic instruction and one branch never
taken, as in VB6's own native code.

**Tests.** NUMBERS.md E9, N2, N4, N6 are the expected answers. A generated
probe covers every operator × every pair of kinds × small and large values,
built by VB6 and UBE; the outputs must agree except where spec 3.10 and 3.11
say UBE differs (those rows have their own expected values, NUMBERS.md "What
UBE must do"). The agreement test of section 3.9 covers the same ground for
the compiler's folded constants.

### 4.3 Strings

#### 4.3.1 What VB6 does (V2)

- A `String` variable holds a pointer to UTF-16 text. The 4 bytes before the
  text hold its length in bytes (`"abc"` has 6). After the text come two zero
  bytes. This is the COM `BSTR`.
- A `String` never given a value holds a null pointer (`StrPtr` 0).
  `vbNullString` is null. `""` written in the program is a real empty string
  (`StrPtr` not 0). Both compare equal to `""` and have `Len` 0.
- Assignment copies: after `t = s`, `StrPtr(t) <> StrPtr(s)`.
- `Mid$(s, 2, 1) = "x"` changes the text in place: `"abc"` becomes `"axc"`
  with the same `StrPtr`. `Mid$ =` never changes the length: a replacement
  longer than the room left is cut (`s = "abcd": Mid$(s, 1) = "QQQQQQ"`
  gives `"QQQQ"`).
- `s = s & "d"` makes a new string.
- `Len` counts UTF-16 units: a surrogate pair has `Len` 2, `LenB` 4.
- The length is in bytes and may be odd: `LeftB$("A", 1)` has `Len` 0,
  `LenB` 1.
- A `Declare` parameter `ByVal … As String` gets an ANSI copy. The API may
  write into it. After the call VB6 converts the text back into the same
  string, in place, keeping its length (`lstrcpyA` into a 10-character
  buffer: same `StrPtr`, length 10, `é` back as 233, then the zero the API
  wrote, then the old `z` characters).
- Characters with no ANSI form become `?` in the copy (`lstrlenA` of
  `Ω & "ab"` is 3).
- `String * 4` is stored as 4 UTF-16 units (`LenB` 8). A longer value is cut,
  a shorter one padded with spaces. A new fixed-length string holds zero
  characters (CONTROL-AND-SOURCE.md S1).
- `String$(1100000000, "a")` fails with error 5.
- Files are written and read in the ANSI code page (RUNTIME-ERRORS-FILES.md
  3.3).
- `s = s & "x"` 200,000 times takes 1,188 ms (V5): VB6 copies the whole string
  every time.

#### 4.3.2 Layout

**Options.** UTF-8, as today's compiler stores text: `Len`, `Mid`, `Mid(…) =`,
`StrPtr` and every `Declare` with a `String` would need conversions or scans,
and VB6 programs index by UTF-16 unit. Rejected. UTF-16 BSTR allocated by
`SysAllocStringLen`: exact COM compatibility, but `oleaut32` keeps a global
cache behind a lock, each allocation is a DLL call, there is no room for a
capacity (appending always copies), and it does not exist on Linux or macOS;
COM binary compatibility is not promised (spec section 4). UTF-16 BSTR layout
from UBE's own allocator, with a small hidden header.

**Decided: the last.** The pointer a variable holds points at the text, as a
BSTR, so `StrPtr`, `CopyMemory` tricks, `lstrlenW(StrPtr(s))` and the length
at pointer - 4 work as in VB6.

```
block + 0   u32  capacity: bytes of text the block can hold (without the final zero)
block + 4   u32  flags: bit 0 STATIC (a literal in the program's data); other bits 0
block + 8   u32  reserved, 0
block + 12  u32  length in bytes            <- the BSTR length, at text - 4
block + 16  ...  UTF-16 text                <- the pointer a variable holds
            u16  0 after the text
```

- The text starts 16-byte aligned, which suits vector copy, compare and
  search.
- A `String` variable, field, element or parameter is 8 bytes. Null is
  `vbNullString`.
- The length is 32-bit, as BSTR. The largest string is 2,147,483,646 bytes
  (1,073,741,823 characters). A longer result, or a failed allocation of a
  string, is error 14 ("Out of string space"), VB6's number for this; the
  exact numbers VB6 gives are to be measured (section 10).
- `Len` is `length >> 1`; `LenB` is `length`. Both are a null test and one
  load.

#### 4.3.3 Ownership

**Options.** One owner, copy on assignment (VB6). Shared and counted, copied
before a change: cheap assignment, but every change (`Mid$ =`, `StrPtr`, a
`ByRef` string to a `Declare`, `LSet`) must first make the string unique, a
count change in many-thread mode is atomic, and a program that writes through
`StrPtr(s)` (a common VB6 trick) would change every variable sharing the text
unless `StrPtr` copied first. Immutable text (today): breaks `Mid$ =` in
place, which VB6 programs use for speed.

**Decided: one owner, copy on assignment**, plus copies avoided where no
program can see the difference:

- **Moves.** A temporary (the result of `&`, a function, a conversion) is
  moved into its destination, never copied. `s = a & b` allocates once. A
  function's `String` result is moved to its caller.
- **Literals.** A literal is a string block in the program's writable data,
  with the STATIC flag. `s = "abc"` stores the literal's pointer: no
  allocation. Every operation that changes a string in place (`Mid$ =`,
  `LSet`, `RSet`, in-place append, `StrPtr`, passing `ByRef` to a `Declare`)
  first tests the flag and copies a STATIC string into a new block. Freeing
  skips STATIC blocks. Because `StrPtr` makes the string its own first,
  `StrPtr(a) <> StrPtr(b)` after `a = "x": b = "x"`, as in VB6.
- **Borrowed `ByVal` parameters.** VB6 copies a `ByVal String` argument. UBE
  passes the caller's pointer without a copy only when all of these hold:
  (a) the argument is a temporary of the caller, or a plain local variable
  that is not `Static`, not a `CallNew` heap cell (4.9.6) and not a `ByRef`
  parameter of the caller; (b) the same variable is not also passed `ByRef`
  anywhere in the same call (`F s, s` where `F` does `b = "x"` would
  otherwise free the borrowed text, RS2); (c) the callee never assigns the
  parameter, passes it `ByRef`, or takes its `StrPtr` or `VarPtr` (P7
  records this, P7b publishes it). Otherwise the argument is copied.
- **Append in place.** `s = s & x` where `s` is a local or a field: if the
  block has room, the text is appended in place; otherwise a new block is
  allocated with room to grow (the next size class, at least 1.5 times the
  old size). The pointer may stay the same where VB6 would change it; no VB6
  program can rely on a pointer changing. The 200,000-append loop becomes
  linear instead of quadratic.
- **Concatenation chains.** `a & b & c & d` is one allocation of the total
  size and four copies.
- **The same string on both sides.** When the source of an in-place append or
  of `Mid$ =` is the destination itself (`s = s & s`, `Mid$(s, 2) = s`), or a
  new block must be allocated, the old block is freed only after the copy is
  done.

The capacity also makes `Space$`/`String$` followed by `Mid$ =` (the VB6
string-builder idiom) work in place.

#### 4.3.4 Hot-path costs (estimates)

| Operation | Instructions on the common path |
|---|---|
| `Len(s)` | null test, load, shift: 3 |
| `s = t` (copy) | allocator fast path (about 10) + copy of the text + free of the old value (about 8) |
| `s = <temporary>` (move) | free of the old value + one store |
| `s = "literal"` | free of the old value + one store |
| `s = s & x` with room | about 8 + the copy of `x` |
| `s = t` comparison (binary) | length compare, then vector compare |
| Free | null test, STATIC test, allocator free (about 6) |
| `Mid$(s, i, n) = x` | bounds arithmetic + copy, in place |

#### 4.3.5 Strings and threads

In single-thread mode nothing more is needed. In many-thread mode a `String`
variable that more than one thread can reach (a global, a module variable, a
`Static`, a field of an object, an element of such an array, a local given
`ByRef` to `CallNew`) follows these rules:

- A store builds the new value first, swaps the 8-byte pointer atomically
  (`xchg`), then retires the old block: it is freed only after every thread
  has passed a poll (section 4.9.3).
- A read copies, appends or compares the text right after loading the
  pointer, with no poll in between. The block cannot be freed meanwhile,
  because freeing waits for this thread's next poll.
- `Mid$ =` and in-place append on such a variable write into the shared block.
  A concurrent reader may see half-changed text: a wrong answer, never a
  crash, because the length never exceeds the capacity and a block's capacity
  never shrinks.

Locals are private to their thread: their old blocks are freed at once.

#### 4.3.6 The `Declare` boundary

VB6's behaviour, reproduced exactly:

| Parameter in the `Declare` | What UBE passes | After the call |
|---|---|---|
| `ByVal s As String` | A pointer to an ANSI copy (system code page, `WideCharToMultiByte`), with a BSTR-style byte length before it and a zero after it. `vbNullString` passes null. | The ANSI text is converted back into `s`, in place when the length in characters is unchanged (measured), otherwise into a new block. |
| `ByRef s As String` | A pointer to an 8-byte cell holding a pointer to an ANSI copy | If the API left the cell unchanged, convert back as above. If it put a different pointer there, that is a BSTR the API allocated: convert it, then free it with `SysFreeString` (`oleaut32` is loaded only when this happens). |
| A `String` result | | The returned pointer is an ANSI BSTR the API allocated: converted, then freed with `SysFreeString`. |
| A `Type` with `String` or fixed-length string fields | A temporary ANSI image of the record: each `String` a pointer to an ANSI copy, each `String * n` n ANSI bytes, laid out with C rules for that image | The image is converted back field by field. |
| `ByVal StrPtr(s)` as `LongPtr` | The text pointer itself, no conversion (the usual way to call `…W` functions) | nothing |
| `As Any` with a `String` | As VB6; to be measured before it is built (section 10) | |

The ANSI copy is never on the stack. VB6 code often has buffer sizes that
are one too small, and VB6's heap blocks have slack, so such code works in
VB6; on the stack it would overwrite the frame. The copy comes from the
allocator, rounded up to its size class (at least 16 bytes of slack), with a
guard word after it that is checked after the call; a damaged guard is
reported as error 5 for the statement, and the block is not reused (RS15).
For a `ByRef … As String` parameter the ANSI copy is a real BSTR made with
`SysAllocStringByteLen`, because the API may free or reallocate it (RF15). A
string that foreign code allocated is never kept: it is always converted into
a UBE block, so every block a variable holds came from UBE's allocator.

How a `Declare` written for 32-bit VB6 behaves on 64-bit (`Long` used for
pointers and handles) is an owner question (section 9, Q12).

#### 4.3.7 Fixed-length strings

`String * n`: 2n bytes of UTF-16 inline (in a frame, a module, a record or an
array element), alignment 2, no header. A new one holds n zero characters.
Assignment cuts or pads with spaces, as VB6. `Len` is n. Passing it where a
`String` is expected makes a temporary `String`.

#### 4.3.8 Tests

V2 becomes a gate: the same source built by VB6 and UBE must print the same
lines (pointer identity, `Mid$` in place, the length prefix, odd byte lengths,
`vbNullString` against `""`, the `lstrcpyA` and `lstrlenA` round trip). File
images: a VB6 program and its UBE build write the same files with `Print #`,
`Write #` and `Put`, compared byte for byte, with characters from the upper
half of code page 1252 and characters with no ANSI form. A benchmark compares
`s = s & "x"` 200,000 times and 5,000,000 short concatenations with VB6's
times (section 7.1).

### 4.4 `Variant`

#### 4.4.1 What VB6 does (V4)

A VB6 `Variant` is 16 bytes. Bytes 0-1 hold the tag (`VarType`), bytes 2-7 are
unused, bytes 8-15 hold the value or a pointer. `Empty` and `Null` leave the
other bytes as they were. `CVErr(5)` is tag 10 with `&H800A0005`; a missing
`Optional` is tag 10 with `&H80020004`; an array of `Long` is tag `&H2003`;
`CDec("1.5")` fills all 16 bytes (scale at byte 2, sign at byte 3, high 32
bits at byte 4, low 64 bits at byte 8). Assigning a whole `Variant` copies its
string or array and counts its object once more. Assigning a value to a
`Variant` holding an object replaces the object, whether or not the class has
a default member (measured: its `Class_Terminate` ran, error 0, V6; with a
default member too, `VarType` then 2, RF12). Assigning a value to an `Object`
variable calls the default member's `Let`; with no default member it is error
438 (RF12).

#### 4.4.2 Layout and tags

**Question.** 16 bytes like VB6, or 24 like the 64-bit Windows VARIANT? The 24
bytes exist only for `VT_RECORD`, which needs two pointers; VB6 does not let a
Standard EXE put a `Type` in a `Variant` (`compiler/Roadmap.md` lists today's
acceptance of it as a defect); COM binary compatibility is not promised.

**Decided: 16 bytes, VB6's layout and tag numbers.** 16 bytes fits one 16-byte
atomic instruction, two registers, and the measured `Put`/`Get` images need
only tag and value. A program that reads a `Variant`'s tag or pointer with
`CopyMemory` finds them where VB6 put them; only the pointer is 8 bytes.

| Tag | Name | Value at byte 8 | Owns |
|---|---|---|---|
| 0 | `vbEmpty` | nothing | |
| 1 | `vbNull` | nothing | |
| 2 | `vbInteger` | 16-bit | |
| 3 | `vbLong` | 32-bit | |
| 4 | `vbSingle` | binary32 | |
| 5 | `vbDouble` | binary64 | |
| 6 | `vbCurrency` | 64-bit scaled | |
| 7 | `vbDate` | binary64 | |
| 8 | `vbString` | string pointer (may be null) | the string |
| 9 | `vbObject` | object pointer (null is `Nothing`) | one reference |
| 10 | `vbError` | `&H800A0000 + number`; a missing argument is `&H80020004` | |
| 11 | `vbBoolean` | 16-bit `0`/`-1` | |
| 14 | `vbDecimal` | the DECIMAL uses all 16 bytes; its tag is in bytes 0-1 | |
| 17 | `vbByte` | 8-bit | |
| 20 | `vbLongLong` | 64-bit | |
| `&H2000` + element tag | `vbArray` | array descriptor pointer | the array |
| `&H4000` + tag | reference | pointer to the typed storage | nothing |

`vbLongLong` = 20 is the number 64-bit VBA uses (and `VT_I8`), so code written
for VBA7 sees the same `VarType`. `vbVariant` (12) appears only as the element
tag of an array of `Variant` (`&H200C`), as in VB6. When a `Variant` becomes
`Empty` or `Null`, UBE clears bytes 2-15; VB6 leaves them, but no program can
read them except through `CopyMemory`, and clearing keeps the "owns" column
true.

The reference tag `&H4000` exists for one purpose: VB6 passes a typed variable
to a `ByRef … As Variant` parameter as a reference, so that the callee reads
and writes the caller's variable directly, converting on each write (writing
text that is not a number into a `Long` through it is error 13 in the callee).
UBE does the same. Such a `Variant` is made only for a call. It lives in a
`ByRef … As Variant` parameter, in the argument array of a late-bound call,
and in a `ParamArray` array, and only for the duration of that call. Copying
it copies the value it refers to; `VarType` does not show the bit. This
replaces today's copy-in, copy-out (a defect in `compiler/Roadmap.md`).

**Late-bound and `ParamArray` arguments write back** (measured, RF3):
`o.SetIt x` through an `Object` variable changed `x` to 42; a `Long` passed to
a late-bound `Variant` parameter came back as 43; `ParamArray A()` with
`A(0) = 99` changed the caller's `x` to 99. So at a late call, and in a
`ParamArray`, every argument that is a variable (not an expression) is passed
as a reference `Variant`. The class's `Invoke` routine passes the referred
storage straight to a `ByRef` parameter of the same type; for another type it
converts into a temporary and converts back after the call, as VB6 does.
`ParamArray` elements that are references read and write the caller's
variables. Copying a `ParamArray` (`x = A`) copies values, never references,
so no reference outlives its call.

#### 4.4.3 `Decimal`

Only inside a `Variant` (VB6 has no `Decimal` variables; `CDec` returns a
`Variant`). The arithmetic is library code on 96-bit integers held as three
32-bit parts, with VB6's scale rules and banker's rounding. Not on any hot
path.

#### 4.4.4 Operations and their cost

- **Copy** (`v = w`): a 64-bit mask tells which tags own nothing. Those: copy
  16 bytes (2 instructions). String: copy the text. Object: count up. Array:
  copy the array (VB6 copies arrays held in `Variant`s). Reference tag: copy
  the referred value.
- **Clear**: tags that own nothing do nothing; others free what they own.
- **Arithmetic** (`v + 1`): the compiler knows the kind of the other operand
  when it is typed and calls a specialised routine, which reads the tag with
  one table lookup and goes to the case; `Integer`, `Long`, `LongLong` are
  worked out in 64 bits and the result kind chosen as in section 3.8. About 12
  instructions for two whole numbers (estimate). VB6: `v = v + 1` in about 11
  ns (V5).
- **Comparison**: the five rules measured in NUMBERS.md N3; the compiler picks
  rule 1, 2 or 3 at build time from the declared type of the other side.

In many-thread mode a `Variant` in a shared place is written with one 16-byte
atomic exchange and read with one 16-byte atomic load, both `lock
cmpxchg16b` (the read compares with a guess and so returns the current
value). A reader can never see the tag of one value with the payload of
another. The cost of a shared read is about 20-30 cycles (estimate);
single-thread mode uses plain loads and stores.

How this reaches the machine (measured, RS12): with LLVM's default x86-64
target, an atomic `i128` becomes a call to `__atomic_load_16` or
`__atomic_exchange_16`, which only a C runtime supplies, so the link fails.
With the target feature `+cx16` it becomes `lock cmpxchg16b`, but only when
the IR says `align 16`; with `align 8` it is a library call again. So:

- Every module is compiled with fixed target features: `+cx16` always
  (64-bit Windows 8.1 and later require it), and no AVX. The features never
  depend on the machine that builds, so the output stays the same.
- Every `Variant` place carries `align 16` in the IR: locals, fields, array
  elements, module data.
- `lock cmpxchg16b` writes the cache line even when it only reads, so it
  faults on a read-only page. No `Variant` is ever placed in read-only data:
  `Variant` constants live in writable data.

The start-up choice of `vmovdqa` in the first draft is dropped: it would
need two builds of every module, and AVX is not assumed.

#### 4.4.5 Tests

V4 becomes a gate with expected bytes from VB6, except bytes 2-15 of `Empty`
and `Null` and pointer values. NUMBERS.md E9 and N3 and the `Put`/`Get` images
of RUNTIME-ERRORS-FILES.md section 3 are the other expected answers. A
`ByRef … As Variant` test checks that a write in the callee is seen by the
caller before the call returns, and that a bad write fails with 13 inside the
callee.

### 4.5 Arrays

#### 4.5.1 What VB6 does (V3)

- A dynamic array variable holds a pointer to a SAFEARRAY descriptor; null
  before the first `ReDim` and after `Erase`.
- A fixed array has a descriptor with the "fixed size" and "static" flags
  (`&H92`). A fixed array inside a `Type` has no descriptor: its elements are
  inline in the record.
- The descriptor holds the number of dimensions, the element size, a lock
  count and, per dimension, the count and lower bound, stored last-first.
- Elements are column-major. In `ReDim A(1 To 3, 0 To 4) As Long`, `A(1,0)` to
  `A(2,0)` is 4 bytes and `A(1,0)` to `A(1,1)` is 12.
- During `For Each` the lock count is 1; after it, 0.
- `ReDim`, `ReDim Preserve`, `Erase` and assignment of a locked array are
  error 10 and leave it unchanged (CONTROL-AND-SOURCE.md C2). Measured for
  this design: passing an element `ByRef` (also a field of an element of an
  array of records, also a `String` element) and `With A(i)` lock the array
  too; a `ReDim` of it inside the call or the block is error 10. A `Variant`
  holding the array a `For Each` is walking cannot be given a new value
  (error 10).
- `A(1) = G()`, where `G` does `ReDim A(5)`, stores 77 into the *new* array:
  VB6 finds the element after working out the value.
- `ReDim Preserve` may change only the upper bound of the last dimension;
  changing another dimension, the last lower bound, or the number of
  dimensions is error 9. Plain `ReDim` may change anything.
- `Erase` of a fixed array empties its elements and keeps the array.

#### 4.5.2 The descriptor

A SAFEARRAY has 32-bit bounds; the spec requires 64-bit bounds everywhere
(section 4). A program that reads a SAFEARRAY with `CopyMemory` cannot work
unchanged with 64-bit bounds whatever UBE does. So the descriptor is UBE's
own, shaped like a SAFEARRAY where that costs nothing:

```
+0   u16  number of dimensions (1 to 60, VB6's limit)
+2   u16  flags: FIXED (size cannot change), INLINE (data not owned by the descriptor),
          and the element class: plain, string, object, variant, record-with-managed-fields
+4   u32  element size in bytes
+8   i32  lock count (bit 31: DEAD, see 4.5.6)
+12  u32  reserved, 0
+16  ptr  data
+24  ptr  element type: for records, the record's type descriptor (4.6.5); otherwise null
+32  per dimension, first dimension first:
       i64 lower bound
       i64 element count
```

A one-dimensional array has a 48-byte descriptor. Dimensions are stored
first-first, which reads more simply; nothing is lost, as the field widths
differ from a SAFEARRAY anyway.

Where it lives:

- **Dynamic array**: one allocator block holds the descriptor, then the data
  aligned to 16. One allocation per `ReDim`, one free per `Erase`.
- **Fixed array as a variable** (local, module, `Static`): the compiler knows
  its bounds and addresses elements directly. It also lays out a descriptor
  (FIXED, INLINE) next to the data, so the array can be handed to a `()`
  parameter, walked and locked; built once (module data) or at procedure entry
  (a few stores).
- **Fixed array inside a `Type` or a class**: elements inline, no descriptor,
  as VB6. When handed to a `()` parameter or walked by `For Each`, the
  compiler builds a temporary descriptor on the stack for that use.
- **Array inside a `Variant`**: tag `&H2000` + element tag, the descriptor
  pointer at byte 8.

#### 4.5.3 Element access

`A(i)` for a dynamic one-dimensional array:

```
d   = load A                ; descriptor (null: error 9)
k   = i - d.lower           ; 64-bit
if (unsigned) k >= d.count  -> error 9
p   = d.data + k * size
```

About 7 instructions; LLVM hoists the loads out of loops when it can prove the
array does not change in the loop. Each further dimension adds a subtract, a
compare and a multiply-add. A fixed array with constant bounds needs only the
compare.

Column-major order is kept because VB6 programs hand `A(0, 0)` to APIs that
read the whole block, because `ReDim Preserve` of the last dimension then
keeps existing elements as a prefix of the block (no moving), and because the
measured strides are VB6's.

#### 4.5.4 `ReDim`, `ReDim Preserve`, `Erase`, assignment

- `ReDim` of a dynamic array: if locked, error 10. Otherwise free the elements
  and the block, allocate the new block, zero it. Bounds are `LongLong`. A
  total size that does not fit 63 bits is error 7 before any allocation.
- `ReDim Preserve`: VB6's error-9 rules. The new block is allocated and the
  old elements *moved* (no counts change); the rest is zeroed. When the
  allocator's block already has room (sizes round up to a size class), the
  block grows in place, so a loop of `ReDim Preserve A(n + 1)` costs little,
  where VB6 copies every time. In many-thread mode, on an array in a shared
  place (section 4.9.3), `ReDim Preserve` *copies* instead (strings copied,
  objects counted, variants copied), because another thread may still write
  an element of the old block without a lock; a move would lose that write's
  value or free it twice (RS5).
- In many-thread mode, an old block that `ReDim`, `ReDim Preserve`, `Erase` or
  assignment removes from a shared place is retired *with its elements*: the
  elements are released only when the block is reclaimed (section 4.9.3). A
  late write by another thread into the retired block is then released with
  it: a lost write (a wrong answer), never a use of freed memory or a leak.
- `ReDim` of a FIXED array: error 10 at run time (the compiler refuses it where
  it can see it, as VB6).
- `Erase` of a dynamic array: if locked, error 10; otherwise free and set the
  variable to null. `Erase` of a fixed array: if locked, error 10; otherwise
  empty each element.
- `A = B` (dynamic destination): if `A` is locked, error 10; otherwise copy
  element by element (strings copied, objects counted, records with their
  type's copy routine).
- `LBound`, `UBound` return `LongLong` (spec section 4).

#### 4.5.5 Freeing elements

Arrays of plain elements free the block only. Arrays of strings, objects,
variants and records with such fields walk their elements first, in a loop. A
`Variant` element holding another array adds that array to a work list
instead of recursing (invariant 3).

#### 4.5.6 Locks: `For Each`, `With`, `ByRef` elements

The lock count gives VB6's error 10 and keeps pointers into an array valid.
The compiler increments it for the whole of a `For Each` over the array (also
over a `Variant` holding it), for the whole of a `With` block on an element or
a field of one, and for the duration of a call that receives an element (or a
field of one) `ByRef`. It decrements on every way out (the end, `Exit For`,
`Exit Loop`, `GoTo`, a failed statement jumping to a handler, `Err.Raise`, the
end of the procedure), in the cleanup of each exit; there is no unwinding.
`ReDim`, `ReDim Preserve`, `Erase`, assigning the array and assigning a new
value to a `Variant` that holds it test the count first: not zero is error 10.

This replaces the rule in `lang-doc/language-details.md` section 8 (a `ByRef`
element keeps the old element alive while the array is resized). That rule
contradicts measured VB6 (V3: error 10), and its claimed owner decision has no
words behind it. Spec section 2, rule 1 makes VB6 win.

**Every array on the access path is locked** (RS6). VB6 locks the outer array
too: `ReDim V(5)` while `V(1)(2)` is passed `ByRef` is error 10 (measured).
So a `ByRef` element, a `With` on an element and a `For Each` lock each array
the path goes through, outermost first, and unlock them in reverse.

**A locked array is never freed.** Copying or clearing a record, destroying an
object, and assigning a `Variant` all free arrays held in fields. If such an
array is locked, the whole operation fails with error 10 before anything is
changed. Measured VB6 (RS6): passing `G.Arr(2)` `ByRef` and doing `G = H` in
the callee gave error 0 and then wrote into a freed block, which can crash.
UBE gives error 10 there. This differs from VB6 on purpose (never crash) and
needs a line in the spec (section 9, Q16). An object destroyed while one of
its arrays is locked cannot fail (the release already happened): its block is
kept until the last lock goes, then freed.

**`For Each` over an array held somewhere else.** VB6 iterates a copy when the
array is an element of another array or inside a `Variant` element: `For Each
e In V(1)` with `ReDim V(7)` inside the loop gave error 0 and 4 iterations
(RS6). UBE does the same: it copies such an array for the loop. Over an array
in a `Variant` *variable*, VB6 locks (V3: reassigning it inside the loop is
error 10), and UBE locks; in many-thread mode the `Variant` store that must
see the lock uses the same 0-to-DEAD compare-and-exchange as `ReDim`.

In many-thread mode another thread may `ReDim` a shared array at the same
moment:

- The lock count is changed with `lock xadd`.
- `ReDim`, `Erase` and assignment take the array by changing the count from 0
  to DEAD in one compare-and-exchange; if that fails, error 10. Then they
  replace the variable's pointer and retire the old block (section 4.9.3).
- A thread that wants to lock loads the pointer, increments the count, and
  checks the result. If DEAD is set, it decrements, loads the pointer again
  and retries. Once its increment went in without DEAD, no one can free the
  block until it decrements.

Cost of a lock: single-thread mode `inc` and `dec`; many-thread mode two
`lock xadd` and a test. Many threads locking the same array fight over one
cache line; section 2.9 sets a rule for the compiler's own source, and section
10 lists the measurement.

#### 4.5.7 Arrays and threads

Element reads and writes in a shared array are loads and stores of the
element type (strings and variants as in sections 4.3.5 and 4.4.4). A pointer
loaded from an element (a string, object, array) is loaded with `load atomic
unordered`, never a plain load: LLVM may load a racing plain load twice and
use the length from one block and the text from another (RS13). On x86-64 it
is the same instruction. Every array element and every `ByRef` parameter's
target is treated as a possibly shared place in many-thread mode, and the
record copy and clear routines follow the same rules. The descriptor pointer
is replaced only as in 4.5.6, and the old block is retired with its elements,
so a thread reading elements of the old block reads valid memory (perhaps old
values: a wrong answer, not a crash).

#### 4.5.8 Tests

V3 and CONTROL-AND-SOURCE.md C2 become a gate: lock errors for every way
listed, `ReDim Preserve` error 9 cases, `Erase` of fixed and dynamic arrays,
the column-major strides (`VarPtr` differences), `A(1) = G()`. UBE-only gates:
bounds beyond 2^31 (`ReDim A(3000000000 To 3000000002)`), 60 dimensions, and a
stress test where one thread `ReDim`s a shared array in a loop while others
pass its elements `ByRef` (expected: some error 10s, never a crash).

### 4.6 `Type` records

#### 4.6.1 What VB6 does (V1)

VB6 aligns each field to its natural alignment but never more than 4 bytes (a
`Double` after a `Byte` is at offset 4). A nested record is aligned to the
largest alignment inside it. The size is rounded up to the largest alignment
(`LenB` of `Byte`, `Double` is 12). `Len` is the sum of the fields' sizes with
no padding (`String`, `Object` and a dynamic array count 4, `String * n`
counts n, `Variant` 16). `String * 3` is stored as 6 bytes of UTF-16 with no
alignment (after a `Byte` it starts at offset 1). An array of records has a
stride of `LenB`.

#### 4.6.2 Layout

**Question.** VB6's 4-byte limit, or the x64 natural alignment of 8? A Windows
API record on 64-bit Windows uses C layout: an 8-byte field is at a multiple
of 8. A 4-byte limit would put such fields at wrong offsets, and every 64-bit
API record with a pointer after a 4-byte field would be read wrongly. 64-bit
VBA aligns to 8 for the same reason.

**Decided: each field at a multiple of its natural alignment** (at most 8; a
`Variant` 16), in declaration order, the size rounded up to the largest
alignment. This is exactly the x64 C layout, so a record without strings is
handed to a `Declare` procedure in place, by address, with no copy (fixing
"a `Type` is handed to a library as a copy made for the call",
`compiler/Roadmap.md`).

| Field kind | Size | Alignment |
|---|---|---|
| `Byte` | 1 | 1 |
| `Boolean`, `Integer` | 2 | 2 |
| `Long`, `Single` | 4 | 4 |
| `LongLong`, `LongPtr`, `Double`, `Currency`, `Date` | 8 | 8 |
| `String`, object, dynamic array, record link | 8 (pointer) | 8 |
| `String * n` | 2n | 2 (VB6: 1; 2 is the C layout of a UTF-16 array, and text at an odd address is slow to read) |
| fixed array `(…)` of T | count × stride of T | alignment of T |
| `Variant` | 16 | 16 |
| nested `Type` | its `LenB` | its alignment |

What a program can see:

- `LenB` is the real size: `LenB` of (`Byte`, `Double`) is 16, not VB6's 12.
  This is forced by being 64-bit (spec section 4).
- `Len` keeps VB6's numbers: the sum of field sizes without padding, with
  `String`, object and dynamic-array fields counted as 4, `LongPtr` as 8.
  `Len(Record)` is what VB6 programs use as the record length of `Random`
  files (`Open … Len = Len(R)`); keeping VB6's numbers lets a UBE build read
  the files the VB6 build wrote. Code that uses `Len` for an API's size field
  must use `LenB` on 64-bit, exactly as 64-bit VBA requires; such code needs
  changes for 64-bit anyway (its `Long` handles must become `LongPtr`).

#### 4.6.3 Copying and freeing

A record without strings, objects, variants or dynamic arrays is copied with
one block copy. Otherwise the compiler generates two routines per record
type: *copy* (block copy of the plain parts, then each managed field copied as
its kind) and *clear* (each managed field freed). Small records get these
inlined. Arrays of records, `Erase` and generic paths call them through the
record's type descriptor. `R1 = R2` copies field by field, as VB6. There is no
`=` comparison of whole records (spec section 6). A copy or clear that would
free a locked array fails with error 10 first (4.5.6).

`LSet R1 = R2` between records of different types copies raw bytes, as VB6
(measured, RS17: a `Double` 1.5 copied into three `Long` fields gave 0,
1073217536, 0). If either record has managed fields (strings, objects,
variants, dynamic arrays, links), the compiler refuses it at build time; VB6
already refuses it when the fields are `String` (RS17). Records whose fields
are aligned differently on 64-bit than in VB6 give different bytes than VB6;
that follows from the 64-bit layout (spec section 4).

**`Put` and `Get` of a record** never write the memory image. They write
VB6's packed image, field by field, with no padding (RF6,
RUNTIME-ERRORS-FILES.md 3.1): numbers at their declared size, little-endian;
a `String` field as a 2-byte length then its ANSI bytes; a `String * n` field
as n ANSI bytes; a `Variant` field as its 2-byte tag then its value as
RUNTIME-ERRORS-FILES.md 3.1 measures; a dynamic array field with VB6's
descriptor header (the number of dimensions, then per dimension the count and
lower bound) then its elements; a fixed array field as its elements; a nested
record field as its own packed image. `LongLong` and `LongPtr` fields, which
VB6 lacks, are 8 bytes. The exact header bytes for dynamic arrays and
`Variant` arrays are probed before the file statements are built (section
10).

#### 4.6.4 Passing records

- `ByRef` (the only way VB6 allows): the address.
- To a `Declare`: the address, when the record has no `String` or `String * n`
  fields (it is already in C layout). With text fields: the ANSI image of
  section 4.3.6, converted back after the call.
- A record element of an array passed `ByRef` locks the array.

#### 4.6.5 The record type descriptor

One static block per record type with managed fields:

```
+0   u32  LenB
+4   u32  alignment
+8   u32  number of managed fields
+12  u32  reserved
+16  ptr  copy routine
+24  ptr  clear routine
+32  ptr  trace routine (lists the objects it refers to; for the cycle collector)
+40  per managed field: u32 offset, u32 kind
```

#### 4.6.6 Self-referencing types: the proposal for the owner

Spec 3.1 requires a `Type` that contains a field of its own type, directly or
through other types, and leaves the design open. As a value such a record
would be infinitely large, so the field cannot be stored inline. Two honest
ways:

**Which fields need it.** Only a field that contains the record again
*inline*: directly, through a nested record field, or through a fixed-size
array. A field that reaches the record only through a dynamic array
(`Children() As Node`) is already finite: the array is a pointer, and copying
the record copies the array as VB6 copies arrays. Such a field keeps value
semantics and needs no link (RF19).

**A. The field is a counted link (recommended).** Every field that contains
the enclosing record again inline is a *link*: 8 bytes holding a pointer to a
heap box, or null. A link behaves like an object variable of a class that has
only fields:

```vb
Type Node
    Value As Long
    Next As Node          ' a link: Node contains Node
End Type

Dim Head As Node, P As Node
Set Head.Next = New Node          ' creates a box holding an empty Node
Head.Next.Value = 5               ' reads and writes go through the link
If Head.Next.Next Is Nothing Then ...
Set P.Next = Head.Next            ' P.Next and Head.Next now share one box
Head.Next = SomeNode              ' Let: copies SomeNode's value into the box
                                  ' (making the box first if the link is Nothing)
Set Head.Next = Nothing           ' frees the box when nothing else links to it
```

- The box is `[reference count 8 bytes][record type descriptor 8 bytes][the
  record]`, counted like an object, and found by the cycle collector (a
  doubly linked list is a cycle).
- Reading through a link that is `Nothing` is error 91, as for objects.
- Copying a record copies its links, not the chains behind them: after
  `R2 = R1`, both records share the same boxes, and a change through
  `R2.Next` is seen through `R1.Next`. This is new for a VB6 record, whose
  copy is otherwise independent. `Let` on a link copies a record value into
  the box.
- `LenB` counts a link as 8. A record with links cannot be handed to a
  `Declare` procedure (no C layout exists for it); refused at build time.
- Cost: like an object reference, without a dispatch table or
  `Class_Initialize`.

**B. The field is an owned value in a box**, created when first written;
copying a record copies the whole chain behind it. Value semantics, but every
assignment of a list head copies the whole list, and a ring cannot be built.
The earlier design the spec rejected had this property.

A allows lists, trees and graphs, has the known costs of objects, and reuses
`Set`, `New`, `Nothing` and `Is`, which VB6 programmers already use for linked
structures. It decides what `Set`, `New` and `Is` mean on a record field, so
the owner chooses (section 9, Q2).

#### 4.6.7 Tests

V1 becomes a gate. `Len` must equal VB6's values for every type in it. `LenB`
and offsets are checked against the expected x64 values in a table, and
against the C layout of the same structure: a small C file of
`_Static_assert(offsetof(…) == …)` lines that Clang only checks
(`-fsyntax-only`), so no C runtime is involved; it is a test oracle only. An
API test passes records to `GetVersionExW`-style and `GetWindowPlacement`-style
functions and checks the answers.

### 4.7 Objects and classes

#### 4.7.1 What VB6 does (V5, V6, V7)

`Class_Initialize` writes `I`, `Class_Terminate` writes `T` and the object's
number.

| Case | VB6 log |
|---|---|
| `Set o = New C`, then `Set o = Nothing` | `I; made; T1; after nothing`: Terminate runs inside the `Set` statement |
| `o` holds object 1; `Set o = MakeOne(2)` | `I; I; T1`: the new object is made first; the old one ends at the store |
| `MakeOne(3).Ping` | `I; P3; T3; next`: a temporary object ends at the end of its statement |
| Two objects that refer to each other, both variables set to `Nothing` | `I; I;`: no Terminate; VB6 leaks the cycle |
| An object that refers to itself | no Terminate (leaked) |
| A procedure with locals `x, y, z` (declared in that order) | at the end: `T` for `z`, then `y`, then `x` |
| `Erase` of an array of two objects | `T10; T11`: first element first |
| A `Variant` holding an object is given `5` | Terminate runs, error 0, with or without a default member (RF12) |
| A `Class_Terminate` that takes and drops a reference to `Me` | the object is not freed under its own Terminate: a field written after that still reads back (42, RS1). VB6 holds a count while Terminate runs |
| A method of global `G` does `Set G = Nothing` | the object lives until the calling statement ends (RS3) |
| `Class_Terminate` does `Set Keep = Me` | Terminate runs once; `Keep` is not `Nothing`; `Set Keep = Nothing` later runs no Terminate |
| `Class_Terminate` does `Err.Raise 1234` | the releasing statement sees error 40040, "Application-defined or object-defined error" |
| `Class_Initialize` does `Err.Raise 777` | `New` fails with 777; no Terminate; the variable stays `Nothing` |
| `Static n` in a method | one `n` per object |
| A public field of an object passed `ByRef` | the procedure gets a copy; its write does not reach the field |
| Three objects listen with `WithEvents` to one source | `RaiseEvent` calls them in the order they started listening |
| Speed (V5) | `New` + free: 1.05 µs; early-bound method call: 23 ns; late-bound call: 0.9 µs |

#### 4.7.2 Layout of an object

```
+0   ptr  dispatch table of the class (4.7.6)
+8   i64  reference count
+16  u32  flags: TERMINATED, BUFFERED (in the cycle collector's candidate list),
          colour (2 bits, for the collector), UNLOADED (forms, 4.7.11),
          PINNED (ObjPtr was taken, 4.7.10); changed with atomic or/and in
          many-thread mode
+20  u32  reserved
+24  ptr  lock for SyncLock; null until the first SyncLock (4.9.5); reused as the
          pending-release link once the object is being freed (4.7.5)
+32  fields of the class, in declaration order, laid out as a Type (4.6.2);
     then hidden fields: Static variables of methods (one set per object, as measured),
     the event-listener list if the class declares events (4.7.9)
```

A 64-bit count cannot overflow in practice, so no overflow test is made.

#### 4.7.3 `New` and `Class_Initialize`

1. Allocate `32 + field size` bytes (allocator fast path).
2. Zero it, set the dispatch table, count = 1.
3. Call `Class_Initialize` if the class has one.
4. If it fails (`Err.Raise`), free the object *without* calling
   `Class_Terminate` (measured), and `New` fails: the statement follows spec
   3.4, and the target variable keeps its old value.

`Dim o As New C`: the variable starts null. Every use tests it (2
instructions) and runs `New` if it is null. After `Set o = Nothing`, the next
use makes a new object, as VB6 (CONTROL-AND-SOURCE.md S1). In many-thread
mode, for an `As New` variable in a shared place (a global, module variable,
`Static` or field), the creation is done under one runtime lock with a second
test inside it, so two threads never both run `Class_Initialize` for the same
variable (RF21).

#### 4.7.4 Reference counting and `Class_Terminate`

A count change happens where VB6 makes one: storing a reference (`Set`),
copying a `Variant` or array holding objects, passing `ByVal`, and the end of
a temporary, a local, a field or an element. When the count reaches 0:

1. Set TERMINATED and set the count to 1: the release holds one reference
   while Terminate runs. Run `Class_Terminate`, if any, at once, on the
   releasing thread, inside the statement that released the last reference.
   Without the held count, a Terminate that takes and drops a reference to
   `Me` (`Set t = Me: Set t = Nothing`, passing `Me` `ByVal`, `RaiseEvent …
   Me`) would free the object under its own Terminate, and the outer release
   would free it again. VB6 holds a count too (measured, RS1).
2. When Terminate returns, drop the held count. If the result is above 0 (the
   Terminate stored `Me` somewhere), stop: the object lives on, TERMINATED
   stays set, and Terminate never runs again for it. It is freed when its
   count next reaches 0. This is VB6's measured behaviour, without VB6's risk
   of using freed memory.
3. If the result is 0, release the fields (4.7.5) and free the memory. If
   BUFFERED is set, the memory is freed later by the cycle collector instead,
   which still holds a pointer to it.

If `Class_Terminate` cannot even start (its stack check gives error 28), the
release still completes, Terminate is skipped, and error 28 is recorded in
`Err` as for an error inside Terminate (4.7.8).

Timing rules that match the measurements:

- A temporary object is released at the end of the statement that made it.
- A replaced reference is released after the new one is stored.
- Locals are released at the procedure's end in reverse order of declaration;
  the elements of an array first to last; the fields of an object in
  declaration order.
- The `End` statement ends the program at once without running any
  `Class_Terminate` (VB6's documentation says so; to be measured, section
  10). Open files are still closed (section 4.10).

The compiler removes count changes no program can see. A `ByVal` object
argument is *borrowed* (no count up at the call, no count down at the return)
under exactly the rules for strings in 4.3.3: it is a temporary or a plain
local of the caller (not `Static`, not a `CallNew` cell, not a `ByRef`
parameter of the caller), the same variable is not also passed `ByRef` in the
same call (with `Set b = Nothing` in the callee it would be freed, RS2), and
the callee does not assign the parameter. A local that only receives a
reference and passes it on gives the count change to the receiver.

Cost (estimates): single-thread mode, count up: null test + `inc` (2
instructions); count down: `dec` + a branch to the end path (2). Many-thread
mode: the same with `lock`, about 20 cycles each uncontended. Cycle-capable
classes add one flag test on a count down that does not reach 0.

#### 4.7.5 Releasing without recursion

Freeing an object releases its fields, which may free more objects. A list of
a million objects freed from its head would recurse a million levels. So the
release routine keeps a depth count in the thread context. Up to 64 levels it
releases nested objects at once, which gives VB6's order in every ordinary
case. Deeper, it puts the object on the thread's pending-release list, and the
outermost release works through the list in a loop before it returns. The
list is linked through the object itself, so queueing never allocates: the
object's `SyncLock` lock block, if any, is freed first (no thread can hold it,
because `SyncLock` holds a count), and its header slot at +24 becomes the
link. The count word is not used for the link, because another thread's
"count up only if not 0" would read it (RS18). Only
beyond 64 nested levels does the order of Terminates differ from depth-first.
VB6 releases nested objects by recursion, so a deep enough chain must exhaust
its stack; what it does then was not measured (section 10).

#### 4.7.6 Calling methods: early and late binding, `Implements`

VB6 has no inheritance. A variable `As Class1` holds a `Class1`, or an object
of a class with `Implements Class1`. A variable `As Object` (or a `Variant`)
holds any object and is called by name at run time.

The dispatch table of a class:

```
 -8 × (k + 1)  ptr  method block for polymorphic interface number k, or null
 ...
 +0   ptr  class descriptor (name, size, default member, member table, type info)
 +8   ptr  destroy routine (releases the fields)
 +16  ptr  Invoke routine (late binding)
 +24  ptr  trace routine (the cycle collector)
 +32  ...  the class's own public members, in declaration order
```

A *polymorphic interface* is a class that some other class names in
`Implements`; P6 numbers them k = 0, 1, 2, … The table has one entry per
polymorphic interface on its negative side, null where the class does not
implement it: (classes) × (polymorphic interfaces) × 8 bytes, a few kilobytes
for a large program.

Three kinds of call, chosen by the compiler:

1. **Direct call.** The variable's class is not a polymorphic interface, so
   only that class can be behind it: `x.Method(a)` is a plain call of
   `Class1.Method(ctx, x, a)`, which LLVM can inline. A public field read is a
   plain load. Target: under 3 ns (VB6: 23 ns).
2. **Interface call.** The variable's class is polymorphic interface k:
   `t = [x]; b = [t - 8(k+1)]; call [b + 8m]`, three loads and an indirect
   call. `Set i = obj` checks that the entry is not null, else error 13, as
   VB6; `TypeOf obj Is I` tests the same entry.
3. **Late call** (`Object`, `Variant`). Member names have program-wide numbers
   (P7b). The call site passes the number, the call kind (method, Get, Let,
   Set), the arguments as an array of `Variant`s, and a place for the result
   to the class's generated `Invoke` routine: a `switch` on the number that
   converts the arguments with VB6's rules, calls the member and packs the
   result. An unknown member is error 438. Named arguments map to positions in
   the same routine. `CallByName` turns text into the number with one hash
   lookup. Target: about 30 instructions plus conversions (VB6: 0.9 µs).

Public fields are reached directly in an early call, and through generated
Get/Let/Set routines in interface and late calls. A field written as
`obj.Field` or `Me.Field` and passed `ByRef` gets a temporary copy and is not
written back (measured, V7). Late-bound `ByRef` arguments do write back
(4.4.2, RF3).

An object variable holds only UBE objects. COM objects (`CreateObject`) are
not covered by this design (section 9, Q9).

**For Each over an object** (RF4). VB6 walks an object with `For Each`
through its enumerator: the member with `Attribute … VB_UserMemId = -4`,
usually called `NewEnum`. The custom collection idiom is
`Public Function NewEnum() As IUnknown: Set NewEnum = mCol.[_NewEnum]`.
UBE's protocol:

- The class descriptor records the member with `VB_UserMemId = -4`. In late
  calls it is member number -4.
- That member returns an enumerator: an object of a class that implements the
  library interface class `IEnumVariant`, which has one method,
  `Function NextItem(ByRef Item As Variant) As Boolean` (`False` at the end).
  The library's `Collection` returns one from `[_NewEnum]`.
- `IUnknown` is a library interface type that any object reference converts
  to without a check, so `As IUnknown` in the idiom works.
- `For Each x In obj` (also for an object in a `Variant`): get the enumerator
  through member -4 (no such member: error 438; an enumerator that does not
  implement `IEnumVariant`: error 13), then call `NextItem` before each pass,
  assigning the item to `x` with `Set` or `Let` as its type needs. The loop
  holds a count on the enumerator; it is released on every exit.
- `Collection` itself is provided by the library with VB6's behaviour
  (section 8, S8).

#### 4.7.7 Default members

A member with `Attribute … VB_UserMemId = 0` is the default; the class
descriptor records it. Where the compiler knows the class, `Text1 = "abc"`
becomes a call of the default property's Let. In late calls, member number 0
means "the default member". A `Variant` or `Object` beside an operator uses
the default member when the class has one (missing today,
`compiler/Roadmap.md`). Assigning a value follows the measured VB6 rules
(RF12): to a `Variant` holding an object, it always replaces the object, with
or without a default member; to an `Object` variable, it calls the default
member's `Let`, and without a default member it is error 438.

#### 4.7.8 An error inside `Class_Terminate`

Measured: an `Err.Raise` inside `Class_Terminate` (with no handler of its own)
reached the statement that released the object as error 40040. Under spec 3.4
rule 4 a failure belongs to whoever called the procedure; here no statement
called it, a release did. Proposed: by rule 1, `Err` gets VB6's number 40040
and its text, and the `WasError` flag is set; the releasing statement is not
abandoned, because the release has already happened and cannot be undone. The
first draft dropped 40040; there is no spec reason for that (RF17). Whether a
release that has happened should still abandon the rest of its statement is
an owner question (section 9, Q4). A handler inside `Class_Terminate` itself
works as in any procedure (rule 4).

#### 4.7.9 Events: `WithEvents` and `RaiseEvent`

A class that declares events has a hidden field: a pointer to its listener
list, an array of `{listener object, handler table}` entries in the order the
listeners started listening (measured).

- `Set wx = src` on a `WithEvents` variable of object `L`: if `wx` held an
  object, remove `L`'s entry from that object's list; then add an entry for
  `L` to `src`'s list. The entry is not a counted reference to `L`; it is
  removed before `L` is freed (`L`'s destroy routine sets each `WithEvents`
  variable to `Nothing`). So events never create a cycle by themselves.
- The handler table holds, per event of the source class, the address of `L`'s
  `Private Sub wx_EventName`, or null. One `L` with two `WithEvents` variables
  on the same source has two entries.
- `RaiseEvent E(args)`: for each entry present when the raise started, count
  the listener up, call its handler, count it down. A listener removed during
  the raise is skipped (its entry is cleared, and the list compacted after the
  raise). If a handler fails (`Err.Raise` that leaves it), the `RaiseEvent`
  statement fails and later handlers are not called. This is a UBE choice:
  VB6 does not pass the error to `RaiseEvent`; it ended the process at once,
  even under `On Error Resume Next` in `Main` (measured, RF13). It is part of
  owner question Q4.
- In many-thread mode the list is changed under a small lock in the source
  object; the lock is not held while handlers run (the raise works from a copy
  of the entries).

Cost of `RaiseEvent` with no listeners: one load and a test.

#### 4.7.10 Objects that only refer to each other

Spec section 7: objects that only refer to each other are cleaned up. VB6
leaks them (V6).

**Options.** A tracing collector as a backup (today): it must find every
reference on every thread's stack (stack maps, safe points, write barriers),
its pauses grow with the heap, and it was a source of today's problems. Weak
references chosen by the programmer: not VB6, and the spec says cycles are
cleaned up for the programmer. Trial deletion (Bacon and Rajan, "Concurrent
Cycle Collection in Reference Counted Systems", 2001; the synchronous
variant): when an object's count goes down but not to 0, it may now be the
only thing keeping a cycle alive, so it becomes a candidate. Later the
collector subtracts, inside the subgraph reachable from the candidates, every
count that comes from inside that subgraph; objects whose count drops to 0 are
referenced only from inside: garbage. Stack references are already in the
counts, so it needs no stack maps and no roots, and its work grows with the
candidates' subgraphs, not the heap.

**Decided: trial deletion.** CPython has used the same idea since 2000, with
the same aim of keeping immediate destruction.

- **Which classes can be in a cycle.** P6 builds a graph: class C points to
  class D when a field of C (directly, or inside its records and arrays) can
  hold a D. An `Object`, `Variant` or interface-typed field can hold any
  class. Classes on a cycle of this graph are *cycle-capable*; only their
  objects become candidates. A class whose fields hold only numbers, strings
  and acyclic classes pays nothing. Self-referencing record boxes (4.6.6) are
  treated as cycle-capable classes.
- **Candidates.** On a count down to a value above 0, for a cycle-capable
  object without BUFFERED: set BUFFERED and append the pointer to the
  thread's candidate list. One flag test on the common path. Flags are
  changed with atomic `or`/`and` in many-thread mode, because two threads may
  change different flags of one object at once (RS11). If the candidate list
  cannot grow (out of memory), a collection is run first; if it still cannot
  grow, the object is simply not buffered. It stays alive by its count; a
  cycle through it may then leak, never crash.
- **Pinned objects** (RF10). The VB6 keep-alive idiom stores `ObjPtr(Me)` for
  a timer or callback, keeps the object alive with `Set mSelf = Me` (a cycle
  of one), and revives the pointer later with `CopyMemory`. The collector
  would free it, and the revived pointer would crash. So taking `ObjPtr` of an
  object sets its PINNED flag, and the collector treats a pinned object as
  referenced from outside: never garbage.
- **The collection** uses explicit work stacks: mark grey (subtract internal
  counts), scan (restore counts of anything still referenced from outside,
  colour the rest white), collect white. Each class's generated trace routine
  lists the objects an object refers to. The work stacks are reserved before
  the grey phase starts, sized from the candidate count; if a stack still
  cannot grow, the collection is abandoned and every grey object is
  restored by the scan step (counts put back), so no live object is ever
  freed (RS11).
- **Garbage with `Class_Terminate`.** Recommended (section 9, Q3): each
  garbage object's `Class_Terminate` runs once; then the collector checks the
  set again, frees what is still garbage without running Terminate again, and
  keeps any object a Terminate stored somewhere (as in 4.7.4 step 2). During
  this the collector holds one extra count on each garbage object, so nothing
  is freed under a running Terminate. These Terminates are queued and run
  only at a statement boundary of user code, at the next poll, on a thread
  that holds no `SyncLock` and is not inside the allocator or any runtime
  operation (RS11). Each saves the thread's `Err` and `WasError` flag before
  it runs and restores them after, because it starts inside an unrelated
  statement (RF10).
- **When it runs:** (a) when the candidate count, summed over all threads in
  one global counter, passes a threshold, checked at `New` of a cycle-capable
  class; the threshold starts at 4,096 and is set after each run to twice the
  number of candidates that survived; (b) when an allocation fails, before
  error 7 is given; (c) when a thread ends (its candidates join the global
  list); (d) at program end, after the globals are released. A collection
  processes the candidate lists of every thread. The library may also offer a
  procedure that asks for a collection.
- **Many-thread mode.** The collector changes counts, so no other thread may
  change counts in the subgraph meanwhile. The collecting thread stops the
  other threads at their next poll (4.9.4); threads in native code or waiting
  are already stopped, and wait at their return if the collection is still
  running. The grey, scan and white phases run while they are stopped. All
  threads resume *before* any `Class_Terminate` runs (a Terminate may need a
  lock another thread holds). The final check of the garbage set stops the
  threads once more, briefly.
- **Timing.** An object that is not part of a cycle still ends exactly when
  VB6 would end it. Only objects VB6 would have leaked are touched by the
  collector.

Costs: per count down of a cycle-capable object, a flag test; per collection,
work in proportion to the candidates' subgraphs.

#### 4.7.11 Forms after `Unload`

Spec section 5: after `Unload`, every variable that refers to the form becomes
`Nothing`. The object keeps an UNLOADED flag. A read of a reference whose
static type can hold a form (a form class, `Object`, `Variant`, or an
interface class that some form implements) tests the flag (one load and test)
and treats a flagged object as `Nothing`; the reference itself is dropped the
next time the variable is written or goes out of scope. The form is freed,
and `Form_Terminate` runs, by the ordinary count when the last such variable
lets go.

What follows from spec section 5 (RF7):

- **The predeclared instance.** Each form class has a hidden global variable
  with the class's name (`Form1`), which behaves like `As New`: any use
  creates the form if the variable is `Nothing`, so `Form.Show` always works,
  also after `Unload`. `Unload` sets this variable to `Nothing` at once (it is
  the runtime's own variable), so a form used only through `Form1` gets its
  `Form_Terminate` at `Unload`. In VB6 that needs `Set Form1 = Nothing` after
  `Unload`; the spec's rule makes it automatic. Other variables still holding
  the form postpone `Form_Terminate` until they let go, as in VB6. This is
  recorded for the spec (section 9, Q16).
- **A loaded form keeps the program alive** (`lang-doc/threading.md`), which
  the IDE-added `Main` of spec 3.9 needs: it shows the start form and
  returns. After `Main` returns, the runtime runs the message loop while any
  form is loaded (section 4.10). `DoEvents` is a library procedure that runs
  the message loop once.
- The rest belongs to the forms design (section 8, S10); the object layout
  reserves the flag.

#### 4.7.12 Tests

The logs of V6 and V7 become a gate: the same classes and statements in VB6
and UBE give the same log, line for line, except the three places this design
differs on purpose (cycles collected, the error number from
`Class_Terminate`, resurrection kept safe), which have their own expected UBE
lines in `ube-differences.txt`. UBE-only gates: a ring of 1,000,000 objects
(freed by the collector, no crash), a chain of 10,000,000 objects freed from
the head (no stack overflow), and a stress test where threads swap references
between shared objects while the collector runs.

### 4.8 Locals, frames and the stack

#### 4.8.1 Locals

VB6 (CONTROL-AND-SOURCE.md S1): a local starts empty once, when the procedure
starts; `Dim` does nothing at run time; a `Dim` in a block that never runs
still declares the variable.

- Each local is an LLVM stack slot of its real type (`alloca i32` for a
  `Long`, 16 bytes for a `Variant`, the record's size for a record). LLVM
  keeps plain locals in registers. No 8-byte cells and no atomic accesses to
  locals.
- At entry every local is zeroed once: a `Variant` is `Empty`, a `String` is
  null, a fixed-length string holds zero characters, objects are `Nothing`,
  dynamic arrays are null, fixed arrays and records are zero. For numbers in
  registers this costs nothing.
- At every exit the single cleanup block frees managed locals in reverse
  order of declaration, releases array locks and `SyncLock`s still held, and
  returns (section 3.14.4).
- A local larger than 64 KiB (a big fixed array or record) is allocated from
  the heap at entry and freed at exit. VB6 keeps such locals on the stack and
  gives error 28; UBE allows them. Section 4.8.3 says how no frame grows past
  64 KiB after inlining.
- A local given `ByRef` to `CallNew` lives in a counted heap cell shared by
  both threads (4.9.6).

#### 4.8.2 `Static`

- In a procedure of a standard module: storage in the module's data, named for
  the procedure, shared by all threads (`lang-doc/threading.md`).
- In a method of a class: a hidden field of the object, one per object
  (measured, V7).
- `Static Sub`/`Static Function`: every local is `Static`.
- Zero at program start (module data) or at `New` (objects).

#### 4.8.3 Stack size, error 28 and stack probes

VB6 (RUNTIME-ERRORS-FILES.md section 1): no limit on the number of calls, only
on stack space (1 MiB); when it runs out, error 28, and the program survives.

- Each thread's stack reservation is 8 MiB (main thread: `/stack` at link
  time; workers: `CreateThread` with `STACK_SIZE_PARAM_IS_A_RESERVATION`).
- When a thread starts, the runtime reads the low end of its reservation
  (`GetCurrentThreadStackLimits`) and stores `low end + 256 KiB` as the stack
  limit in the context. It also calls `SetThreadStackGuarantee`, so that a
  failure to commit stack pages near the end still leaves room to report it.
- A thread that UBE did not start (a foreign thread entering through an
  `AddressOf` stub) may have a small stack. Its margin is the smaller of 256
  KiB and a quarter of its reservation, so a thread with a 256 KiB stack does
  not get error 28 on every callback (RS19).
- Every user procedure that calls another, and every one with a frame over 4
  KiB, starts with `cmp rsp, [ctx]` and a branch to a slow path when `rsp` is
  below the limit: 2 instructions. A leaf with a small frame needs no check;
  the margin covers it.
- **Runtime-core procedures have no stack check and no poll** (section 5.2).
  They never recurse without a bound, and their deepest use, together with the
  cleanup paths of 3.14.4 (unlock, leave `SyncLock`, release, destroy), fits
  in a reserved 64 KiB part of the margin. So cleanup can never fail with
  error 28, an array can never stay locked and a lock can never stay held
  (RS8).
- Before a call of a `Declare` procedure, which does not check its stack, the
  caller checks for 64 KiB more than its limit; if that much is not left, the
  call fails with error 28 (RS19).
- The slow path tells a real overflow from a poll request (4.9.4). A real
  overflow records error 28 and returns failed: the call is not made, and the
  caller's statement fails (spec 3.4, measured).
- **No frame grows past 64 KiB.** A large local goes to the heap (4.8.1), but
  inlining can still join frames: measured with Clang 23 at `-O2`, three
  inlined procedures with 40,000-byte locals made a 120,056-byte frame, probed
  by `__chkstk` before any check of ours could run (RS7). So a procedure
  whose own frame is over 4 KiB is marked `noinline`, and every function
  carries `"warn-stack-size"="65536"`; the compiler turns LLVM's warning into
  an internal error (`UBE9xxx`), because by construction it cannot happen
  (that the attribute works was measured, RS7). With frames of at most 64 KiB
  and the margin, a frame's allocation can never jump over the guard page.
- Frames over 4 KiB must touch their pages in order. On Windows LLVM calls
  `__chkstk` for this, which `ube-start.ll` supplies (about 10 instructions).
  This also fixes the link failure at level 0 recorded in
  RUNTIME-ERRORS-FILES.md 1.4.

With 8 MiB and typical frames, UBE allows several times VB6's depth (VB6:
129,419 calls of an empty function).

#### 4.8.4 `GoSub`

Each call of a procedure that uses `GoSub` has a return stack: 8 entries in
the frame, then a heap block that grows by doubling. An entry is the number of
the return site; `Return` pops it and jumps through a `switch`. `Return` with
an empty stack is error 3 ("Return without GoSub"). When the stack cannot
grow, error 7, as VB6 native code (which reached 124 million levels before
error 7). The stack is freed with the frame.

#### 4.8.5 `ByRef`

- A `ByRef` parameter is a pointer to the caller's storage. Two parameters may
  point to the same variable; writes are seen at once through both (V8).
- An expression (not a variable) passed `ByRef` passes a temporary (spec
  section 6).
- An array element (or a field of one) passed `ByRef` locks the array for the
  call.
- A field of an object written with a qualifier (`obj.Pub`, `Me.Pub`), or a
  property, passed `ByRef` passes a temporary that is not written back (V7).
- Inside a class or form, a field written *without* a qualifier (`mCount`,
  `Pub`) and passed `ByRef` is passed by address: the callee's writes reach
  the field (measured, RF1). So `Swap mA, mB` inside a class works as in VB6.
  The method holds a count on `Me` for the call, so the object cannot be
  freed while the pointer into it is in use.
- A variable of a declared type passed to `ByRef … As Variant` passes a
  reference `Variant` (4.4.2).
- A field of a record that is itself a local, module or `Static` variable is
  passed by address.

The pointer is always valid for the call: the caller's locals outlive the
call, module data lives for the program, array data is locked, an object's
field is kept alive by the count on the object, and nothing else is passed by
address.

#### 4.8.6 Tests

RUNTIME-ERRORS-FILES.md section 1 becomes a gate: the four recursive
procedures reach error 28, the handler catches it, the program goes on, and
the depth is at least VB6's. The `Dim` gate of S1, the `Static` per object
probe (V7), the `ByRef` aliasing probe (V8) and a `GoSub` depth probe complete
it. A frame of 1 MiB of locals must work at level 0.

### 4.9 Threads

#### 4.9.1 What belongs to one thread

Per thread (in the context): `Err` and its fields, the `WasError` flag,
`Err.LastDllError`, the allocator cache, the candidate list, the
pending-release list, the retired-block list, the stop request.

Per call (in the frame): the `On Error` setting, whether a handler is running,
the statement that failed (for `Resume`), the `GoSub` stack.

Shared by the program, guarded by the runtime's own locks: the numbered-file
table, `Rnd`'s state, the cycle collector's global list, the thread table. The
runtime never holds one of its locks while program code runs or while it waits
in the OS (`lang-doc/threading.md`, "Rules for the runtime").

#### 4.9.2 What reference counting costs under threads

In many-thread mode every object count change is a `lock`-prefixed
instruction, about 20 cycles uncontended against 1. The compiler keeps this
down by removing count changes (borrowed arguments, moved references).
Strings have no counts (4.3.3). The benchmark of section 7.1 measures both
modes.

#### 4.9.3 Deferred freeing

**Problem.** Thread A loads a pointer from a shared variable; thread B stores
a new value and frees the old block; A then reads freed memory. This is the
classic race of every memory-managed runtime without a tracing collector, and
`lang-doc/threading.md` requires that it never crashes.

**Decided: quiescent-state-based reclamation** (an epoch scheme), in
many-thread mode only:

- A global epoch counter. Each thread's context holds the epoch it last saw.
- A block removed from a shared place (old string, old array block, old
  `Variant` contents, freed object memory) is not freed. It is pushed on the
  thread's retired list with the current epoch.
- At a poll, a thread that was asked to report copies the global epoch into
  its context. A thread in native code or waiting counts as having reported,
  but only when it entered native code from *user* code (a `Declare` call or
  a library wait written in user-visible UBE). A native call made inside a
  runtime operation (the allocator's `VirtualAlloc`, a conversion's
  `WideCharToMultiByte`) does not mark the thread as in native code, because
  the runtime operation may hold pointers into shared blocks (RS4).
- When all threads have reported epoch e, every block retired before e is
  freed, together with the elements of retired array blocks (4.5.4). The
  thread whose retired list grows past a limit starts the next epoch.

Why it is enough: a thread reports only at a poll in user code, and user code
never keeps a pointer loaded from a shared place across a poll. Such a
pointer is used within its statement, and before any user code can run it is
copied (strings), counted (objects, with "count up only if not 0", so an
object whose count reached 0 in another thread is read as `Nothing`: a wrong
answer, not a resurrection), or locked (arrays); this is the operand rule of
3.14.5. Polls are at backward jumps and at the entry of user procedures. The
first draft let the allocator's own stack check double as a poll, which could
free the source block of a copy in progress; runtime-core procedures
therefore have no stack check and no poll (4.8.3, RS4). Loads of pointers
from shared places use `load atomic unordered` (4.5.7, RS13).

A thread that never reaches a poll for a long time holds back every other
thread's retired blocks. That can only be a thread inside one long runtime
operation (bounded by its size) or a thread blocked in native code, which
counts as reported. A user-code loop always polls at its backward jump.

Cost: retiring is a push on a thread-local list (about 5 instructions).
Single-thread mode frees at once.

#### 4.9.4 Polls and stopping the other threads

In many-thread mode the runtime sometimes needs every thread to stop or report
(the cycle collector, the epoch, later the IDE's "Break"). Every user
procedure entry already compares `rsp` with the stack limit (4.8.3). Every
backward jump in user code carries the same 2-instruction check: loop
back-edges, and `GoTo`, `Resume`, `GoSub`/`Return` and `On … GoTo` that jump
backwards (RS9).

The handshake (decided; the first draft had races, RS9):

- Each thread's context has a **state word** (running, in native code,
  stopped) and a **request word**. Both are changed only with locked
  instructions (`xchg` or `lock cmpxchg`). Plain stores are not enough: x86
  may let a later load pass an earlier store, so a thread could enter native
  code while the stopper reads "running" (a Dekker race). Each change costs
  about 20 cycles, so a `Declare` call in many-thread mode costs about 40
  cycles more than in single-thread mode.
- **Asking.** The requester sets the request word, then writes the highest
  address into the thread's stack limit. The next check fails.
- **The slow path** first restores the real stack limit, then reads the
  request word again, and only then acts on it. A request that arrives while
  the limit is being restored is therefore never lost. The slow path calls
  nothing before the limit is restored, so it cannot re-enter itself.
- **One stopper at a time.** A single global stop lock is taken by whoever
  wants to stop the others (the collector, the epoch, `CallNew`, the IDE). A
  thread that waits for the stop lock marks itself stopped, so two stoppers
  never wait for each other.
- **`CallNew` during a stop** waits until the stop is over before it starts
  the new thread.
- **Native code.** A thread entering a `Declare` procedure or an OS wait from
  user code switches its state to "in native code"; on return it switches
  back with a compare-and-exchange, and if a stop is in force it waits before
  it touches UBE values. `AddressOf` stubs make the opposite switch (5.1).

The same polls will let the IDE pause a running program at a statement
boundary.

#### 4.9.5 `SyncLock`

The rules are in `lang-doc/threading.md`. The mechanism:

- An object's lock is made on its first `SyncLock`; its pointer is installed
  in the header with one compare-and-exchange (of two racing threads, one
  wins; the other frees its copy).
- The lock: a Windows `SRWLOCK` (8 bytes, no set-up or tear-down call), the
  owning thread's number and a depth count, so the owner can enter again.
- Entering: count the object up (it must not be freed while locked or waited
  on), then acquire (one compare-and-exchange when free). Leaving: depth down;
  at 0 release the `SRWLOCK`; count the object down.
- The leaving code is on every exit path of the block, in the same cleanup
  chain as array locks.
- `SyncLock Nothing` is error 91, and the block is skipped (spec 3.4).
- The lock is freed with the object.

Cost uncontended: one atomic instruction in, one out, plus the two count
changes.

#### 4.9.6 `CallNew` arguments

- `ByVal` arguments are copied (strings, arrays, records) or counted (objects)
  on the starting thread before the worker starts.
- A `ByRef` argument that is a local of the procedure running `CallNew` is
  stored in a counted heap cell instead of the frame, from the start of that
  procedure. Both threads use the cell; it is freed when both have let go.
  This keeps `lang-doc/threading.md`'s promise that the variable stays valid
  after the starting procedure returns.
- A `ByRef` argument that is a global, module or `Static` variable is passed
  by address; it lives for the whole program.
- A `ByRef` argument that is itself a `ByRef` parameter, an array element or a
  field cannot be kept valid after the caller returns without copying. The
  proposal is to refuse it at build time (section 9, Q5).

#### 4.9.7 Tests

Threads have no VB6 reference. Gates: stress tests in which threads write
shared `String`, `Variant`, array and object variables without locks for a
fixed time, while other threads read, copy, `ReDim` and pass them `ByRef`.
Pass: no crash, no leak at program end (allocator counters), every value read
is a whole value some thread wrote. Run with the allocator's checking mode
(5.3).

### 4.10 Program start and end

1. Process entry (`UbeStart` in `ube-start.ll`): main context, stack limit,
   CPU check (the program ends with a diagnostic on a processor without
   `cmpxchg16b`).
2. Module data is zero already (the executable's zero-filled data section);
   `Static` variables likewise.
3. `Main` runs. Its result is kept.
4. While any form is loaded, the runtime runs the message loop
   (`lang-doc/threading.md`: a loaded form keeps the program alive; RF7).
5. The program waits for every worker (`lang-doc/threading.md`).
6. Global and module variables are released, module by module in reverse
   project order, each in reverse declaration order. This is when VB6 runs the
   `Class_Terminate` of objects held in globals. VB6's own order does not
   follow a simple rule: measured T32, T21, T22, T31, then the source object
   (RF14). UBE's order is defined here and recorded for the spec (section 9,
   Q16). New `AddressOf` callbacks after this step return 0 at once (a
   Terminate here may send `WM_DESTROY` and get callbacks synchronously, so
   they are allowed until this step ends; RS10).
7. A last cycle collection.
8. Every numbered file still open is flushed and closed
   (RUNTIME-ERRORS-FILES.md section 2: VB6 closes them; the exit status is
   `Main`'s result).
9. `ExitProcess` with `Main`'s result.

`End` jumps to step 8 at once (no `Class_Terminate`, as VB6 documents). It does
not stop the other threads: `ExitProcess` ends them as the process ends, and
`lang-doc/threading.md` says a thread is never stopped by force while the
program goes on (RF24). A file another thread is writing at that moment (its
lock is held inside `WriteFile`) is skipped, not waited for; what the OS has
already received stays written (RS19).

---

## 5. The library and the operating-system layer

### 5.1 What must be below UBE, and where it lives

**Question.** What cannot be written in UBE?

Only what runs before a UBE procedure can run, or what LLVM's own output calls
by a fixed name:

| Piece | Why it cannot be UBE | Size (estimate) |
|---|---|---|
| Process entry `UbeStart` | Runs before there is a thread context. Sets up the main thread's context and stack limit, checks the CPU for the 16-byte atomic instructions of 4.4.4, calls `Main`, runs the end sequence (4.10), calls `ExitProcess`. | about 40 lines of LLVM text |
| Thread entry stub | `CreateThread` calls it with the OS convention; it builds the worker's context and calls the entry procedure. | about 20 lines |
| `AddressOf` entry stubs | Foreign code calls them without a context; each fetches it from the OS thread-local slot (making one for a thread UBE did not start), switches the thread's state, calls the procedure, drops failures (duties below). | about 30 lines each, one per procedure named by `AddressOf` |
| `memcpy`, `memmove`, `memset`, `memcmp` | LLVM emits calls to these names by itself. Written in UBE, the compiler would turn their loops back into calls to themselves. | `rep movsb`/`rep stosb` with a vector path for short sizes; about 60 lines with inline assembly |
| `__chkstk` | LLVM's Windows stack probe for frames over 4 KiB (4.8.3). | about 10 instructions |
| `_fltused` | lld-link refuses a program with floating point without this symbol (L2). | one line |

**Where they live (decided).** They are written by the compiler, from the
compiler module `StartCode` in `compiler\src\`, into `ube-start.ll` in the
build folder at every build (section 2.11); `AddressOf` stubs go into the
module of the procedure they call. `ube-start.ll` is compiled to a plain
object with the `"no-builtins"` attribute and linked like the rest. So the
runtime is one statement: **everything is UBE source in `std-lib\`, except
these pieces, which are ordinary code inside the compiler.** Nothing below UBE
is checked in as a file, and nothing is assembled by a script.

**The duties of an `AddressOf` stub** (RS10):

1. Find the thread's context in the OS thread-local slot. For a thread UBE
   did not start, make one, register it with `FlsAlloc`'s thread-exit
   callback so the context and its heap pages are handed back when the thread
   ends, and set its stack margin (4.8.3). If the context cannot be
   allocated, use one static fallback context (calls through it are
   serialised by a lock) rather than fail.
2. Switch the thread state from "in native code" to "running"; if a stop is
   in force, wait (4.9.4). Switch back before returning.
3. After program end step 6 (4.10), return 0 without calling anything.
4. Arguments. A procedure named by `AddressOf` may take numbers, `LongPtr`,
   `Boolean`, records without managed fields (by address), and `ByRef` to
   those, passed as they are. A `ByVal … As String` parameter is treated as a
   foreign BSTR and copied into a UBE block at entry. Parameters of object,
   `Variant`, array, or record-with-managed-fields type are refused at build
   time with a diagnostic: foreign code cannot hand over a UBE object or
   block, and freeing what it hands over would fault. This refusal is
   recorded for the spec (section 9, Q16).
5. The allocator checks a segment's magic number before it frees a block, so
   a foreign pointer that reaches a free by mistake is reported, not freed.

Everything else is UBE source in the standard library, with two kinds of help
from the compiler:

- **`Intrinsic` procedures** (spec 3.3) for what the language cannot say:
  load and store of a given width at an address, atomic exchange,
  compare-and-exchange (8 and 16 bytes), fetch-and-add, fences, `pause`, the
  stack pointer, a call through an address, reading the thread context
  (section 3.15).
- **`Declare`** for the operating system. The runtime calls `kernel32` with
  ordinary `Declare` statements, as any VB6 program can.

### 5.2 Library rules

**The runtime core.** The allocator and the code it depends on cannot use
strings, arrays, `Variant`s or objects: they would allocate while allocating.
Such modules are marked as runtime core with a module attribute (`Attribute
UBE_RuntimeCore = True`, hidden like VB6's own `Attribute` lines). The
compiler checks that a runtime-core module uses only numbers, `LongPtr`
addresses, records of those, and other runtime-core modules, and that it
contains no operation that allocates. This turns a whole class of hangs and
crashes into build errors. Runtime-core procedures get no stack check at
entry and no polls (4.8.3, 4.9.3), and their `Declare` calls do not mark the
thread as in native code.

| Runtime core (no managed values) | Ordinary library (UBE with every feature) |
|---|---|
| allocator, page and segment management | string functions (`Mid`, `InStr`, `Replace`, …) |
| string, array and object block primitives (allocate, free, copy text) | conversions, formatting, parsing |
| reference-count slow paths, pending-release list | `Variant` operators |
| cycle collector | numbered files, `Print #`, `Input #` |
| epochs and retired lists | `Err` members and VB6's error texts |
| thread start, polls, the `SyncLock` lock | `Collection` and the other VB6 objects |
| the OS layer for memory and threads | `ThreadPrimitives` (the public thread procedures) |

**A library procedure never clears its caller's `Err`** (decided). VB6's
built-in functions do not touch `Err` unless they fail. UBE's library is UBE
code, and in UBE an `On Error` statement clears `Err` (spec 3.4). So a library
procedure that handles an error inside itself saves the caller's `Err` and
`WasError` flag first and restores them before it returns, unless it reports
a failure of its own. This keeps VB6's behaviour for users, and it is what
makes the compiler's error check of section 2.10 sound. Tested by a gate that
sets `Err`, calls every library procedure that handles errors inside, and
checks that `Err` is unchanged.

**`OperatorRules`** lives in `std-lib\src\portable\OperatorRules.bas` and is
written within the shared-source profile (section 3.9), because the compiler
lists the same file.

**`CompilerSupport`** holds the runtime entry points the compiler calls by
role (section 3.15).

### 5.3 The allocator

**Options.** `HeapAlloc` on the process heap (Windows' low-fragmentation
heap): no code to write, robust, but about 40-80 ns per allocate-and-free pair
(estimate), a call into `ntdll` each time, no cheap way to know a block's
capacity, and different on every OS. Or UBE's own allocator, of the kind of
`mimalloc` (Microsoft Research, 2019): per-thread pages of same-size blocks, a
free list per page, frees from other threads on a separate atomic list; the
common path is about 10 instructions with no atomic instruction.

**Decided: UBE's own.** Strings, records and objects are allocated and freed
constantly; VB6 spent 1 µs on `New` plus free (V5). The allocator also gives
what the rest of the design needs: the capacity of a string or array block
(its size class), 16-byte alignment, a checking mode for tests, and one design
for every OS (the OS only supplies pages). `HeapAlloc` stays as the measured
baseline: the allocator's gate must beat it.

- **Segments**: 4 MiB of address space, reserved with `VirtualAlloc`, aligned
  to 4 MiB, committed 64 KiB at a time. A block's segment is found by masking
  its address; the segment header gives its page and size class. No header per
  block.
- **Size classes**: 16-byte steps up to 128 bytes, then four classes per
  doubling up to 128 KiB. A block from 128 KiB to 2 MiB takes whole pages of a
  segment; above that, its own `VirtualAlloc`.
- **Per thread**: each thread has a heap (pointer in its context) with one
  current page per size class. Allocate: pop the page's free list (about 6
  instructions); when empty, take the page's local-free list, then the remote
  list, then a fresh page.
- **Free**: find the page by masking. Same thread: push on its local-free
  list. Other thread: push on the page's remote list with one
  compare-and-exchange. In single-thread mode the remote path does not exist.
- **Threads ending**: a thread's pages go to an abandoned list; another thread
  adopts a page when it frees into it or needs one.
- **Out of memory**: when the OS refuses memory, the allocator frees the
  retired lists that are due, asks for a cycle collection, and tries once
  more; then the operation fails with error 7 (strings: error 14), as
  `lang-doc/managed-memory.md` requires. Recording the error never needs
  memory (section 3.14.3).
- **Checking mode** (for test gates, chosen at build time): freed blocks are
  filled with a pattern that is checked when they are handed out again; a
  guard word after each block; no reuse of memory for a while after a free. A
  use of freed memory becomes a failed gate instead of a silent error.
- **Counters**: blocks and bytes in use per size class, so a gate can check
  that a program ends with nothing left.

### 5.4 The operating-system layer

Windows (first target) uses `kernel32.dll` for memory, threads and files:
`VirtualAlloc`, `VirtualFree`;
`CreateThread`, `ExitThread`, `GetCurrentThreadStackLimits`, `TlsAlloc`,
`TlsGetValue`, `TlsSetValue`; `AcquireSRWLockExclusive`,
`ReleaseSRWLockExclusive`, `SleepConditionVariableSRW`,
`WakeAllConditionVariable`, `WaitForSingleObject`, `CloseHandle`;
`WideCharToMultiByte`, `MultiByteToWideChar`, `GetACP`; the file functions;
`GetLastError`; `GetCommandLineW`; `ExitProcess`. `WaitOnAddress` would be
lighter for waiting, but it is exported by an API-set DLL rather than
`kernel32`, so it is left out unless a measurement shows it is needed.
This needs Windows 8 or later (`GetCurrentThreadStackLimits`); 64-bit Windows
8.1 and later also require the `cmpxchg16b` instruction. `FlsAlloc` (for
foreign threads, 5.1) is in `kernel32` too.

**Locale-dependent conversions come from `oleaut32.dll`** (decided, RF8). VB6
does `CStr`, `CDbl`, `CDate`, `Format`, date parsing and `Option Compare Text` through `oleaut32` with the user's locale.
"`kernel32` only" would mean re-implementing all of that, with a probe per
function, and still risking small differences. `oleaut32` is part of Windows,
not a third-party dependency, and `Dependencies.md` does not forbid it. So on
Windows the library calls the same `oleaut32` routines VB6 calls
(`VarBstrFromR8`, `VarR8FromStr`, `VarDateFromStr`, `VarFormat`,
`VarBstrCmp` and their kin), converting between UBE's layouts and theirs at
the call (UBE's 16-byte `Variant` to the 24-byte Windows `VARIANT` where one
is needed). `oleaut32` is linked through an import library (2.11) and is also
used for BSTRs at the `Declare` boundary (4.3.6). A port re-implements these
routines, checked by the same probes.

**ANSI conversions.** `Asc`, `Chr`, `AscB`, `ChrB`, `StrConv` (`vbFromUnicode`,
`vbUnicode`), `LenB` of converted text, and the file statements use the
system's ANSI code page (`CP_ACP`) through `WideCharToMultiByte` and
`MultiByteToWideChar`, as VB6 does; `AscW` and `ChrW` do not convert. Each
function gets probes with characters from the upper half of the code page
and characters with no ANSI form.

**A program's own `Declare` statements are bound when first called**, as in
VB6: `LoadLibraryW` and `GetProcAddress` at the first call, cached after. A
missing DLL is error 48 (or 53 when the file is not found) and a missing
entry point is error 453, both catchable, as in VB6 (RF2). The program starts
even if a DLL it may never call is missing. Declares of `msvbvm60.dll`, which
cannot load into a 64-bit process, are an owner question (section 9, Q12).

Each OS facility sits behind a small UBE module with a fixed set of procedures
(memory pages, threads and the thread-local slot, locks and waiting, text
conversion, files, process). A port replaces these modules only:

- Linux: `mmap`/`munmap`, `clone` or `pthread`, `futex`; the thread's stack
  bounds are known because UBE creates the threads (the main thread's from
  `getrlimit` and the process start).
- macOS: the system library (`libSystem`) is the only supported way to call
  the OS there; it is the OS facility, not a C runtime dependency in the sense
  of `Dependencies.md`.
- The "ANSI code page" on these systems is not settled (section 10).

No C runtime is used on any OS. Nothing in this design needs one.

How the library project names per-target modules is a project-file detail
decided when the second target is added; until then the library has only the
Windows layer.

### 5.5 Files and the code page

`Print #`, `Write #`, `Input #`, `Line Input #`, `Put` and `Get` of text
convert between UTF-16 and the ANSI code page (`CP_ACP`), as VB6
(RUNTIME-ERRORS-FILES.md 3.3). Binary `Get` into a `String` reads bytes and
converts them; `Get` into a `Byte` array does not convert. `Put` and `Get` of
a record use VB6's packed image, never the memory image (4.6.3, RF6).

---

## 6. Testing, including the VB6 comparison suite

### 6.1 Three kinds of test, and the build chain

The build chain builds and verifies the compiler (section 2.5). It runs no
other tests: it must "just work" for a person who only wants the compiler.
Tests are separate and written in PowerShell, as the root `CLAUDE.md` allows:

1. **Bootstrap gates**: "seed builds", "project lists agree" (2.12), "shared
   source profile" (2.9), "Whole agrees" (2.8), "internal errors" (2.10) and
   "chain" (2.5). They run when anything in `bootstrap\`, `compiler\` or
   `std-lib\` changes.
2. **Compiler and runtime gates**: each a folder with `check.ps1`, run by
   `run-gates` (only the gates a change can affect, each of them whole). They
   use `bootstrap\bin\UBE.exe`, or a compiler given on the command line (the
   seed, during the transition of section 8). Each builds small programs in a
   temporary folder and checks results.
3. **The VB6 comparison suite** (6.2).

Every crash found by any test gets its own small regression test that crashed
before the fix (root `CLAUDE.md`).

### 6.2 The VB6 comparison suite

**Purpose.** Run the same program through VB6 and through UBE and require the
same answers, except where `language-spec.md` says UBE differs.

**Layout**, under `compiler\vb6-measurements\`, which already holds the
written findings:

```text
compiler\vb6-measurements\
  probes\
    ProbeOutput.bas              shared: R "name", value  -> one line "name=value"
    numbers\overflow-integer\
      Probe.vbp                  for VB6
      Probe.UBE                  for UBE (same source list)
      Main.bas                   Sub Main; each test in its own procedure
      vb6-native.txt             recorded output of the VB6 native build
      vb6-pcode.txt              recorded output of the VB6 P-code build
      ube-differences.txt        lines where UBE must differ: name, UBE value, spec section
  run-probes.ps1
```

**How a probe is written.**

- `Sub Main`, valid VB6, writing one `name=value` line per observation to the
  file named on its command line, through `ProbeOutput.bas`.
- Every test procedure sets `On Error Resume Next` (or `On Error GoTo`) and
  records `Err.Number` after each statement it tests. Without that, VB6 would
  stop at the first error with a message box, and the probe could not run
  unattended.
- A value that depends on the machine's locale is written with the prefix
  `locale:`. The recorded file names the locale it was recorded in.
- Pointer values are written only as differences or comparisons (`StrPtr(a) =
  StrPtr(b)`), never as numbers.

**How it runs.**

- `run-probes.ps1 -Record` (needs VB6): builds each probe twice with
  `VB6.EXE /make` (native and P-code; the `.vbp` setting is switched in a copy
  in a temporary folder), runs both, and writes `vb6-native.txt` and
  `vb6-pcode.txt`.
- Every probe run, VB6's or UBE's, has a time limit (default 60 s). Its
  outcome is one of: output, "crashed" (with the exit code) or "timed out".
  Some VB6 behaviours end the process (RF13), so "crashed" is a recorded VB6
  result like any other; for UBE, "crashed" or "timed out" always fails the
  probe (RB13).
- `run-probes.ps1` (needs only UBE): builds each probe with UBE at levels 0
  and 2, runs it, and compares each line with the VB6 record, with
  `ube-differences.txt` applied. `locale:` lines are compared only when the
  machine's locale is the recorded one. Any other difference fails the probe.
- A line in `ube-differences.txt` must name a section of `language-spec.md`;
  a difference without one is not allowed.
- **Where VB6 native and P-code disagree**, the line is marked "split" in the
  record. The spec decides each split, as section 3.13 did for the order of
  evaluation; the recommended default for splits the spec has not decided is
  the P-code result (section 9, Q8). Until the owner answers, a split line
  fails with the message "VB6 builds disagree; the spec must decide", so no
  split is silently accepted.
- The recorded outputs are checked in, so the suite runs on a machine without
  VB6. The measurement `.md` files point to the probes that prove them.

**What belongs in it.** Every finding in the measurement documents becomes a
probe. Every VB6 statement, operator and library function gets probes as it is
built. A bug fixed against VB6 behaviour adds the probe that showed it. The V1
to V8 probes of Appendix A become probes here.

**Why a `Probe.UBE` per probe.** Today UBE reads only `.UBE` project files
(`project-files.md`: reading `.vbp` is "Not built"). When UBE learns to read a
`.vbp`, the `Probe.UBE` files can go.

The largest comparison runs in the chain itself: generation 1 (the compiler's
source run as VB6 code) against generation 2 (the same source run as UBE
code).

### 6.3 Gates

| Gate | Checks | Against | Section |
|---|---|---|---|
| seed builds | VB6 `/make` of the bootstrap; console, large-address-aware | VB6 | 2.6 |
| project lists agree | `.vbp` and `Compiler.UBE` name the same shared files in the same order | — | 2.12 |
| shared source profile | forbidden words, non-ASCII bytes, LF-only lines | the profile | 2.9 |
| Whole agrees | every `Whole` operation, edge values and 10,000 pairs | VB6 `Decimal` | 2.8 |
| internal errors | `/testfault` in each phase, VB6 and UBE build: exit code 3, no output | rule of 2.10 | 2.10 |
| chain | seed, generations 1-3, byte identity, negative control, times | itself | 2.5 |
| finding the root and LLVM | no root, `/root`, LLVM missing, wrong LLVM version, second DLL | rules of 2.11 | 2.11 |
| determinism | schedule test (reverse order, one worker); the same project in two differently named folders at levels 0 and 2 | itself | 3.17 |
| frame size | inlined large locals never make a frame over 64 KiB; `warn-stack-size` fires as an internal error on a forced case | rule | 4.8.3 |
| floating-point folding | `SoftFloat` results against SSE2 bits, every operator, edge values, 1,000,000 random pairs; the same output from the seed and from UBE | SSE2 | 3.9 |
| callbacks | `AddressOf` from a foreign thread, a small-stack thread, during a stop, after program end step 6 | must not crash | 5.1 |
| Declare binding | missing DLL (48 or 53), missing entry (453), caught by `On Error` | VB6 | 5.4 |
| record files | `Put`/`Get` images of records with every field kind | VB6 | 4.6.3 |
| diagnostics | one source per code: code, line, column | expected values | 3.20 |
| front-end fuzz | cut, swapped, corrupted sources and project files: diagnostics or success, never a crash or hang | must not crash | 3.4.4, 6.5 |
| pass dumps | `/dump:tokens`, `syntax`, `bound`, `lowered` of small sources | expected dumps | 3.13 |
| scanner and `#If` | E8, E12, S2-S8, S11 rules; same answer in `#If` and `Const` | VB6 | 3.3 |
| constants | `EXPRESSIONS.md` summary table in `Const`, `Optional`, `Enum`, statement; E10 | VB6 (spec 3.10, 3.11 rows) | 3.10 |
| agreement | folded constant = inline code = library routine, every operator and kind | itself | 3.9 |
| order and silent errors | E3, E4, E5, E14, C1 traces; one probe per rule of spec 3.4; `Resume`, `WasError`, `Erl`, special places; levels 0 and 2 | spec 3.4, 3.13 | 3.14 |
| debug information | `llvm-pdbutil` contents; `lldb` breakpoint and variable reads | expected | 3.18 |
| numbers | every operator × pair of kinds × values; E9, N2-N6 | VB6, spec 3.10, 3.11 | 4.2 |
| value layout | `Len`, `LenB`, offsets, strides (V1 and more) | VB6 for `Len`; Clang `_Static_assert` for `LenB` and offsets | 4.6 |
| strings | V2 line for line; ANSI round trip through `Declare`; file bytes | VB6 | 4.3 |
| variant bytes | V4 bytes; `Put`/`Get` images; `ByRef … As Variant` | VB6 | 4.4 |
| array locks | V3 and C2 | VB6 | 4.5 |
| object lifetime | V6, V7 logs | VB6, plus UBE's three own lines | 4.7 |
| cycles | rings, self-references, Terminate in garbage, resurrection | UBE rules | 4.7.10 |
| deep structures | 10,000,000-object chain; deeply nested `Variant` arrays | must not crash | 4.1.4 |
| stack | error 28 depth and survival, 1 MiB of locals at level 0, `GoSub` depth | VB6 (depth at least VB6's) | 4.8 |
| thread races | 4.9.7 | must not crash; allocator counters at zero | 4.9 |
| allocator | random allocate and free across threads in checking mode; out of memory under a job-object memory limit gives error 7 | must not crash | 5.3 |
| library keeps `Err` | 5.2 | rule | 5.2 |
| speed | section 7.1, both thread modes | VB6's times | 7.1 |
| self-build time | the chain's times and `/timings` per pass, recorded | section 7.2 budget | 7.2 |

### 6.4 Which gates run

The rule of the owner stands: run only the gates a change can affect
(`run-gates -Since`), and each of them whole. A change in `bootstrap\host\` or
in shared compiler source runs the bootstrap gates; a change in `std-lib\`
runs the runtime gates and the chain.

### 6.5 Never-crash testing

A fuzz driver (PowerShell, or a UBE program once the compiler builds itself)
cuts, swaps and corrupts real source files and project files and runs the
compiler on each. Every run must end with diagnostics or success, never a
crash, never a hang past the time limit. The same driver runs generated
programs with random inputs against the runtime gates in checking mode. Each
crash found becomes a regression test.

---

## 7. Performance targets

### 7.1 Generated code against VB6

Measured on the owner's machine, VB6 native code with default options (V5).
The UBE gate runs the same source and must be no slower than VB6 on any line.
The last column is what this design should reach (estimates).

| Work | VB6 (measured) | UBE target |
|---|---|---|
| `s = s & "x"`, 200,000 times | 1,188 ms | under 5 ms (in-place append) |
| `n = n Xor (i And 255)`, 100,000,000 times | 94 ms | about the same (both are register loops) |
| `d = d + i * 0.5`, 50,000,000 times (`Double`) | 250 ms | about the same; the overflow test per operation must not double it |
| `n = Add1(n)`, 50,000,000 calls of a module function | 62 ms | under 62 ms |
| `Set o = New Class1: o.Id = i`, 2,000,000 times | 2,110 ms | under 150 ms |
| `n = o.Twice(…)`, 20,000,000 early-bound method calls | 468 ms | under 70 ms (direct calls) |
| `n = ob.Twice(…)`, 2,000,000 late-bound calls | 1,828 ms | under 200 ms |
| `v = v + 1`, 20,000,000 times (`Variant`) | 219 ms | under 219 ms |
| `s2 = "abc" & CStr(i And 7)`, 5,000,000 times | 500 ms | under 300 ms |

The benchmark runs in both thread modes, so the price of many-thread mode is
measured, not guessed.

### 7.2 The compiler's own speed

**Measured today** (Appendix A.2 and A.3):

- Today's self-build takes about 55 s for about 25,000 lines: about 450 lines
  a second.
- Today's seed (VB6 native code) compiles today's compiler package in 29.7 s:
  6.4 s until Clang starts, 23.3 s in Clang (M2). Today's UBE-built compiler
  needs 62.1 s for the same: 21.6 s until Clang starts, 40.5 s in Clang (M3).
  Different programs, so this shows only that VB6 native code is no obstacle.
- An older phase breakdown (`CONCURRENCY.md`, a 66 s build): body emission
  33-36 s, declaration and expression checks 17 s, loading 5 s, back end 5 s,
  scanning 3.4 s, parsing 1.9 s.
- Today's compiler's own LLVM text is 30 MB, 685,408 lines, 1,458 functions.
  One Clang process: 3.7 s at level 0, 41.3 s at level 2 (L4).
- Part of today's time is the runtime the compiler runs on (a list walk for
  every string use, byte-by-byte copies, every local an atomic cell); the rest
  is repeated work (declarations bound three times).

**Why a well-designed compiler is much faster** (estimate). A front end's work
is linear in the source: each character scanned once, each token parsed once,
each node bound and lowered once. Compiled code does this at millions of
characters a second per core.

Estimated time for about 1 MB of source (about 25,000 lines), on the owner's
32-thread machine:

| Part | Estimate | Reason |
|---|---|---|
| P0-P5 | 0.05-0.2 s | 1 MB at 10-50 MB/s, on all cores |
| P6, P7b | < 0.05 s | a few thousand symbols; one graph walk |
| P7-P9 | 0.2-0.6 s | about 10 MB of LLVM text, on all cores |
| P10 at level 0 | 0.5-1.5 s wall | about 1.2 s of Clang work for 10 MB, spread over modules; the largest module sets the floor |
| P10 + P11 at level 2 with ThinLTO | 5-15 s wall | about 14 s of LLVM work for 10 MB over 32 threads, plus LTO |
| P11 at level 0 | < 0.5 s | lld-link is fast |

"10 MB of LLVM text" is the least certain number: today's 30 MB is inflated
by atomic cells for every local and by the runtime pasted into every build;
plain locals and per-module objects should halve it or better.

The new compiler plus the parts of the library it compiles is estimated at
100,000 to 130,000 lines (60,000 to 90,000 lines of shared source). The
targets scale with the source.

**The budget** (decided; times on the owner's 32-thread machine, for about
100,000 lines, without the object cache):

| Step | Target | Alarm |
|---|---|---|
| Front end, P0-P9 (`/timings`) | at most 4 s | over 8 s needs an explanation |
| Self-build at level 0 | at most 20 s | |
| Self-build at level 2 (generation 1 builds 2, 2 builds 3) | at most 60 s each | over 180 s: the root `CLAUDE.md` rule; the chain gate fails |
| Seed builds generation 1 (VB6 code, one thread for its own work, Clang in parallel processes) | at most 90 s | over 180 s |
| VB6 File > Make of the seed | under 30 s (estimate 10-20 s from M1: 2.1 s for 14,752 lines) | |
| The whole chain | about 4 minutes | |

On a machine with fewer threads, the back-end times grow roughly with the
ratio of threads. Until step S7 (section 8) the compiler runs on one thread,
so the front-end target then is the seed's and generation 1's single-thread
time, not the 4 s above.

These targets are estimates. Today the front end alone takes 21.6 s before
Clang starts (M3). Apart from the fixed 180 s rule of the root `CLAUDE.md`,
the alarms are set relative to the first *measured* baseline (RB12): from
step S3 the seed's time to compile its own source is recorded, and any clear
rise against the last recorded time must be explained or fixed.

**How it is watched.** The compiler prints the time of each pass with
`/timings`. Every chain run prints and logs the time of each step. The
self-build gate records the times next to the total, so a rise is seen at the
next run, as the root `CLAUDE.md` requires. A rise is explained or fixed
before anything is built on top of it.

**What the design does for speed.** Every pass once; hash lookups wherever a
name is found; flat arrays of small records, no object per node; names as
numbers, `String`s only for output; a parallel front end and a parallel back
end; LLVM text that LLVM can optimise (plain locals).

### 7.3 Memory

- The seed is a 32-bit program. Today's seed peaks at 256 MB on today's
  package (M4); with `/LARGEADDRESSAWARE` (M8) it may use 4 GB on 64-bit
  Windows. The new compiler's flat records should need less; the real figure
  depends on its data and is logged by the chain gate (section 10).
- Today's UBE compiler peaks at 174 MB (M4).

---

## 8. The order in which it is built

### 8.1 The principle

- **Today's compiler keeps working until the new one builds itself.** It
  stays the product, its gates keep running, and it gets only fixes. Its
  self-build time (about 55 s) stays the number the root `CLAUDE.md` rule
  watches until the switch.
- **The new compiler is a working compiler from its first code-generating
  step.** VB6 builds it from shared source at every step (the seed), and the
  seed compiles test programs to 64-bit executables. Every step ends with its
  gates green. The new compiler *builds itself* from step S6 on; from then on
  every step must keep the chain green.
- **Threads come after the first self-build** (RB8). `HostWork` gives the
  same bytes on one thread, so nothing on the way to the first self-build
  needs threads. The UBE host runs `HostWork` as a plain loop until S7, and
  the first self-build is made in single-thread mode.
- **The self-build time is watched from the first step that compiles.** From
  S3 on, every step records the seed's time to compile its own shared source
  (as far as it gets) and the count of constructs it does not support yet;
  from S6 on, the chain's times. A clear rise is explained or fixed before
  the next step (root `CLAUDE.md`).
- **Nothing is kept because it exists.** Each part of today's repository is
  judged on its merit (8.2).
- Where the new compiler is developed until the switch is an owner question
  (section 9, Q7). The recommendation: on a Git branch, in the final folder
  names, so that no temporary names or duplicate folders reach `main`, and
  `main` keeps today's compiler working.

### 8.2 What is kept from today, judged on merit

| Part of today's repository | Verdict | Reason |
|---|---|---|
| `lang-doc/language-spec.md` | kept | the language definition |
| `compiler/vb6-measurements/` findings | kept, and turned into probes | measured VB6 behaviour is the evidence this design rests on |
| Other `lang-doc/` documents | kept where they agree with the spec and measured VB6; corrected where they do not (8.5) | spec section 2 |
| `Dependencies.md`, the root rules | kept | owner rules |
| Gate harness: `run-gates.ps1`, `-Since`, one `check.ps1` per gate folder | kept | it works, and PowerShell is the allowed language for tests |
| Test programs in `compiler/tests/` | each judged: a test whose expected output agrees with VB6 or the spec moves to the new gates or becomes a probe; a test that encodes today's deviations is dropped | VB6 and the spec decide, not the existing expectation |
| `std-lib/` metadata and inventories (`INVENTORY.md`, `vb6-runtime-metadata.json`, `vb6-objects-metadata.json`) | kept as reference | evidence of what VB6's runtime offers |
| `std-lib/` library code | each module judged in the review step; code that fits the layouts and rules of sections 4 and 5 may move; code written for UTF-8 immutable strings, 8-byte cells or the tracing collector is replaced | section 4 |
| `compiler/src/` (today's compiler) | its architecture is replaced (Appendix C); individual routines may be ported only where they fit the new data structures and the shared-source profile; it stays in use until S6 | sections 2.9, 3 |
| `bootstrap/src/` (the separate bootstrap compiler), `runtime/bootstrap/` | retired at S6 | option B of 2.6 needs no second compiler |
| Scripts that copy, generate or assemble parts (2.14) | retired at S6 | the vision forbids them; the design needs none |
| `compiler/llvm/templates.*`, `windows-runtime.ll`, `kernel32.def`, `compiler/text/catalog.json`, generated modules | retired at S6 | replaced by ordinary code (2.11) |
| The tracing collector, UTF-8 strings, 8-byte cells, one-dimensional arrays, the 256-call recursion cap | replaced | sections 4.3, 4.5, 4.7.10, 4.8.3 |
| The pinned LLVM version and the measured LLVM facts (L1-L5) | kept | measured |

The review that applies this table module by module is the next step after
this design is accepted. It may move a row, with its reason.

### 8.3 The steps

Each step names its exit gates. "Seed" means the VB6 build of the new
compiler.

**S0. Freeze and baseline.**
Today's compiler gets only fixes. Record its self-build time and its gate
results as the baseline. Settle Q6 and Q7 with the owner.
Exit: baseline recorded.

**S1. The VB6 comparison suite.**
Build `run-probes.ps1` (with time limits and the "crashed" and "timed out"
outcomes), `ProbeOutput.bas` and the probe layout of 6.2. Turn every finding
of `compiler/vb6-measurements/`, V1-V8 and the review measurements of A.4
into probes, record them in native and P-code, check the records in. Run them
against today's compiler to see the gap. Make the measurements of section 10
marked "S1" or "S2".
Exit: every finding has a probe; records checked in.

**S1a. VB6 on a clean machine (required before S2).**
On a VirtualBox machine with a clean Windows and a clean VB6 SP6, without
vbAdvance or any other add-in (snapshot first, restore when done): build the
bootstrap project with `/make` and with File > Make; check that the
`[VBCompiler]` section is honoured (PE subsystem 3, large-address-aware
flag); save the project from the IDE and check that the section is kept and
which keys the IDE adds. Fix the checked-in `.vbp` to that exact form
(2.3). If the section is not honoured, switch the seed to the GUI-subsystem
fallback of 2.3.
Exit: the "seed builds" gate passes on the clean machine; the result is
recorded with the machine's description.

**S1b. Software floating point (required before S2's constant gate).**
`SoftFloat` (IEEE `Single` and `Double` on bits in a `Whole`), `Currency`
folding on `Whole`, and the exact decimal-to-binary and binary-to-decimal
routines on 15-bit limbs, in shared source (3.9).
Exit: the floating-point folding gate (6.3): every operation equal to SSE2's
bits on edge values and 1,000,000 random pairs, and the same output from the
VB6 build and, once S3 exists, the UBE build.

**S2. The chain skeleton and the front end.**
`bootstrap\UBE-Bootstrap.vbp`, the VB6 host (all of 2.8 except the chain
itself), `compiler\Compiler.UBE` with a minimal UBE host,
`OperatorRules.bas`. Shared source for P0 to P7b with diagnostics and
`/dump`. No code generation yet.
Exit: seed builds; project lists agree; shared source profile; diagnostics;
pass dumps; scanner and `#If`; constants (the `Const`, `Optional` and `Enum`
rows); front-end fuzz; internal errors (VB6 build); and **the seed runs its
own shared source through P0 to P7b with zero diagnostics** (RB8). The seed's
front-end time on its own source is recorded.

**S3. Code generation for numbers, procedures and a little text.**
P8 to P11 for `Boolean`, `Byte`, `Integer`, `Long`, `LongLong`, `Double`,
`Enum`; procedures, `Main`, the calling convention with the failed bit,
silent errors, `On Error`, `Resume`, `WasError`, `Err.Raise` with the owner's
rule 4, `Erl`, the stack check and error 28, `ube-start.ll`, import
libraries, lazy `Declare` binding, debug information, the object cache,
determinism. Minimal `String` (literals, `&`, `Len`) and console output, so
that probes can print.
Exit: numbers; order and silent errors; stack; frame size; debug
information; determinism (two folders, levels 0 and 2); agreement (for the
kinds built). The seed compiles these probes to 64-bit programs that pass.
From here on each step records the seed's time to compile its own source and
the count of constructs in it that the compiler does not support yet; both
must move the right way (RB8).

**S4. Arrays, records, text, files and processes.**
The allocator (single-thread mode), strings in full (UTF-16, the `Declare`
boundary), arrays (descriptor, locks on the whole access path, `ReDim`, many
dimensions), records and fixed-length strings, the library string functions
of the profile, `TextBuffer`, files and processes for the UBE host, the
console.
Exit: allocator; strings; array locks; value layout; library keeps `Err`;
`Whole` agrees (both builds).

**S5. Classes, in single-thread mode.**
Classes, reference counting (with the held count of 4.7.4), `New`,
`Class_Initialize`, direct calls, `Friend` members, `With`, `Select Case` on
strings, operand ownership (3.14.5), borrowing rules (4.3.3). The compiler's
own source needs no `Class_Terminate`, so its full rules may wait for S8.
Exit: object lifetime (the parts built); internal errors (UBE build); speed
gate for what exists; the count of unsupported constructs in the compiler's
own source is zero.

**S6. The first self-build, and the switch.**
`BootstrapChain.bas`. The seed builds generation 1; generation 1 builds 2;
generation 2 builds 3, all in single-thread mode. Generations 2 and 3
identical; generation 1 identical to them (a difference is a conformance bug,
fixed before the switch).
Exit: chain; determinism; self-build time recorded as the new baseline.
**The switch:** the branch is merged; `bootstrap\bin\UBE.exe` becomes the
compiler the gates use; the retired parts of 8.2 are deleted (Git keeps their
history); the root `CLAUDE.md` terms are updated by the owner (Q10); the
documents of 8.5 are corrected. From here on the root `CLAUDE.md` time rule
watches the new chain.

**S7. Threads.**
Many-thread mode: atomic counts, 16-byte `Variant` atomics with fixed target
features, deferred freeing with retired elements, polls on every backward
jump, the stop handshake, `CallNew`, `SyncLock`, `As New` under a lock,
`AddressOf` stubs with their full duties. The UBE host's `HostWork` starts
real workers, and the watchdog thread runs.
Exit: thread races; callbacks; the schedule test (reverse order, one
worker); the chain stays byte-identical with many workers; the self-build
time drops, and the many-thread cost on the speed gate is recorded.

**S8. The rest of VB6, a feature at a time.**
`Variant` and `Decimal`; `Currency` and `Date`; the `oleaut32` conversions;
late binding, `Invoke` with write-back, `CallByName`, default members;
`Implements`; `Class_Terminate` in full; events; `For Each` over arrays and
objects with the enumeration protocol, and `Collection`; `GoSub`,
`On … GoTo`, line numbers; the file statements with VB6's record images;
`ParamArray`, `Optional` without default, `IsMissing`; `Static`; `As New`;
the other VB6 objects. Each feature lands with its probes, and the chain
stays green.

**S9. Cycles and the owner's designs.**
The cycle collector (until then, objects in cycles leak, as in VB6).
Self-referencing types after Q2. `Asm` and extensible native types after the
owner designs them (Q11).

**S10. Forms and the IDE.**
Forms (spec section 5, 4.7.11), the message loop and `DoEvents`, the IDE
driver over the shared front end, the `.ubd` file, the debugger.

The speed gate (7.1) grows with each step from S5 on. A step that makes the
self-build slower must explain it before the next step starts.

### 8.4 Risks of the order

- S2 to S5 are long, and the new compiler does not build itself until S6.
  This is the price of a readable compiler source; the seed is a working
  compiler throughout, and from S3 on its time and its count of unsupported
  constructs show the distance left.
- The shared-source profile decides when S6 can happen. Adding a construct to
  the profile moves S6 later; the profile should not grow before S6.
- S1a may show that a clean VB6 does not honour `[VBCompiler]`. The fallback
  of 2.3 then applies; it costs a few host lines, not a redesign.

### 8.5 Documents that this design contradicts

They are corrected together at the switch (S6), so that no normative
document says something else (RF24):

- `lang-doc/language-details.md` section 8: a `ByRef` element keeps the old
  element alive during `ReDim` (measured VB6: error 10; 4.5.6).
- `lang-doc/managed-memory.md`: its roots, write barrier, "a program never
  sees the address", and `CollectGarbage()` belong to the tracing collector,
  which this design replaces (4.7.10).
- `lang-doc/threading.md`: `End` and "a thread is never stopped by force"
  (4.10 now agrees: `End` ends the process); the promise about `ByRef`
  arguments to `CallNew` (Q5); a loaded form keeps the program alive (kept,
  4.10).
- `lang-doc/bootstrap-profile.md`: becomes the profile of 2.9.
- `lang-doc/language-spec.md`: only through the owner's answers in section 9.

---

## 9. Questions for the owner

Only questions whose answer changes what a user's program means, or changes
the owner's own plans. Each has a recommendation and its evidence.

(Decided by the owner while this design was reviewed, now in spec 3.4 rule 4
and applied in 3.14: `Err.Raise` and `Error` go to the procedure's own
enabled `On Error GoTo` handler if it is not running; continue with the next
statement under an `On Error Resume Next` written in the procedure; and
otherwise leave the procedure. Measured VB6: "raiser own handler err=1234",
RF9.)

**Q1. VB6's "Advanced Optimizations".** VB6 lets a project switch off array
bounds checks, integer overflow checks and floating-point error checks, and
assume no aliasing or allow unrounded floating-point operations. With bounds
checks off, a wrong index writes over memory and can crash the program; with
overflow checks off, `i = 40000` silently stores a wrong number; the others
make results depend on the optimiser.
*Recommendation:* offer none of them for now. Never offer the removal of
bounds checks, because of the never-crash rule. A project that sets them gets
a warning that says what changes: code that relies on whole numbers wrapping
around (hashes, CRCs) gets error 6 where it wrapped in VB6, so those
statements do nothing (RF18). Revisit overflow and floating-point checks only
if a real program needs them; a library procedure for wrapping arithmetic is
the other way to serve hashes.

**Q2. Self-referencing types** (spec 3.1, section 4.6.6).
*Recommendation:* a field that contains the record again *inline* is a
counted link, used with `Set`, `New`, `Nothing` and `Is`; `Let` on it copies
a record value into the box; reading through `Nothing` is error 91; a record
with links cannot be passed to a `Declare`. Copying a record copies its
links, so two copies share the boxes behind them (new for VB6 records). A
field that reaches the record only through a dynamic array (`Children() As
Node`) keeps ordinary value semantics and needs no link (RF19). The
alternative (value semantics, the whole chain copied) cannot build rings and
copies whole lists on assignment.

**Q3. `Class_Terminate` of objects found in a cycle** (4.7.10). VB6 never runs
it, because VB6 never frees them.
*Recommendation:* run it once, after the collector finds them, at the next
statement boundary of a thread that holds no `SyncLock`, with that thread's
`Err` saved and restored around it. Objects whose `ObjPtr` was taken are never
collected (the keep-alive idiom, RF10). The alternative is to free them
silently.

**Q4. Errors raised inside `Class_Terminate` and inside event handlers.**
VB6: an error leaving `Class_Terminate` reaches the releasing statement as
error 40040 (V6). An error leaving an event handler is not passed to
`RaiseEvent`; VB6 ended the process at once, even under `On Error Resume
Next` in `Main` (RF13), which UBE must not do.
*Recommendation:* `Class_Terminate`: `Err` gets 40040 with VB6's text (rule 1
keeps VB6's number, RF17), the `WasError` flag is set, and the releasing
statement goes on, because the release cannot be undone. Event handler: the
`RaiseEvent` statement fails with the handler's own error, and later handlers
are not called. Both need a line in the spec.

**Q5. `ByRef` arguments to `CallNew`** (4.9.6).
*Recommendation:* allowed for globals, module and `Static` variables, and
locals of the procedure that runs `CallNew` (they move to a shared counted
cell); refused at build time for a `ByRef` parameter passed on, an array
element or a field, because their storage cannot be kept valid after the
caller returns. `lang-doc/threading.md` promises more today, and that promise
cannot be kept for those three.

**Q6. VB6 builds the real compiler** (2.6). This replaces the separate VB6
bootstrap compiler in `bootstrap\src\`, which the current roadmap's "repair
route" keeps (step "Separate the compiler's runtime from the seed's"). The
compiler's own source must then be valid VB6 within the profile of 2.9.
*Recommendation:* accept. It is the only way with no second compiler and a
readable compiler source, and it gives the byte-for-byte check of two
independent builds.

**Q7. Where the new compiler is built until it replaces today's** (8.1).
*Recommendation:* on a Git branch with the final folder names; `main` keeps
today's compiler working and gets only fixes; the branch is merged at the
first byte-identical self-build (S6). The alternative, side by side on
`main`, needs temporary folder names for one of the two compilers, which the
root `CLAUDE.md` forbids in production code.

**Q8. When VB6's native code and P-code disagree** (6.2). Measured VB6 already
shows such places (spec 3.13).
*Recommendation:* the spec decides each one, as 3.13 did. Where it has not
yet decided, P-code is the reference: it is what the VB6 IDE runs, so it is
the behaviour VB6 programmers saw while they tested their programs.

**Q9. COM objects** (`CreateObject`, `GetObject`, `Scripting.Dictionary`,
FSO, ADO, MSXML, ActiveX controls). The spec says binary compatibility with
COM is not promised. This design covers only UBE objects. COM is larger than
the first draft said (RF5): early binding needs vtable calls and type
libraries; every boundary needs BSTRs, the 24-byte Windows `VARIANT` and
SAFEARRAYs; events need connection points; every thread needs COM
initialised.
*Recommendation:* not in the first versions. Later, late binding only, through
a library proxy class that holds an `IDispatch` pointer and converts values
at the boundary; this fits the design as it is. Early binding, COM events and
ActiveX controls are each separate, larger work, to be planned with you.

**Q10. The words in the root `CLAUDE.md`.** It defines the *bootstrap* as the
VB6 program in `bootstrap/`, the *seed* as the bootstrap executable, the
*first* and *second self-build* as `generation-1/` and `generation-2/`, and
points the build-time rule at `bootstrap/tools/build-compiler.ps1`. Under
this design the bootstrap is a project file and host modules, the seed is the
VB6 build of the real compiler, generation 1 is built by the seed, the first
and second self-builds are generations 2 and 3, and the time is printed by the
chain.
*Recommendation:* update those lines at the switch (S6), in your words.

**Q11. The designs the spec leaves open**: inline assembly (3.7), extensible
native types (3.5), and the `[]` "address of" brackets (spec 8.4). Until they
are designed, the compiler recognises `Asm … End Asm` and reports "Asm blocks
are not supported yet" (3.3.5).
*Recommendation:* design them with the owner after the first self-build (S9),
when the compiler's structure is settled and they can be tried for real.

**Q12. `Declare` statements written for 32-bit VB6** (RF2). VB6 code uses
`Long` for pointers and handles. On 64-bit: a `ByRef phkResult As Long` gets 8
bytes written into a 4-byte variable; `StrPtr`, `VarPtr` and `ObjPtr` stored
in a `Long` give error 6 when the address is above 2 GB; `msvbvm60.dll`
Declares (`GetMem4`, `VarPtrArray`) cannot load into a 64-bit process. Not
defined yet: a `Variant` passed to a `Declare` (UBE's 16 bytes against
Windows' 24), an array `()` parameter (VB6 passes a SAFEARRAY), records with
`Variant`, object or array fields. Lazy binding with VB6's errors 48, 53 and
453 is VB6 behaviour and is decided (5.4).
Options:
- (a) As 64-bit VBA: the programmer reviews each `Declare` and changes
  pointer and handle parameters to `LongPtr`; the compiler warns at each
  `Declare` it cannot judge.
- (b) Widen: a variable passed `ByRef` to a 4-byte (or smaller) numeric
  `Declare` parameter is passed through a zeroed 8-byte temporary and copied
  back with a range check, so an 8-byte write cannot damage memory.
- (c) Low-address mode: link with `/LARGEADDRESSAWARE:NO`, so every address
  is below 2 GB, `StrPtr`, `VarPtr` and `ObjPtr` fit a `Long`, and a `ByVal
  Long` pointer is passed correctly (sign-extended to 64 bits). The program
  then has at most 2 GB of memory, as VB6 had.
- (d) `msvbvm60.dll` Declares are mapped to library procedures with the same
  names and meaning (`GetMem1/2/4/8`, `PutMem1/2/4/8`, `VarPtrArray`, …).
- (e) The undefined cases are refused at build time, with a diagnostic, until
  they are designed.

*Recommendation:* (b), (c) on by default with a project key to turn it off
for programs that need more than 2 GB (they then use `LongPtr`, as in
option a), (a)'s warnings, (d) and (e). Together they let most VB6 API code
run unchanged and never let a `Declare` overwrite memory UBE owns.

**Q13. `Null` through `Left`, `Trim`, `Mid` and their kin** (RF11). Spec 3.8
makes `Left` and `Left$` one function that returns a `String`. VB6 measured:
`Left(Null, 1)` is `Null`, `Left$(Null, 1)` is error 94, `Trim(Null)` is
`Null`, `Mid(Null, 1)` stored into a `String` is error 94. Database code
relies on `Null` passing through. With spec 3.8 as written, `Left(Null, 1)`
becomes error 94.
*Recommendation:* keep one implementation, as 3.8 wants, but let the name
without `$` return a `Variant` as in VB6: `Null` in gives `Null` out,
anything else calls the `String` version. The name with `$` returns a
`String`. This changes spec 3.8.

**Q14. `With` as a block that is skipped when its opening line fails, and a
failing `Next`** (RF15). Spec 3.4 lists `For`, `For Each`, `SyncLock` and
`Select` as blocks skipped when their opening line fails. This design also
skips a `With` block whose object cannot be worked out (`With F()` where `F`
fails), because every statement inside refers to an object that does not
exist. A `Next` whose counter step overflows (an `Integer` counter past
32,767) is not stated in the spec.
*Recommendation:* add `With` to the list in spec 3.4. A failing `Next` ends
the loop and continues after it, like a failed `Until`; to be checked against
VB6 with `On Error Resume Next` (section 10).

**Q15. Number literals** (RF20). VB6 does not always give the nearest
`Double` for a decimal literal (`lang-doc/conversion-table.md`).
*Recommendation:* follow VB6 (rule 1), so that a program's constants have the
same bits as in VB6, once probes have pinned down VB6's rule (section 10). If
the rule cannot be pinned down, use the nearest `Double` and record the
difference in the spec.

**Q16. Lines the spec must gain for the deliberate differences in this
design.** The comparison suite allows a difference only when it names a spec
section (6.2). These have none yet:
- A locked array is never freed: `G = H` while `G.Arr(2)` is passed `ByRef`
  gives error 10, where VB6 gives error 0 and writes into freed memory (RS6).
- A procedure named by `AddressOf` may not take object, `Variant`, array or
  managed-record parameters (5.1); VB6 accepts them and crashes if foreign
  code passes what it did not expect.
- The order in which globals are released at program end (4.10); VB6's own
  order follows no simple rule (RF14).
- Converting an operand is part of working it out (3.14.5); `EXPRESSIONS.md`
  E6 left this to the owner (RF25).
- The predeclared form variable becomes `Nothing` at `Unload`, so a form used
  only through it gets `Form_Terminate` at `Unload` (4.7.11).
- Records exchanged with `LSet` between differently aligned types give
  different bytes than VB6 (4.6.3; follows from 64-bit layout).
*Recommendation:* add each as one line to the spec, with its reason.

**For the owner's information** (no answer needed; they follow from spec rule
1 or from being 64-bit; object if you disagree):

- A `ByRef` array element, or `With` on an element, locks the array: a
  `ReDim` of it is error 10 (measured VB6, V3). `lang-doc/language-details.md`
  section 8 says otherwise, without the owner's words, and will be corrected
  (8.5).
- `LenB` of a record is its 64-bit size with x64 alignment (`Byte`, `Double`
  is 16; VB6 12). `Len` keeps VB6's numbers, so record files stay compatible;
  API size fields need `LenB`, as in 64-bit VBA.
- A `Variant` is 16 bytes, not the 24 of the 64-bit Windows VARIANT.
- A local larger than 64 KiB is placed on the heap, so a program that got
  error 28 from such a local in VB6 runs in UBE.
- On Windows the library uses `oleaut32.dll`, as VB6 does, for
  locale-dependent conversions (5.4).

---

## 10. Not settled: to be measured before it is built

Each item names the step that needs the answer. The question of the seed's
floating-point results is settled (RB1: VB6 rounds twice and differs from
SSE2 in about 2 of 10,000 results), and so the compiler folds in software
(3.9).

| Item | How to settle | Needed by |
|---|---|---|
| VB6's rule for decimal literals that do not give the nearest `Double` (for Q15) | Probe with hard cases (halfway cases, long digit strings, `D` exponents); compare with `VarR8FromStr` | S1 |
| How VB6 compares names with letters outside ASCII (case folding) | Probe: pairs of names differing only in case, in several scripts | S1 |
| Does VB6 convert `Const` text with the building machine's regional settings? (E10, not measured) | Build the same project under two locales | S1 |
| VB6's own nesting limits for blocks and expressions | Probe with growing nesting until VB6 refuses | S2 |
| Where `Resume Next` continues after an error in an `If` condition handled by `On Error GoTo` | Probe | S3 |
| What VB6 does when a `Next` step overflows the counter, under `On Error Resume Next` (Q14) | Probe | S3 |
| Which DWARF language code gives the best result in CodeView | Try in the debug gate | S3 |
| VB6's error numbers for a string that is too long or cannot be allocated (14 or 7), beyond `String$`'s error 5 | Probe | S4 |
| What VB6 passes for a `String` given to an `As Any` parameter, `ByRef` and `ByVal` | Probe with an API that echoes its argument | S4 |
| The exact `Put`/`Get` header bytes for dynamic arrays and arrays in `Variant`s inside records | Probe, byte by byte | S8 |
| The cost of shared-array lock counts, shared-object counts and the native-code handshake on 32 threads | Micro-benchmark in many-thread mode; the compiler's own build | S7 |
| What VB6 does when releasing a very deep object chain overflows its stack | Probe | S8 |
| The order of `RaiseEvent` handlers after a listener stops and starts listening again | Probe | S8 |
| The `End` statement's behaviour (documented, not measured) | Probe | S8 |
| More of VB6's order of releasing globals (RF14), if the owner wants UBE to follow it | Probe with several modules and declaration orders | S8 |
| The size and speed of the new compiler; how much LLVM text its source gives (estimated 10 MB per 25,000 lines) | `/timings` and the build folder, recorded from S3 | S3-S6 |
| The seed's peak memory on the full compiler | The chain gate logs it | S6 |
| Whether a clean VB6 honours and keeps `[VBCompiler]` | Step S1a | S1a |
| The "ANSI code page" on Linux and macOS (probably UTF-8); it decides what `Print #` writes there | Owner question when the port starts | the port |

---

## Appendix A: Measurements

### A.1 VB6 values (V1-V8)

Made on 2026-12-05 with `VB6.EXE /make`, native code, default options
(`CompilationType=0`), on the owner's machine (Danish settings). The probe
sources were in the session scratchpad and will not last; every result is
written here. Pointer facts are 32-bit VB6. Each becomes a probe in S1.

**V1. Record layout.** `off` is `VarPtr(field) - VarPtr(record)`.

| Type (fields) | `Len` | `LenB` | Offsets |
|---|---|---|---|
| `Byte`, `Double` | 9 | 12 | Double at 4 |
| `Byte`, `Integer` | 3 | 4 | Integer at 2 |
| `Byte`, `Long` | 5 | 8 | Long at 4 |
| `Byte`, `Currency` | 9 | 12 | Currency at 4 |
| `Byte`, `String` | 5 | 8 | String at 4 |
| `Byte`, `Variant` | 17 | 20 | Variant at 4 |
| `Byte`, `String * 3`, `Byte` | 5 | 8 | last Byte at 7: the text is at 1..6, not aligned at all |
| `Byte`, `B(2) As Integer`, `Byte` | 8 | 10 | array at 2, last Byte at 8 |
| `Double`, `Byte` | 9 | 12 | Byte at 8 |
| `Byte`, nested (`Byte`, `Double`) | 10 | 16 | nested at 4, its Double at 8 |
| `Byte`, `Object` | 5 | 8 | Object at 4 |
| `Byte`, dynamic `Long` array | 5 | 8 | |
| `Byte`, `Boolean` | 3 | 4 | Boolean at 2 |
| `Byte`, `Single` | 5 | 8 | Single at 4 |
| `Byte`, `Date` | 9 | 12 | Date at 4 |
| `Integer`, `Byte` | 3 | 4 | Byte at 2 |
| `Byte`, `B(1) As Double` | 17 | 20 | array at 4 |

Array of (`Byte`, `Double`): stride 12. Array of (`Byte`, `Integer`): stride
4. The bytes of (`Byte`, `String * 3` = "abc", `Byte`):
`00 61 00 62 00 63 00 00`.

**V2. Strings.**

```
prefix of abc=6
mid same ptr=True s=axc
assign copies=True
append same ptr=False
strptr(vbNullString)=0 strptr(empty lit)<>0=True
u=vbNullString ptr=0 len=0 eq empty=True
never-assigned ptr=0
u="" ptr<>0=True
len surrogate pair=2 lenb=4
lstrlenA omega=3
lstrcpyA into buf: same ptr=True len=10 asc3=233 asc4=0 asc5=122
LeftB odd len=0 lenb=1
fixed=[abcd] len=4 lenb=8
mid long=QQQQ
huge string err=5 len=0          (String$(1100000000, "a"))
```

**V3. Arrays.** The descriptor read through `VarPtrArray` and `RtlMoveMemory`:

```
fixed: dims=1 feat=&H92 cb=4 locks=0 [cnt=3 lb=0]
dyn before redim: null
dyn 2d: dims=2 feat=&H80 cb=4 locks=0 [cnt=5 lb=0] [cnt=3 lb=1]     (ReDim dyn(1 To 3, 0 To 4))
dyn elem stride last=12 first=4
strings: dims=1 feat=&H192 cb=4 locks=0 [cnt=4 lb=0]
variants: dims=1 feat=&H880 cb=16 locks=0 [cnt=2 lb=0]
types: dims=1 feat=&H12 cb=12 locks=0 [cnt=2 lb=0]
objects: dims=1 feat=&H452 cb=4 locks=0 [cnt=2 lb=0]
in for each locks: dims=1 feat=&H80 cb=4 locks=1 [cnt=3 lb=0]
after for each: dims=1 feat=&H80 cb=4 locks=0 [cnt=3 lb=0]
preserve first dim err=9
preserve last lb err=9 (array unchanged)
preserve dims err=9
redim dims change err=0 dims=1 [cnt=6 lb=0]
after erase: null
erase fixed strings: dims=1 feat=&H192 locks=0 [cnt=4 lb=0]
byref elem redim err=10 ub=2          (a(1) passed ByRef; the callee ReDims a)
with elem redim err=10 ub=2           (ReDim inside With tarr(1))
byref str elem redim err=10 ub=2      (String element)
type field byref err=10 ub=2          (RA(1).X passed ByRef)
A(1)=G() err=0 ub=5 a1=77             (G does ReDim A(5))
variant holding array reassigned in for each err=10 vt=8195
```

**V4. `Variant` bytes.**

```
long:   03 00 00 00 00 00 00 00 05 00 00 00 0C 00 00 00
int:    02 00 00 00 00 00 00 00 05 00 00 00 0C 00 00 00
dbl:    05 00 00 00 00 00 00 00 00 00 00 00 00 00 F8 3F
dec:    0E 00 00 00 00 00 00 00 0F 00 00 00 00 00 00 00      (CDec("1.5"))
decmin: 0E 00 00 80 FF FF FF FF FF FF FF FF FF FF FF FF
empty:  00 00 00 00 00 00 00 00 20 2C 40 00 00 00 F8 3F      (bytes 8-15 left over)
null:   01 00 00 00 00 00 00 00 20 2C 40 00 00 00 F8 3F
err5:   0A 00 00 00 00 00 00 00 05 00 0A 80 00 00 F8 3F  vt=10
bool:   0B 00 00 00 00 00 00 00 FF FF FF FF 00 00 F8 3F
cur:    06 00 00 00 00 00 00 00 98 3A 00 00 00 00 00 00
arr:    vt=8195 03 20 00 00 00 00 00 00
obj:    vt=9 09 00 00 00 00 00 00 00
str:    08 00 00 00 00 00 00 00
missing: vt=10 0A 00 00 00 08 00 00 00 04 00 02 80 04 00 00 00
```

**V5. Speed** (VB6 native, `GetTickCount`).

```
concat 200000: 1188 ms len=200000
long loop 1e8: 94 ms
double loop 5e7: 250 ms
call loop 5e7: 62 ms
new/free 2e6: 2110 ms
method call 2e7: 468 ms
late call 2e6: 1828 ms
variant add 2e7: 219 ms
short strings 5e6: 500 ms
```

**V6. Object lifetime log.**

```
1 I;made;T1;after nothing;
2 I;I;T1;after replace;
3 temp I;P3;T3;next;
4 I;I;cycle dropped;
5 I;I;I;T14;T6;T7;after locals;          (locals x=7, y=6, z=14, declared x, y, z)
7 I;T9;after variant overwrite err=0;after set nothing;
8 I;I;T10;T11;after erase;
9 I;T2;self cycle dropped;               (T2 is the old object in o; object 12 is never terminated)
10 I;T13;after resurrect;False;after keep nothing;
6 I;T8;err after raise in term=40040 Application-defined or object-defined error;
```

**V7. Classes.**

```
static per instance: a third=3 b first=1
byref object field written back=0
bad init err=777 nothing=True log=I;
event order S1;S2;S3;
```

**V8. `ByRef` aliasing.**

```
in alias a=2           (Sub Alias(a As Long, b As Long): a = 1: b = 2, called Alias x, x)
byref alias x=2
in aliasS a=two
byref alias s=two
```

### A.2 The build chain (M1-M17)

Measured 2026-12-05 with VB6 6.00.9782 and the LLVM in
`C:\Program Files\LLVM\bin`.

| # | What | Result |
|---|---|---|
| M1 | VB6 `/make` of today's bootstrap (14,752 lines, 14 modules) | 2.1 s |
| M2 | Today's seed (VB6 native code) compiling today's compiler package (25,468 compiler lines plus 25 library modules) | 29.7 s in all: 6.4 s until `clang` starts, 23.3 s in `clang` |
| M3 | Today's UBE-built compiler compiling the same package | 62.1 s in all: 21.6 s until `clang` starts, 40.5 s in `clang` |
| M4 | Peak working set while compiling that package | seed (32-bit VB6) 256 MB; UBE compiler 174 MB |
| M5 | `#If Bootstrap Then … #Else … #End If`, with `CondComp="Bootstrap = -1"` in the `.vbp`; the `#Else` part holds `Dim Big As LongLong`, `&H7FFFFFFFFFFFFFFF&&`, `CallNew Worker(1)`, `SyncLock … End SyncLock`, `Exit Loop` | VB6 builds it; the program runs the `#If` part. VB6 does not read the part it skips. It works inside a `Type … End Type` too. |
| M6 | A module listed in the `.vbp` as `..\shared\Shared.bas` (outside the project folder) | VB6 builds it |
| M7 | `Path32="..\bin"` in the `.vbp` | `/make` writes the `.exe` there, relative to the `.vbp`. If the folder does not exist, the build fails: `fatal error C1083: Cannot open compiler generated file: '…\bin\E1Main.OBJ'`. |
| M8 | `[VBCompiler]` section with `LinkSwitches=/LARGEADDRESSAWARE /SUBSYSTEM:CONSOLE` | The `.exe` is a console program (PE subsystem 3) and large-address-aware (flag 0x20). PowerShell waits for it and gets its exit code. Without the section the subsystem is 2 (GUI). |
| M9 | `ExitProcess 7` from VB6 through `Declare` | exit code 7 |
| M10 | `AllocConsole` and `WriteConsoleW` from a GUI-subsystem VB6 program | works; Unicode text written |
| M11 | `Decimal` in a `Variant`: `CDec("9223372036854775807") + 1` | `9223372036854775808`, exact |
| M12 | `Decimal`: `\`, `Mod`, `And` on 4294967296 | error 6 for each: VB6 first converts to `Long` |
| M13 | `Decimal`: `Int(a / b)` and `Fix(a / b)` near the 64-bit limits | exact (`4611686018427387903`, `-3074457345618258602`) |
| M14 | `Currency`: `CCur("4294967296") \ 2` | error 6; the largest whole `Currency` is 922337203685477 |
| M15 | `CreateThread` with `AddressOf` in a VB6 native program | a thread that only adds numbers works; one that joins strings works; one that uses `On Error Resume Next` and meets an error crashes the process (exit code -1073741819, access violation) |
| M16 | One procedure of 12,000 statements | VB6 builds it, but takes 37 s |
| M17 | One module of 68,004 lines | VB6 refuses it (exit code 1); VB6's documented limit is 65,534 lines per module |

Today's self-build: about 55 s (measured by earlier sessions, last on
2026-12-04).

### A.3 LLVM (L1-L5)

With Clang and lld-link 23.1.3 from `C:\Program Files\LLVM\bin`.

| # | What | Result |
|---|---|---|
| L1 | `pair.ll`: a function returning `{ i32, i1 }` and one returning `{ double, i1 }`, at `-O1`, disassembled | `{ i32, i1 }` in `EAX`/`DL`, `{ double, i1 }` in `XMM0`/`AL`; the caller tests `DL` and branches |
| L2 | The same program linked with `/nodefaultlib` and no `_fltused` | link fails: "undefined symbol: _fltused" |
| L3 | The same object linked in two folders with `lld-link /nodefaultlib /debug /Brepro /pdbaltpath:%_PDB% /pdbsourcepath:...` | identical `.exe` and `.pdb` (SHA-256 equal); without `/pdbsourcepath` the `.pdb`s differ |
| L4 | Clang on today's compiler's own LLVM text (30 MB, 685,408 lines, 1,458 functions), one process | 3.7 s at `-O0`, 41.3 s at `-O2` |
| L5 | The probe compiled with `-flto=thin`, linked with `/opt:lldlto=2 /opt:lldltojobs=4` | runs; exit code 42 as expected |

Tools present in `C:\Program Files\LLVM\bin`: `clang.exe`, `lld-link.exe`,
`llvm-dlltool.exe`, `llvm-pdbutil.exe`, `lldb.exe`. No `llc.exe` or
`opt.exe`, so the design uses only Clang, lld-link and llvm-dlltool.

---

### A.4 Measurements by the three reviews (RS, RF, RB)

Made on 2026-12-05 by three independent reviews of this document, with the
same VB6 and LLVM. The label number is the review item's number (RS*n* for
safety item A*n*, RF*n* for VB6-faithfulness item B*n*, RB*n* for
buildability item C*n*); Appendix D lists every item. Where a label below is
cited in the text without a measurement here, it refers to the reviewer's
analysis of that item. The probe sources were in temporary folders and will
not last: safety review `scratchpad\nc\`, faithfulness review
`%TEMP%\ube-review-faith\p1` to `p3`, buildability review
`%TEMP%\ube-rev-build`. Each becomes a probe in S1.

**Safety review.**

| Label | What | Result |
|---|---|---|
| RS1 | `Class_Terminate` takes and drops a reference to `Me`, then writes a field | VB6 holds a count while Terminate runs: the field still read 42 afterwards; the object was not freed under its own Terminate |
| RS3 | A method of global `G` does `Set G = Nothing` | VB6 keeps the object until the calling statement ends |
| RS6 | `G.Arr(2)` passed `ByRef`, the callee does `G = H` | VB6: error 0, then the callee writes into a freed block |
| RS6 | `ReDim V(5)` while `V(1)(2)` is passed `ByRef` | VB6: error 10 (the outer array is locked) |
| RS6 | `For Each e In V(1)` with `ReDim V(7)` inside the loop | VB6: error 0, 4 iterations (VB6 iterates a copy) |
| RS7 | Clang 23 `-O2`: three inlined procedures each with a 40,000-byte local | one frame of 120,056 bytes, probed by `__chkstk` at entry; `"warn-stack-size"="65536"` reports it |
| RS12 | `atomic i128` load and exchange on the default x86-64 target | calls to `__atomic_load_16` / `__atomic_exchange_16` (no C runtime: link fails); with `+cx16` and `align 16`: `lock cmpxchg16b`; with `align 8`: a library call again |
| RS17 | `LSet` between records | VB6 refuses `String` fields at build time; a `Double` 1.5 copied into three `Long` fields gave 0, 1073217536, 0 |

**Faithfulness review.**

| Label | What | Result |
|---|---|---|
| RF1 | Inside a class, an unqualified field passed `ByRef` and written by the callee | written back; `Me.Pub` passed `ByRef` gets a temporary |
| RF2 | `Declare` with `ByRef phkResult As Long` on 64-bit | the API writes 8 bytes; VB6 binds `Declare`s lazily: a missing DLL or entry point is catchable error 48, 53 or 453 |
| RF3 | `o.SetIt x` through `Object`; a `Long` to a late-bound `Variant` parameter; `ParamArray A(0) = 99` | `x` became 42; 43 came back; `x` became 99 |
| RF9 | `Err.Raise` in a procedure with its own `On Error GoTo` handler | the handler ran: "raiser own handler err=1234" |
| RF11 | `Left(Null, 1)`, `Left$(Null, 1)`, `Trim(Null)`, `Mid(Null, 1)` into a `String` | `Null`; error 94; `Null`; error 94 |
| RF12 | A value assigned to a `Variant` holding an object with a default member; to an `Object` variable | the object is replaced (Terminate ran, `VarType` 2); the default `Let` is called; without a default member, error 438 |
| RF13 | `Err.Raise` inside an event handler, with `On Error Resume Next` in `Main` | the process ended at once |
| RF14 | Release order of globals at program end | T32, T21, T22, T31, then the source object |

**Buildability review.**

| Label | What | Result |
|---|---|---|
| RB1 | 600,000 random `Double` pairs, VB6 native (default options) against SSE2 (.NET x64) | 1.8-2.8 per 10,000 results differ by one unit in the last place (add 53, subtract 53, multiply 75, divide 83 of 300,000 normal-range pairs); a big-integer check shows VB6 rounds to 64 bits, then to 53 (double rounding); `_controlfp(0, 0)` = `&HC001F` (64-bit precision); forcing 53 bits with `_controlfp(&H10000, &H30000)` changed nothing |
| RB2 | `For Each` over a `Long` array, a record array, an object array with a typed control variable | VB6 refuses all three; a `Variant` control variable is required |
| RB3 | Clang objects and lld-link output built in two folders | the object holds the working folder (`-fdebug-compilation-dir=<abs>`), the `clang.exe` path and the `-cc1` command line; with `-fdebug-compilation-dir=.`, Clang run in the build folder and relative names: identical. lld-link writes its command line into the PDB: absolute `/out:` and `/pdb:` differ, `/opt:lldltojobs=1` against `=8` differ; relative paths and the same jobs value: identical; `/opt:lldltojobs=all` accepted and ran |
| RB4 | VB6 IDE File > Make with `Path32` in the `.vbp` | the dialog suggests the last used folder, not `Path32`; `[VBCompiler]` honoured (subsystem 3, large-address-aware bit) |
| RB5 | Saving the project from the VB6 IDE | about 20 keys added, including `VersionCompanyName=` with the registered user name; measured with the vbAdvance add-in installed, so a clean VB6 is untested |
| RB6 | A `Public` class method with a parameter or result of a `Type` from a `.bas`; `ByVal` on a record parameter | refused ("Only public user defined types defined in public object modules …"); `Friend` works; `ByVal` record refused |
| RB7 | Text built with `&` in a loop in VB6 | 264 KB 157 ms; 528 KB 1,281 ms; 792 KB 3,172 ms; 1.06 MB 5,625 ms; a buffer with `Mid$ =` and doubling: 11 MB in 31 ms |
| RB9 | Unique public names in a VB6 project | 31,500 build; 32,500 and more fail with exit code 1 and an empty `/out` log; today's compiler has 3,099 in 25,468 lines |
| RB10 | `CDec` and `CStr` under Danish settings | `CDec("1.000")` = 1000; `CDec("1,5")` prints `1,5` |
| RB-Whole | The `Whole` design on `Decimal` (kept) | edges correct: max+1 and min\\-1 refused; max\\3 = 3074457345618258602; min\\7 = -1317624576693539401; (max-1)\\max = 0; min And -1 = min; -1 shl 63 = min. Speed: add 78 ns, multiply 78 ns, divide 204 ns, `And` 609 ns, text 2.8 µs, record copy 47 ns |
| RB-Tools | Tools present | `clang`, `lld-link`, `llvm-dlltool`, `llvm-pdbutil`, `lldb`; no Windows SDK; freestanding C compiles without headers |

---

## Appendix B: Conflicts between the draft parts, and how they were settled

The design was drafted in three parts at the same time: values and runtime,
compiler architecture, bootstrap and build. These are the places where they
disagreed or assumed different things.

| # | Conflict | Settled as | Where |
|---|---|---|---|
| B1 | The compiler draft let shared source use `CallNew`, `SyncLock`, `WasError`, `On Error GoTo`, `Exit Loop`, `LongLong`; the bootstrap draft forbade them, because VB6-built code crashes when an error happens on a second thread (M15) and VB6 lacks them | The bootstrap rule wins. The work runner is the host service `HostWork`: a loop on one thread in VB6, `CallNew` workers in UBE. The compiler draft's design already gave the same output on one thread. `LongLong` becomes `Whole`. | 2.8, 2.9, 3.19 |
| B2 | Error checks: the compiler draft ended every work item with `If WasError Then`; the bootstrap draft forbade `On Error` and `WasError` in shared source and checked `Err.Number` in the driver after each phase | One rule: shared source never names `Err`. VB6: errors travel to `HostEntry`'s handler. UBE: the host checks `Err.Number` after every work item, at the end of every phase and after `Run`; a process watchdog with a heartbeat per phase and per work item catches a loop left endless by a silent failure (revised after review item A16). Exit code 3 for internal errors. | 2.10 |
| B3 | That check could be defeated: in UBE an `On Error` inside a library procedure clears the caller's `Err` | New library rule: a library procedure never clears its caller's `Err` (as VB6's built-ins); tested by a gate | 5.2 |
| B4 | The thread context as a hidden first parameter: assumed by the compiler draft, decided by the values draft | Consistent: first parameter, `RCX` on Windows x64, then `Me`, then the parameters | 3.14.2, 4.1.2 |
| B5 | The status bit: the values draft branched on "ok", the compiler draft on "failed"; the compiler draft returned a pair from every procedure, the values draft only from procedures that can fail | The `i1` is the failed bit. Only procedures that can fail return the pair; "can fail" is decided from the body in P7 and published in the new pass P7b | 3.12, 3.14.1, 3.14.2 |
| B6 | Runtime and LLVM text: the bootstrap draft said nothing is embedded or checked in as LLVM IR; the values draft had below-UBE stubs "generated by the compiler or carried inside it as text"; the compiler draft allowed "a small checked-in `.ll` file" for `memcpy` and friends | One statement: the runtime is UBE source in `std-lib\`; the below-UBE pieces are ordinary code in the compiler module `StartCode`, written into `ube-start.ll` in the build folder at each build. Nothing below UBE is checked in. | 2.11, 5.1 |
| B7 | The output folder: the bootstrap draft proposed `bin\` at the repository root | `bootstrap\bin\`, because the root `CLAUDE.md` keeps the root clean; the root search reaches the clone from there | 2.3, 2.11 |
| B8 | The compiler draft wanted the constant folder to call the library's run-time routines, so build time and run time share one copy; the seed cannot link the library (it is UBE source, not VB6) | Only the kinds are one file: `OperatorRules.bas`, written in the shared profile and listed by the library and both compiler projects. Values have two implementations, kept equal by a generated agreement test. The seed's x87 `Double` results were then measured to differ from SSE2 (RB1), so all floating-point folding is done in software, `SoftFloat`, in both builds (review item C1). | 3.9 |
| B9 | The compiler draft assumed the seed uses "the same standard library sources"; in the bootstrap draft the seed is shared source plus the VB6 host, with no library | The seed uses only `OperatorRules.bas` from the library; everything else it needs is in shared source or the VB6 host | 2.12, 3.9 |
| B10 | Thread mode, borrowed parameters and "can fail" need facts from other procedures' bodies; the compiler draft lowered each procedure right after binding it | A new sequential pass P7b between P7 and P8 | 3.2, 3.12 |
| B11 | The bootstrap draft compiles "only what the program can reach" of the library; the compiler draft caches whole-module objects | Library modules are emitted whole (per thread mode) and cached; the linker drops unreachable code (`/opt:ref`). Reachability is still computed, for the thread mode. | 3.12, 3.16.2 |
| B12 | IR files: the bootstrap draft proposed one IR file per group of modules; the compiler draft one per module | One per module (plus `ube-start.ll`), Clang processes in parallel in every build, the seed included | 3.16.2 |
| B13 | Time targets: the compiler draft budgeted 1 s front end, 5 s at level 0, 20 s at level 2 for about 25,000 lines; the bootstrap draft targeted under 60 s per self-build and 90 s for the seed, for 100,000-130,000 lines | Scaled to one size (about 100,000 lines): front end 4 s, level 0 20 s, level 2 60 s per self-build, seed 90 s, alarm 180 s | 7.2 |
| B14 | The chain's optimisation level was not stated | Level 2 for every generation, so that the result is the fast compiler and every generation builds with the same options | 2.5, 3.16.4 |
| B15 | Command-line style: the compiler draft used `--timings`, `--dump=`, `-j N`; the bootstrap draft `/out`, `/root`, `/llvm` | One style, VB6's own `/` options | 2.13 |
| B16 | The object cache: the compiler draft required it for speed; the bootstrap draft said a cache must never be required | Never required; in the build folder; the chain and the time measurement run with `/nocache` | 3.16.2 |
| B17 | The library's project file: `std-lib\Library.UBE` in the bootstrap draft | `std-lib\UBECore.UBE`, the name the owner's root `CLAUDE.md` uses | 2.11 |
| B18 | Host list: decoding source in a code page and reading regional settings needed OS calls that the profile forbids in shared source | A new host module `HostText` | 2.8 |
| B19 | The profile allowed `Class_Terminate` in shared source; the values design makes it behave differently from VB6 for cycles and for errors inside it | `Class_Terminate` is not allowed in shared source | 2.9 |
| B20 | The profile did not mention `With` or `Integer`; the compiler's records use `Integer` fields | `With` on records and objects is allowed; `Integer` for storage, with arithmetic in `Long` | 2.9 |
| B21 | The compiler design's hot paths pass shared table elements `ByRef`; the values design makes that an atomic lock-count change in many-thread mode | A profile rule: read shared tables by index on hot paths; the cost is listed for measurement | 2.9, 10 |
| B22 | Native and P-code disagreements: the values draft took P-code as the reference; the bootstrap draft left each to the spec | The spec decides each; the default reference until then is an owner question with P-code recommended; an undecided split fails its probe | 6.2, Q8 |
| B23 | Generation names: the root `CLAUDE.md` calls `generation-1/` and `generation-2/` the first and second self-builds; in the bootstrap draft generation 1 is built by the seed | This document uses the draft's names (generation 1 by the seed, 2 and 3 the self-builds); the root `CLAUDE.md` wording is an owner question | 2.5, Q10 |
| B24 | `TypeTable` kinds in the compiler draft had no kind for a self-referencing link | `RecordLink`, used only if the owner accepts Q2 | 3.7 |
| B25 | Exit codes and the internal-error message were not shared between the drafts | 0, 1, 2, 3 as in 2.13; internal errors use `UBE9xxx` codes and the words "internal compiler error" | 2.10, 2.13, 3.20 |

---

## Appendix C: What the existing compiler taught

From a read-only survey of `compiler/src/` (46 modules, 25,468 lines). Not a
judgement of individual routines; that is the review of section 8.2.

| Today | Problem | In this design |
|---|---|---|
| The parser rewrites `Select Case` into `If`/`=`, `With` into a hidden variable, file statements into library calls, before types are known | VB6's `Case` conversion impossible; positions and intent lost | No rewriting (3.4.1); typed `Select` in the bound tree (3.11) |
| Declarations bound three times per build (`NativeLowering`, `ExpressionBinder`, `PrimitiveRoles`) | Wasted time | Each pass once (3.2) |
| Conversion and result-kind logic in five places that disagree | Different answers in `#If`, `Const` and code | One `OperatorRules` (3.9) |
| A type is a keyword token + a symbol + a rank | No way to compare types as one value | `TypeId` in one table (3.7) |
| LLVM text from 328 numbered templates with four numeric holes | Hard to read and change | `LlvmText` writes text from a typed lowered form (3.13, 3.16) |
| A 280 KB runtime text pasted into every build | Compiled again every time | Per-module objects with a content-keyed cache (3.16.2) |
| A 650-line failure dispatcher built while writing text | Hard to follow | Failure edges in the lowered form (3.13, 3.14) |
| First error only, as `0/11/10` | Users cannot act on it | Many errors, in words, with codes (3.20) |
| Two workers, emission only | Front end single-threaded | Every pass that can be parallel is (3.19) |
| COFF time stamp differs between self-builds | Not byte-identical | `/Brepro` and fixed paths (3.17) |
| No debug information | No debugging | CodeView and PDB from the start (3.18) |
| Compiler source with no `String`, `Enum`, `Select Case`; text packed into numbers; 18 one-letter parameters | Hard to read | Ordinary VB6 within a documented profile (2.9) |
| Immutable UTF-8 strings found by a linear list walk; every value an 8-byte atomic cell; one-dimensional arrays; a tracing collector; recursion capped at 256 calls | Slow, and unlike VB6 | Section 4 |
| A separate VB6 bootstrap compiler and scripts that generate and assemble parts | Two compilers to keep correct; against the build vision | VB6 builds the real compiler; nothing is generated (2.6, 2.11) |

---

## Appendix D: Review items and how each was resolved

One row per item of the three reviews of 2026-12-05 (A safety, B VB6
faithfulness, C buildability). Measurements are in A.4.

| Item | Section(s) changed | Resolution |
|---|---|---|
| A1 | 4.7.1, 4.7.4 | The release sets the count to 1 while `Class_Terminate` runs, drops it after, frees only at 0 (VB6 does the same, RS1). |
| A2 | 4.3.3, 4.7.4 | Borrowing only for temporaries and plain locals that are not `Static`, not a `CallNew` cell, not a `ByRef` parameter, and not also passed `ByRef` in the same call. |
| A3 | 3.14.5, 4.7.1 | Operand temporaries of managed kinds own their value unless no user code can run before their last use; a call on an object read from a global, field, element or `ByRef` parameter holds a count (VB6 measured, RS3). |
| A4 | 4.8.3, 4.9.3, 5.2 | Runtime-core procedures have no stack check and no poll; a thread reports only at polls in user code; native calls inside runtime operations are not quiescent; the poll slow path restores the limit before calling anything (4.9.4). |
| A5 | 4.5.4 | In many-thread mode, `ReDim Preserve` on a shared array copies; retired blocks keep their elements until reclaimed, so a late write is lost, never freed twice or leaked. |
| A6 | 4.5.6, 4.6.3, Q16 | Every array on the access path is locked; a copy, clear or `Variant` store that would free a locked array fails with error 10 (VB6 corrupts memory there, RS6; spec line asked in Q16); a destroyed object's locked block waits for its unlock; `For Each` over an array inside an element copies it, as VB6 (RS6); over a `Variant` variable it locks, with 0-to-DEAD compare-and-exchange. |
| A7 | 4.8.1, 4.8.3, 3.13 | Procedures with frames over 4 KiB are `noinline`; every function carries `"warn-stack-size"="65536"`, turned into an internal error (RS7). |
| A8 | 3.14.4, 4.8.3 | Cleanup, unlock, `SyncLock` leave, release and destroy are runtime core without a stack check, using a reserved 64 KiB part of the margin. |
| A9 | 4.1.3, 4.9.4, 3.13 | Locked state and request words; the slow path re-reads the request after restoring the limit; one global stop lock, a waiting stopper counts as stopped; `CallNew` waits during a stop; polls on every backward jump including `GoTo`, `Resume`, `GoSub`; the cost of a `Declare` call in many-thread mode is stated (about 40 cycles). |
| A10 | 5.1, 3.14.2, 4.10 | Stub duties listed: state switch with stop wait; `FlsAlloc` exit callback; static fallback context; callbacks refused after end step 6; parameter kinds restricted (refusal recorded in Q16); a foreign BSTR copied; segment magic checked before a free. |
| A11 | 4.7.2, 4.7.10 | Atomic flag changes; work stacks reserved, collection abandoned and counts restored if they cannot grow; rule for a candidate list that cannot grow; Terminates of garbage run at a statement boundary, without a `SyncLock` held, outside the allocator; all threads' lists processed; one global trigger count. |
| A12 | 4.4.4 | Fixed target features `+cx16`, no AVX; every `Variant` place `align 16`; no `Variant` in read-only data; the start-up `vmovdqa` choice dropped (RS12). |
| A13 | 4.1.3, 4.5.7, 4.9.3 | Pointers from shared places, the stack limit and the poll word are loaded with `load atomic unordered`/monotonic; every `ByRef` target and array element counts as possibly shared; record copy and clear follow the same rules. |
| A14 | 4.2.2 | Divisor 0 and the smallest value divided by -1 are tested before the divide; range and NaN tested before `cvtsd2si`; `fptosi` and `llvm.lrint` not used. |
| A15 | 4.3.6 | The ANSI copy comes from the allocator with slack and a guard word, never the stack; `ByRef … As String` gets a real BSTR. |
| A16 | 2.10 | One process watchdog with a heartbeat per phase and per work item; nesting limits as diagnostics in both builds. |
| A17 | 4.6.3, Q16 | `LSet` refused for records with managed fields; raw bytes otherwise; the different bytes of differently aligned records noted (RS17). |
| A18 | 4.7.2, 4.7.5 | The pending-release link uses the header slot at +24 after the lock block is freed; never the count word. |
| A19 | 4.8.3, 4.7.4, 4.10, 2.10 | Small foreign stacks get a smaller margin; 64 KiB checked before a `Declare` call; `SetThreadStackGuarantee`; a Terminate that cannot start is skipped with error 28 in `Err`; `End` skips files whose lock is held; the seed reports error 7 as "out of memory". |
| B1 | 4.8.5 | Unqualified class fields are passed `ByRef` by address, with a count on `Me` for the call (RF1). |
| B2 | 2.11, 4.3.6, 5.4, Q12 | Lazy binding with VB6's errors 48, 53, 453 decided (rule 1); the rest is owner question Q12 with options and a recommendation. |
| B3 | 4.4.2, 4.7.6 | Reference `Variant`s live in late-call argument arrays and `ParamArray`s for the call; `Invoke` writes back; measured RF3. |
| B4 | 4.7.6 | Enumeration protocol: member -4, library interface `IEnumVariant` with `NextItem`, library `IUnknown` type, `Collection` provided (S8). |
| B5 | Q9 | COM scope corrected: late binding through an `IDispatch` proxy class later; early binding, COM events and ActiveX controls named as separate, larger work. |
| B6 | 4.6.3, 5.5, 6.3, 10 | `Put`/`Get` of records write VB6's packed image, field by field; header bytes to be probed; a gate added. |
| B7 | 4.7.11, 4.10, 8.3 (S10) | Predeclared form instance; a loaded form keeps the program alive (message loop after `Main`); `DoEvents`; `Form_Terminate` timing stated; interface variables a form implements test the flag. |
| B8 | 1, 4.0, 5.4 | `oleaut32` used on Windows for locale-dependent conversions, as VB6 does; ANSI code page rules for `Asc`, `Chr`, `AscB`, `StrConv` stated. |
| B9 | 3.14 (intro, 3.14.1, 3.14.2, 3.14.3, tests), 9 (preamble) | **Decided by the owner** on 2026-12-05, now spec 3.4 rule 4: `Err.Raise` and `Error` go to the procedure's own enabled, not running `On Error GoTo` handler; under an `On Error Resume Next` written in the procedure they continue with the next statement; otherwise (no `On Error`, or inside a running handler) they leave the procedure. Lowered through the frame's `ErrorMode` (`None`, `ResumeNext`, `Handler`, `HandlerRunning`). Not an open question. |
| B10 | 4.7.2, 4.7.10, Q3 | `ObjPtr` pins an object against the collector; collector-run Terminates save and restore `Err` and the flag. |
| B11 | Q13 | Owner question: `Null` through `Left`, `Trim`, `Mid` (RF11); recommendation: the name without `$` returns a `Variant`. |
| B12 | 4.4.1, 4.7.1, 4.7.7 | Corrected: a `Variant` holding an object is always replaced; an `Object` variable calls the default `Let`, else error 438 (RF12). |
| B13 | 3.14.3, 4.7.9, Q4 | Labelled a UBE choice (VB6 ends the process, RF13) and put into Q4. |
| B14 | 4.10, Q16, 10 | UBE's order of releasing globals defined and recorded as a spec line (Q16); VB6's order measured as irregular (RF14), more probing listed. |
| B15 | 3.14.3, Q14, 10 | Owner question Q14 (`With` as a skipped block; failing `Next`); the `Next` case to be probed. |
| B16 | 3.9 | `RuleFor` takes the compare mode; library comparisons and `Like` receive the calling module's mode. |
| B17 | 4.7.8, 3.14.3, Q4 | 40040 kept by rule 1; whether the statement continues is in Q4. |
| B18 | 3.16.4, Q1 | The warning says that code relying on wrap-around now gets error 6. |
| B19 | 4.6.6, Q2 | A type that contains itself only through a dynamic array keeps value semantics; copying a record shares its boxes, stated. |
| B20 | 3.10, Q15, 10 | Owner question Q15; VB6's literal rule to be probed. |
| B21 | 4.7.3 | `As New` in a shared place is created under a runtime lock with a second test. |
| B22 | 4.3.3 | When the source is the destination, the old block is freed only after the copy. |
| B23 | 4.3.1 | `Mid$` example rewritten: `"abc"` to `"axc"`; `Mid$(s, 1) = "QQQQQQ"` on `"abcd"` gives `"QQQQ"`. |
| B24 | 8.5, 4.10 | Documents to correct at the switch listed; `End` no longer stops threads (it ends the process). |
| B25 | 3.14.5, Q16 | Recorded as a spec line to add (Q16). |
| C1 | 2.9, 3.9, 3.10, 8.3 (S1b), 10 | Measured double rounding (RB1). Shared source has no `Double`; `SoftFloat` on IEEE bits, `Currency` on `Whole`, exact decimal routines on 15-bit limbs, in both builds; a required step S1b before S2's constant gate. |
| C2 | 2.9 | `For Each` removed from the profile; the profile gate flags it (RB2). |
| C3 | 3.16.5, 3.17, 6.3 | Tools run in the build folder with relative paths and fixed names, `-fdebug-compilation-dir=.`, `/opt:lldltojobs=all`; gate builds in two differently named folders at levels 0 and 2 (RB3). |
| C4 | 2.2, 2.3 | The person chooses `bootstrap\bin` in the dialog; the seed explains a failed root search and also searches from the current folder (RB4). |
| C5 | 2.3, 8.3 (S1a), 10 | `.vbp` checked in as the IDE writes it, with an explicit `VersionCompanyName`; the lists gate ignores IDE-only keys; a clean-VirtualBox test of `[VBCompiler]` is required step S1a, with a GUI-subsystem fallback. |
| C6 | 2.9 | Records only `ByRef`; class members with records must be `Friend` (RB6). |
| C7 | 2.9 | `TextBuffer` for large text; accumulating text with `&` in a loop forbidden (RB7). |
| C8 | 8 | Section rewritten: threads after the first self-build (S7); S2 exit gate "the seed runs its own source through P0-P7b with zero diagnostics"; S3 adds minimal text; the seed's self-compile time and the count of unsupported constructs recorded from S3. |
| C9 | 2.6 | The name limit stated; the seed-build gate reports the count and reads "exit 1, empty log" as this limit (RB9). |
| C10 | 2.8 | `HostWhole` converts text digit by digit, never with `CDec` or `CStr` (RB10). |
| C11 | 2.10, 3.4.4, 10 | Explicit nesting limits with a diagnostic in both builds; VB6's own limits to be measured. |
| C12 | 7.2 | Targets kept as estimates; alarms set relative to the first measured baseline, recorded from S3. |
| C13 | 6.2 | Probe runs have a time limit and a "crashed" or "timed out" outcome. |
| C14 | 10, Appendix B (B8) | The "53-bit precision" wording removed; section 10 and row B8 state the measured result. |

**Where I disagreed or chose between the reviewers' options.**

- A7: the review offered "treat `warn-stack-size` as a build error" or "cap
  inlining". A build error would refuse valid user programs at level 2, so the
  design caps inlining (`noinline` above 4 KiB) and keeps the attribute only as
  an internal-error check.
- A10: of "restrict callback signatures or copy incoming", the design copies
  `String`s and refuses objects, `Variant`s, arrays and managed records; a
  foreign caller cannot hand over a valid UBE object, so copying cannot help
  there. The refusal is put to the owner as a spec line (Q16).
- B7: the review said `Form_Terminate` "may be postponed forever". With the
  flag design, references are dropped when variables are written or leave
  scope, as in VB6, and the predeclared variable is cleared at `Unload`, so
  the timing matches VB6 or is earlier; no change beyond stating it.
- B14: the review offered "define UBE's order as a difference or measure
  further". VB6's measured order shows no simple rule, so the design defines
  its own and asks for a spec line; further probing is listed in case the
  owner wants VB6's order.
- B17: the reviewer is right that dropping 40040 had no spec reason; the
  recommendation now keeps 40040.
