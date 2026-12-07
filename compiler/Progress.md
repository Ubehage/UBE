# Compiler: the task in hand

This file holds only the task that is being worked on, its plan, its state
and what is needed to resume it. `../Hierarchy.md` says what each planning
file holds. The steps and what is finished are in [Roadmap.md](Roadmap.md).

## The task in hand: the rest of step S2

The VB6 bootstrap, the first part of step S2 of
[`../project-docs/Target-Design.md`](../project-docs/Target-Design.md)
section 11.3, is finished and verified on the VB6 virtual machine (2026-12-06).
Its record, evidence and fixes are in
[`../bootstrap/README.md`](../bootstrap/README.md), "Verification".

### Rules for working on S2 (read before writing anything)

1. **Take the first open item of the work order below, and only that one.**
   Do not skip ahead, reorder, or start an item "while waiting".
2. **S2 code is shared source**: valid VB6 within the profile of
   Target-Design 5.7, which VB6 builds into the seed. The one exception is
   work item 4 below: the library's own `WholeArithmetic` and `Machine`,
   written in full UBE (`LongLong`, intrinsics). Nothing can compile full UBE
   to a program before step S3, so it is written only after the seed's front
   end exists. Its S2 gate is that the front end checks it with zero
   diagnostics; it first runs in S4 (gate "Whole agrees", UBE build).
3. **Name the gate before writing the code.** For each item, write down
   first which gate tests it, what that gate checks, and how it runs on the
   VB6 machine. There are two ways:
   - a test `.vbp` in the gate folder that includes the module and a test
     module, as `tests/whole-agrees` does;
   - or the seed itself, through `/dump` output and diagnostics.

   If no gate can test it now, do not write it. Stop, say why, and ask.
4. **An item is finished only when its gate has passed on the VB6 machine.**
   Record here the exact commands, the check counts and the result. "It
   compiles" or "it looks right" is not finished. Parse-checking PowerShell
   is not running it.
5. **VB6 runs only on the VB6 machine**, never on the owner's PC. See
   "Working on the VB6 machine" below.
6. **When the plan seems wrong or impossible, stop and say so.** Do not work
   around it, and do not write code that cannot be tested in the hope that
   it will be.

### Work order for S2 (11.3)

1. [x] **`OperatorRules`** (Target-Design 6.9): the one table of result
   kinds and conversions for operators. Shared source,
   `../std-lib/src/portable/OperatorRules.bas`, listed in
   `../bootstrap/UBE-Bootstrap.vbp` and in `../std-lib/UBECore.UBE`;
   `Compiler.UBE` gets it with the library (5.10). Verified on the VB6
   machine 2026-12-06, all gates passing. Record:
   [`../std-lib/tests/operator-rules/README.md`](../std-lib/tests/operator-rules/README.md).
