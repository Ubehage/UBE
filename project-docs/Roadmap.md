# UBE roadmap

Written by Claude on 2026-12-08, after the owner deleted everything to start
over. The owner answered its questions the same day (at the end). Steps 0
and 1 are done; the next step is step 2.

## What we are building

Your words, from the README and your recorded decisions:

- Visual Basic 6, compiled to small, fast, native 64-bit programs through LLVM.
  Valid VB6 source compiles; "close to C, with Basic's friendliness".
- Your additions: types that contain themselves, multithreading (`CallNew`,
  `SyncLock`), whatever the compiler needs to compile itself (`LongLong`,
  `LongPtr`, intrinsics), silent errors with `WasError`, extensible native
  types, inline assembly, `Exit Loop`, 64-bit arithmetic without VB6's
  16-bit and 32-bit limits, no artificial limits, `Main` as the only start.
- A minimal compiler. `String`, arrays, objects, `Variant` and VB6's functions
  are written in UBE, in the standard library.
- The compiler is written in UBE and builds itself. Anyone opens one VB6
  project, makes it, runs it, and ends with the final compiler. No scripts.
- Source-level debugging. Later a native IDE like VB6's. In the end, other
  operating systems too.

## Why the last attempts failed

1. **The order was impossible.** The compiler's own source uses text and
   arrays everywhere. Those come from the library, and the library came
   later. Step 2 still demanded that the compiler understand its own
   source. Every "bring it forward" and every stop came from that.
2. **Nothing ran for weeks.** The first program that could run was planned
   after months of work. Until then, work was checked only by text dumps.
3. **Too much was designed up front.** 4,400 lines of design, most of it for
   later steps, which no one could keep consistent.

## The rules this plan keeps

1. **Every step ends with real programs that compile and run.** The test is
   their output. Where the program is valid VB6, VB6 builds and runs it too,
   and the outputs must match, except where the language definition says UBE
   differs.
2. **Every step lists what it needs, and all of it comes from earlier steps.**
   An independent agent checks this before the step starts. If an agent finds
   a missing piece, it stops and the plan is fixed with your approval. Nothing
   is "brought forward" quietly.
3. **Design is written one step at a time,** a short note at the start of the
   step, covering only that step.
4. **Building itself comes last in the first phase, not first.** The compiler
   is asked to compile only what the library already has.
5. **The compiler's own source uses a small part of the language** (step 0
   defines it), so that self-building comes as early as possible.

## How the chain works

The compiler is written in a part of UBE that VB6 also understands. VB6 builds
it into the *seed*. The seed compiles test programs from the first step. When
the seed can compile everything the compiler's own source uses, it builds the
compiler, which builds itself twice; the copies must be identical byte for
byte. This is how your "open it in VB6 and compile your way up" works.

## The steps