2. [~] **`SoftFloat`** (6.9): exact `Single`/`Double` arithmetic and
   conversions on IEEE bits held in a `Whole`, used by the constant folder.
   Shared source, `../std-lib/src/portable/SoftFloat.bas`, in the `.vbp` and
   `../std-lib/UBECore.UBE`; `Compiler.UBE` gets it with the library (5.10).
   Gate: the floating-point folding gate of 11.3 (VB6 build),
   `../std-lib/tests/soft-float/`, with SSE2 (64-bit PowerShell) and exact
   arithmetic as the reference. Written and run on the VB6 machine
   2026-12-07: all eight gates passing; the gate 41 of 41 checks on
   12,957,574 cases in 325 s. Record (commands, counts, measured cost,
   decisions):
   [`../std-lib/tests/soft-float/README.md`](../std-lib/tests/soft-float/README.md).

   **Not finished: an independent review (2026-12-07) found the defects
   below.** Fix them all, add each test named, run all gates on the VB6
   machine again, then mark this item [x], move the evidence to the gate
   README and update `Roadmap.md`, `../Workplan.md` and the root README
   status. Confirmed defects:
   - **Crash (VB6 error 6) on a large decimal exponent.** `SoftFloat.bas`
     about line 2416 (`Bits - 1 + 3 * Power10 > 1100`) and 2435
     (`Bits + 3 * Power10 < -1200`): `TextToParts` lets `Exponent` reach
     999,999,999 (about line 2545), so `3 * Power10` overflows a Long once
     its size passes 715,827,882. Fails: `TextToDouble("1E715827883")`,
     `TextToDouble("1E-800000000")`, `TextToSingle("1E999999999")`. The
     same path is reached by `DecimalToDouble`/`DecimalToSingle` with a
     `Places` outside 0-28, which nothing checks. Fix: cap or saturate the
     exponent in `TextToParts`, decide infinity or zero in `ScaledToParts`
     before multiplying, reject a bad `Places` (error 5 or 6, decide and
     record). Add to the gate's edges: `1E715827883`, `1E-715827883`,
     `1E999999999`, `1E-2147483648`, and a Decimal with `Places`
     1000000000.
   - **Wrong comment, `SoftFloat.bas` about lines 344-345:** "every finite
     Single fits" in 128 bits is false; Singles from 2^127 (`7F000000`) up
     give error 6 from `SingleToWholePair` (the code and gate are right).
     Fix the comment and say in Target-Design 6.10 or the interface that
     `\` and `Mod` on such a Single go through `SingleToDouble` and the
     Double path.
   - **CStr layout off by one in the text:** the new `NUMBERS.md` section
     and the `FormatDigits` comment (about line 2368) say the exponent form
     starts at 15 (7) whole digits; the code and oleaut32 start it at 16
     (8). Fix both texts.
   - **Spec section 4 lacks two lines** (6.9 requires a line for each
     difference from VB6): (a) `CStr` of a Double or Single follows the
     64-bit oleaut32, which differs from VB6 in the last digit for some
     values and writes `-0` where VB6 writes `0`. VB6 programs do make -0
     (`d = -d` with `d = 0`), so correct the `NUMBERS.md` sentence that
     groups -0 with infinities and NaNs. Decide on the merits whether the
     run-time `CStr` maps -0 to `0` like VB6; `SoftFloat` follows that.
     (b) Decimal to and from Double/Single use the exact rules, not
     oleaut32. VB6's own 32-bit results were never measured; say whether
     an S1 probe will measure them.

   Smaller findings, also to fix:
   - Commit the one-off VB6 `CStr` probe and its comparison script under
     `vb6-measurements/probes/`, so the new `NUMBERS.md` section can be
     reproduced.
   - Gate edges for the `^` range rules: |y| at 2^31 - 1, 2^31, 2^31 + 1,
     just below and at 2^64, just above and below 2^-500; and a random
     class with x within about 2^-40 of 1 and y up to 2^63.
   - Gate edges for the `CStr` layout: `999999999999999.5`, `1E15`,
     `1E-15`, `0.000000000000001`, powers of ten and their neighbours.
   - `RoundingRemainder` (about line 1659) can index `Target` below 0 when
     the rounded value is subnormal and inexact, or infinite; no path is
     known, but guard it (zero remainder).
   - `check.ps1` should check that every one of the 36 operation groups is
     present with a minimum count, and that `results.txt` has no more lines
     than `cases.txt`. Remove the duplicate `$bits = ...` lines (about
     86-87 and 119-120).
   - Text: Target-Design 6.9 says all three `^` ranges were found by the
     gate (only 2^-500 and 2^64 were; the 2^31 rule came from a prototype);
     the section 12 row "`SoftFloat`'s speed through the VB6 `Whole`" is
     now measured; the gate README's "about 4 in 1,000 Doubles" comes from
     a biased sample; the root README must not say "processor" bits for
     text, Decimal and `^` cases.

   The review judged the design choices sound: the three `^` range rules,
   `CStr` following the 64-bit oleaut32, exact Decimal conversions, NaN to
   Currency/Date giving error 6.
3. [ ] **The front end, P0-P7b** (6.2-6.12), one pass at a time, with
   diagnostics (6.20) and `/dump`. Each pass lands with its gate, which runs
   the seed on sample sources and compares the dump or the diagnostics.
   `HostWork.RunWork` and `CompilerWork.DoWork` come with the first parallel
   job.
4. [ ] **The library's own `WholeArithmetic` and `Machine`**, in full UBE
   (5.6, 2.5), in `../std-lib/src/portable/`. They make
   `../std-lib/UBECore.UBE` a valid project. Start this item only when the
   front end (item 3) exists. Gate: the seed's front end checks
   `UBECore.UBE` with zero diagnostics. Their results are checked against
   the seed's `Whole` in S4.
5. [ ] **A minimal UBE host** in `host/` (5.6, 11.3), listed in `Compiler.UBE`
   after the shared source. Same public names and signatures as
   `../bootstrap/host/`. With no code generation in S2, its gate is that the
   seed's front end accepts `Compiler.UBE` with it and the library.
6. [ ] **The S2 exit** (11.3): every S2 gate passes, ending with the seed
   running its own shared source through P0-P7b with zero diagnostics, and
   the seed's front-end time recorded.

S1 (the VB6 comparison suite) runs alongside, under the same rules.

## Carried over from the bootstrap

- **A valid build is refused for now.** `CompilerCommand.Run` checks the
  command line and finds the root, the project and LLVM, then refuses every
  valid build with "the compiler's passes are not built yet" and exit code 2.
  That refusal is the one place where the first pass plugs in, and the step
  that adds the first pass removes it. The gates that expect it change in the
  same step: `command-line`, `chain` and `internal-errors` (`$notBuilt` and
  the "passes are not built yet" patterns).
- **`HostWork.RunWork` and `CompilerWork.DoWork` are missing on purpose.** VB6
  cannot build a call to a procedure that does not exist, and a stub module is
  not allowed.
- **`../std-lib/UBECore.UBE` lists only `OperatorRules` and `SoftFloat`** so
  far; it is not a complete library project until `WholeArithmetic` and
  `Machine` (item 4): `OperatorRules.NarrowestKind` and all of `SoftFloat`
  use the type `Whole`, which in the library comes from `WholeArithmetic`.
- **`HostLimits` holds the design's values** (256 blocks, 512 expression
  levels) until the seed's stack use per nesting level is measured on the
  walks of S2 (Target-Design section 12).
- **The `UBEnnnn` codes of Target-Design 6.20** do not cover the command line
  yet.
- **S1a, still open:** whether saving the project from the IDE on a clean VB6
  keeps `VersionCompanyName=""` (5.2). This needs File > Save in the IDE on
  the VB6 machine.

## Working on the VB6 machine

VB6 runs only on the VirtualBox machine `UBE Build W11` (the owner,
2026-12-06: "Wait for the VB6 machine."; "It is yours, you have full ownership
of it. I will never click in it, I will only watch. Run it hidden when you
can."). It runs Windows 11 Pro 24H2 64-bit, with VB6 at the same path as in
`../VB6.md` and LLVM 23.1.3 in `C:\Program Files\LLVM\bin`. Its snapshot
"Prepared for builds" is the clean starting point.

- Start it with `VBoxManage startvm "UBE Build W11" --type headless`. It logs
  in by itself as `Ubehage`.
- Run commands with `VBoxManage guestcontrol "UBE Build W11" run --username
  Ubehage --password ""`. From Git Bash, set `MSYS_NO_PATHCONV=1` and write
  guest paths in single quotes; the arguments after `--` do not include the
  program's own name.
- Copy the repository in with `git archive --format=zip HEAD` and
  `guestcontrol copyto`, unpack it with `Expand-Archive` to
  `C:\Users\Ubehage\UBE`, and run the gates there.
- When done, shut it down from inside (`shutdown.exe /s /t 0` through
  `guestcontrol`), then restore "Prepared for builds". Never take a snapshot
  while it runs: a live snapshot hung for over 12 minutes on 2026-12-06.
- VB6 there shows a harmless "Data View" automation-error box at every start;
  the gates' dismisser closes it.
- Every VB6 an agent starts is closed again on every path (`/make` only, or
  the gates' `-IdeLoad` check on a copy).