**Step 0. The definition.** *Done 2026-12-08:* `../lang-doc/language-spec.md`
and `../lang-doc/compiler-source.md`, approved by the owner ("I skimmed it,
and it looks right. Without all the old mess."). A short language definition: VB6, plus your
additions in your own words, plus the list of what the compiler's own source
may use. Nothing else carries over from the deleted documents. The list must
settle, among others:
- VB6 has no 64-bit number type, so the compiler's source works out 64-bit
  values through a small module of its own (built in step 1);
- no VB6 file statements, `Shell`, `Collection`, `Variant`, `Static`,
  `GoSub` or floating point in the compiler's source; the operating-system
  calls it may use, by name;
- text is UTF-16 as in VB6; how source files are decoded;
- whether an `Integer` is computed in 32 bits (your rule) and stored in 16.

*Needs:* nothing (the owner's answers below settle classes). *Done when:*
the owner approves it.

**Step 1. The first program runs.** *Done 2026-12-08:* record and evidence
in `../compiler/first-program.md`. The VB6 project and the seed. The
compiler reads a project of several modules (`Public` and `Private` names
across them), understands numbers (`Byte`, `Integer`, `Long`, `LongLong`,
`LongPtr`, `Boolean`) with all their operators (`+ - * \ Mod`, comparisons,
`And Or Xor Not`), whole numbers worked out in 64 bits (language definition
3.6), variables, `If`, every loop (`For`, `Do`, `While … Wend`), every `Exit`
including `Exit Loop`, procedures with `ByVal` and `ByRef`, calls and
`Declare` with numbers, and makes an `.exe` through LLVM. The
library's start code calls `Main` and ends the process. Also in this step:
- the 64-bit number module of the compiler's own source;
- starting and linking with no C runtime: the entry point, the link options,
  import libraries for `Declare` made with LLVM's own tool, how the library
  is found and included in every build, and how LLVM's hidden calls (copying
  and clearing memory, large stack frames) are served; one LLVM version,
  pinned;
- a failing operation (overflow, division by zero) abandons its statement
  silently from the start, which is already the final rule; reading the
  error comes in step 3;
- the test setup: one small test-output module with a VB6 version and a UBE
  version, so the same test program runs in both and the outputs are
  compared automatically.

*Needs:* step 0. *Done when:* test programs run and give the expected
results, the same as VB6 where they are VB6.

**Step 2. Programs can print, and be debugged.** Records (`Type`), `Enum`,
`Const`, fixed-size arrays, `Select Case`, `With` on a record, records as
function results, `Declare` with records and arrays.
The library prints numbers to the console. Line-level debug information.
*Needs:* step 1. *Done when:* test programs print what VB6 prints, and a
script running LLVM's debugger (`lldb`) stops on the right source lines.

**Step 3. Silent errors.** `Err.Number`, `Err.Raise`, `WasError`, `On
Error`, `Resume`, overflow as error 6, results beyond 64 bits carried on in
128 bits (language definition 3.6), a failed condition counting as False.
`Err` is a library module, so this needs no text yet; `Err.Description`
comes with step 5. Also: labels and `GoTo`, `Optional` parameters, and how
an error travels to a caller (decided in this step's note, because step 4's
cleanup depends on it).
*Needs:* step 2. *Done when:* test programs behave as your rules say, and as
VB6 where the rules say "as VB6".

**Step 4. Native types.** Your `Native Type` block: fields, operators,
conversions, copy and end procedures called at the right moments, also when a
statement fails. Reading and writing memory by address. The library's memory
allocator (out of memory is error 7). Records that hold native-type fields
get their copy and end code made by the compiler; a type can be told its
element type (for the arrays of step 6); native-type values as function
results and `ByRef` arguments.
*Needs:* steps 1-3. *Done when:* test programs with their own types (money,
a type that owns memory) print the right results and free every block they
took, also after errors.

**Step 5. Text.** `String` written in the library as a native type: text in
quotes, `&` (also with numbers), `Len`, every comparison, `Mid$`, `Mid$ =`,
`Left$`, `Right$`, `InStr`, `Space$`, `ChrW$`,
`AscW`, number-to-text and back, `Err.Description`, `StrPtr`, `VarPtr`.
Comparisons are binary. "Hello, world".
*Needs:* step 4. *Done when:* test programs print the same text as VB6.

**Step 6. Arrays.** Dynamic arrays as a library type: `ReDim`, `Preserve`,
`LBound`, `UBound`, `Erase`, arrays of records and of text, several dimensions,
64-bit bounds, error 9.
*Needs:* steps 3-5. *Done when:* test programs match VB6.

**Step 7. The compiler builds itself.** The rest of what the compiler's own
source uses (from step 0), text and arrays passed to `Declare`, and the
compiler's file and process access written in UBE (Windows' Unicode calls,
the same in the VB6 and the UBE build). The link is made repeatable (no time
stamps), so identical source gives identical files. The seed builds the compiler; it builds itself twice; all copies are
identical. From here, the self-build time is recorded after every change.
*Needs:* steps 1-6. *Done when:* the three copies are identical and the time
is recorded.

**Later steps, in this order:** floating point (`Single`, `Double`), then
`Currency`, `Date`, `Decimal`, `Variant`; classes and objects; threads, with
the compiler itself building on many threads; types that contain themselves;
the rest of VB6 (files, `GoSub`, `Static`, `Collection`, …) and inline
assembly; forms, the debugger and the IDE; other operating systems. Each one
gets its "needs" and "done when" before it starts.

## The owner's answers (2026-12-08)

1. **One compiler that runs in VB6 and is UBE.** The owner: "Can we make one
   compiler that runs in VB6 and is UBE? That would be awesome, absolutely. I
   am also happy with a bootstrap-level. Whatever is most realistic to get
   working." Decided: the compiler is written once, in the part of UBE that
   VB6 also understands; VB6 builds it, and it builds itself. No second
   bootstrap compiler.
2. **Classes in the compiler's own source.** The owner: "Avoid classes may be
   a strong word. But yea, almost all of the compiler can be build in
   modules." Decided: modules only until the compiler builds itself (step 7).
   After classes are built, a class may be used where it is clearly the
   better tool.
3. **Tests may run on the owner's PC.** The owner: "If it doesn't interfere
   with the desktop, you may always run safe tests." The VB6-built compiler
   and the test programs run on the PC, hidden, without windows. VB6 itself
   still runs only on the build machine. Recorded in `../Agent-permissions.md`.
4. **The root `CLAUDE.md` is corrected.** The owner: "Please change those."
   The rule that let agents bring later features forward is replaced by "stop
   and fix the plan", and the references to deleted files are gone.
