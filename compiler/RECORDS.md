# Compiler verification records

This file keeps the verification records of finished work that has no feature
document of its own. Each section was written when the work was done; later
sections of the project may supersede the compiler identities and counts in it.

## Records moved from compiler/Progress.md on 2026-11-30

These sections were moved here unchanged when `Progress.md` was reduced to the
active task.

### Completed: compiler project location — 2026-11-27

Owner directed moving the project into compiler/. `compiler/Compiler.UBE` is
now authoritative; compiler inputs use src/ and library inputs ../std-lib/.
Packaging resolves paths relative to this manifest and retains repository
containment and source identity checks. Build/rebuild scripts use staged
self-contained manifests. The direct repository-build switch was removed:
parent-directory Source paths are not admitted by the current source compiler.
Automatic library discovery remains unimplemented. No source-language change
is made to accomplish the move. The older direct-root-build evidence below
records the previous layout and is not a claim about direct builds after this move.

`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passes 483 assertions. Evidence: `%TEMP%/ube self-host sources
af6031dd-27e7-41f3-8e48-250e402b27d2`.

`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b9d3c241-23a1-46db-8784-8f7377ac18d3/generation-2/UBE.exe"`
passes both staged builds (35945/36124 ms), current source/asset parity, identical
LLVM and native equality except the COFF timestamp. Evidence:
`%TEMP%/ube compiler rebuild 06eca12a-31b9-4645-a86e-3dc02bda005e`.
Final executable SHA256:
`CBCA42A7FFAD92AD48A7975773415873CD7F70CAA8465EF4B5C8B379D0CAB01B`.
Relocation is complete. These results qualify the staged build path, not direct
compilation of sibling-library Source entries.


### Completed: checked-in compiler project — 2026-11-27

Owner request: make the compiler an actual UBE project and confirm it compiles.
Root [Compiler.UBE](../Compiler.UBE) owns all 65 ordered inputs. Its root location
keeps compiler and standard-library sources within the existing manifest tree
contract. Packaging reads this list; its Library/Exe fixture modes remain.
`-RepositoryProject` selects direct checked-in input in build/rebuild scripts,
requires the declared Optimization 2, records the actual invocation/project hash,
and checks project/source hashes before and after the build.

All commands below use `rtk proxy powershell -NoProfile -File`.

- `bootstrap/tests/self-hosting/package-check.ps1`: PASS 483 assertions, including
  root-to-package ordered source identity, byte/hash parity and refusal controls.
  Evidence: `%TEMP%/ube self-host sources 186c7207-6bd2-42f2-acea-92b9b95a8f2c`.
- `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild 97b47838-ae5e-43b6-94dd-45ef39c127d2/generation-2/UBE.exe" -RepositoryProject`:
  PASS, both self-builds built directly from root Compiler.UBE in 37010/36718 ms.
  Sources/assets match current repository; emitted LLVM is byte-identical; native
  differences are restricted to COFF timestamp at offset 128. Evidence:
  `%TEMP%/ube compiler rebuild b9d3c241-23a1-46db-8784-8f7377ac18d3`.
  Both build-input.json records identify the root manifest, SHA256
  `DF6A9FD2736F72ED756AE108EF5F286DC646C7BDDFA599FA1F32F88C44AEB566`.
  Final executable SHA256:
  `6409E61F444993625237C6A7A12AB50DA1B86A32CBB07CE73E8D769206CC58A1`.

- `bootstrap/tests/self-hosting/check.ps1 -CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b9d3c241-23a1-46db-8784-8f7377ac18d3/generation-2/UBE.exe" -BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube escape capacity e0874b0b-5f73-44cd-8072-0af838a0162f/seed/UBE-Bootstrap.exe" -CompilerOnly`:
  PASS 518 CLI assertions, including source execution, diagnostics, failed-build
  output preservation and recovery. Earlier seed acceptance is explicitly reused.
  Evidence: `%TEMP%/ube compiler conformance 917f8223-298f-43b6-b999-dabd76c44860`.

This owner-requested build gap is complete. Resume the existing complete-language
roadmap when the next increment is selected. Compiler source/language semantics are
unchanged. Build instructions and initial-compiler/LLVM prerequisites are in
[README.md](README.md); no compiler binary is bundled in the repository.


### Completed: checked integer operations and Unicode scalar codecs

Owner requested the next language/library increment, its qualification, root
README update and GitHub main publication. The dependency audit found ordinary
String requires the separate precise managed-memory architecture; byte-oriented
UTF-8 validation existed, but reusable scalar decoding/encoding and checked
integer `*`, `\`, `Mod` were missing. These foundational operations now pass
qualification under Roadmap.md's complete-language item. Managed String design is
recorded in TEXT-SUPPORT.md, not approved or claimed implemented by this task.

Concrete scope: both compiler paths admit/fold/lower the three integer operators
with the frozen EBNF precedence and existing promotion, error and evaluation
rules. `*` binds less tightly than `\`, which binds less tightly than `Mod`.
Zero division/remainder reports Err 11; overflow reports Err 6; minimum signed
value Mod -1 is successful zero, while its integer division overflows.
`/` and `^` still require floating-point support and remain rejected.

The library deliverable is `Utf8.TryDecodeScalar` and `Utf8.TryEncodeScalar`,
ordinary UBE algorithms over existing counted Byte storage. Exact declarations,
failure/publication and threading contracts are in ../std-lib/UNICODE-SCALARS.md.
No new runtime ownership architecture, generic built-in function semantics or
third-party dependency is introduced. Existing UTF-8 validation is reused.

Completed evidence: narrow original rejection; independent O0/O2 integer oracles
and negative/failure tests; exact UTF-8 vectors and exhaustive valid scalar
round trips plus independent encoding oracle, malformed inputs, bounds and
unchanged outputs; both bootstrap and actual UBE paths; prior UTF-8/scanner
regressions, actual lowering/import checks, successive self-build/conformance
and concurrent compilation. The next dependency candidate is managed String;
TEXT-SUPPORT.md records the required design/approval work, not a new active
implementation commitment.

Work ownership: production arithmetic in compiler/src and templates; bootstrap
parity in bootstrap/src; independent arithmetic gate in
bootstrap/tests/integer-operations; library/codecs and integration with root.

#### Verification checkpoint

The final seed is `%TEMP%\ube source semantics cf7c9be7-1c06-4b32-8910-5fb75d3b6825\build\UBE-Bootstrap.exe`;
the initial final UBE compiler is `%TEMP%\ube integer codec compiler final\UBE.exe`.
Runtime parity remains 152116 bytes and 42 reviewed imports. The expanded
catalog has 177 templates / 24032 bytes / checksum 1886443.

`rtk proxy powershell -NoProfile -File bootstrap/tests/integer-operations/check.ps1 -CompilerExe <compiler>`
passed at O0/O2 with both final seed and actual UBE compiler. Evidence:
`ube integer operations 645ccce3-c497-4764-8be9-bc1df83a562c` and
`ube integer operations b5b11006-35b7-4caf-b0e3-17f5ffc660e8`.
The gate checks all integer widths, promotion and intermediate/narrowing
overflow, signs/extrema, constant/runtime agreement, exact evaluation and
failure order, handler/default continuation, changed-input rejection and
recovery. Sixteen numerical/Mod-spacing negatives preserve prior IR and EXE.
Pre-change actual UBE rejection plus an accepted addition control is retained
in `4ff6605a-5478-4ea5-a785-78a161bb7b86`; the independently reproduced spacing
bug is `fca7b2fa` (full IDs in the gate README).

`rtk proxy powershell -NoProfile -File std-lib/tests/unicode-scalars/check.ps1 -CompilerExe <compiler>`
passed for the same seed and UBE compiler in
`ube unicode scalars f621e0e5-196e-4e61-9ac2-adfa0456a7da` and
`ube unicode scalars 93bbd1ea-ca54-4058-9257-dd3572c2800e`.
Each checks 35 boundary/malformed/span/publication groups, all 1,112,064 valid
scalar round trips and exact independent .NET UTF-8 bytes at O0/O2, plus a
changed-scalar negative control. The helper algorithms contain no shared
mutable state and add no dynamic allocation or new runtime ownership model.

Regressions on seed 79867c1f (before the sole final malformed-Mod spacing fix):
source-scanning/check.ps1 passed 86 groups (`52807993-ee25-4923-920e-6bf977bc1822`),
source-scanning/utf8-check.ps1 passed 37 cases at O0/O2 plus changed input
(`1b5da3f6-95c8-4b1a-b7a0-8cf139bf5daa`), native-values/check.ps1 passed 38
UBE fragments / 119 vectors and negative control
(`6c29a3fd-d77a-48f1-b607-b8a3bc65d9d7`), llvm-format/check.ps1 passed 177
exact templates and malformed/negative controls (`6600acb3-7797-4820-b217-0545f6347408`).
Full native-lowering/check.ps1 passed
(`211577be-a565-43c8-bbe7-ba5349776c36`), including actual O0/O2 compiler objects,
reviewed imports, language/system behavior, 11 CallNew fault sites and all 54
dynamic-storage groups. The full concurrent-compilation/check.ps1 passed
(`de75a800`, full ID in the integer gate README), including isolated native
backend timeout followed by recovery. No idle performance result is claimed
for these concurrently executed regressions. All commands used `-BootstrapExe
<79867c1f host>` and the normal RTK PowerShell prefix.

After the spacing correction, source-semantics/check.ps1 passed 76 cases on
the final seed; source-scanning/syntax-check.ps1 passed 13 cases
(`fbb735c0-8a79-4d0d-86d2-3887b41d7fb6`). Final successive self-builds and common
conformance passed with the frozen corrected sources. The common corpus now
includes nine families, adding the arithmetic and Unicode fixtures.

Final commands from the repository root:

```powershell
$seed = 'C:\Users\Ubehage\AppData\Local\Temp\ube source semantics cf7c9be7-1c06-4b32-8910-5fb75d3b6825\build\UBE-Bootstrap.exe'
$initial = 'C:\Users\Ubehage\AppData\Local\Temp\ube integer codec compiler final'
$rebuilt = 'C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild 30c8f236-462a-4e4f-a55d-7cf29fe9b408'
rtk proxy powershell -NoProfile -File bootstrap/tools/build-compiler.ps1 -CompilerExe $seed -Destination $initial
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "$initial\UBE.exe"
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-2\UBE.exe" -BootstrapExe $seed
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe "$rebuilt\generation-1\UBE.exe" -BootstrapExe $seed -CompilerOnly
```

Every command exited zero. Host build took 17200 ms; successive actual
self-builds took 16563/16597 ms (observations, not an idle comparison).
Verified source ledgers and all native assets match repository bytes.
Both self-builds emitted exact LLVM SHA256
`32A09DCAE7FFD77A2947C31CA960EC138569186F940FBF42B029FB1BBC99C044`.
Their native images differ only in the documented four-byte COFF timestamp at
offset 128; normalization of that field alone yields exact bytes.
Final common conformance passed 1004 assertions for seed and the second self-build in
`ube compiler conformance a86e5700-daba-48f3-972d-f638c16dd0e3`, plus 518 for
the first self-build in `ube compiler conformance b96072e6-6af5-4ca1-9812-d8c99fef8ebf`.
These cover O0/O2 native behavior, repeated exact IR, malformed source,
identity guards, failed backend output preservation and recovery, including
the real timeout policy. No new runtime or third-party dependency was added.

The following records are earlier completed increments; their next-step
statements describe the handoff at that time.


## Unfinished work moved from compiler/Progress.md on 2026-11-30

These sections describe work that was paused, not finished. They were moved here
unchanged so that `Progress.md` holds only the active task. `Roadmap.md` lists
what remains of them under "Paused earlier work". Compiler identities, counts
and "resume here" instructions in them are out of date; the language rules in
them are superseded by `../lang-doc/UBE-language.md` where they disagree.

### Paused: Earlier task: code clean-up — started 2026-11-30

The owner approved refactoring (not rewriting) the compiler and UBECore: named
constants in place of bare numbers, then readability, with behavior unchanged.
The architecture-review work in the sections below stays paused.

**Baseline, 2026-11-30.** From a fresh VB6 build of the current sources:

- `bootstrap/tools/build-from-vb6.ps1 -Verify` passes; the compiler's own LLVM
  has SHA256 `75FE785C37CFCB04A9D9167E59EC84E722CC011B0EFF197EED0A16557FB5A8FE`.
- `bootstrap/tests/self-hosting/check.ps1` passes 1004 assertions.
- `bootstrap/tools/run-gates.ps1`: 94 gates passed and 45 failed on the first
  run. 17 failures were stale test projects and are repaired (the removed `^`
  number suffix, and the default debug-information warning). Still failing:
  - Three bootstrap gates had one stale case each and are repaired
    (`source-semantics`, `native-compilation`, `host-ide`). Nineteen others were
    retired with the owner's approval; the list and reasons are in
    `../bootstrap/RECORDS.md`.
  - `compiler/tests/debug-capability/check.ps1`: the API regression already
    listed as the first resume task below.
  - `bootstrap/tests/concurrent-compilation/check.ps1` and
    `runtime/tests/managed-text/support-install-check.ps1`: both stop because
    `library\UBECore.UBE` is not found beside the compiler under test. This
    belongs to the unfinished automatic standard-library discovery work below.
  - `compiler/tests/ide-context/loading-check.ps1`: a control returned 4,
    expected 0, in the first run. It passed in the full run below without a
    change aimed at it. Not diagnosed; treat it as possibly intermittent.
  - `bootstrap/tests/host-ide/check.ps1`: passed after its repair, then timed
    out in `VB6.EXE /runexit` three times later the same day. The bootstrap
    sources did not change in between; the workstation was locked during the
    failing runs. The cause is not confirmed. Rerun it on an unlocked desktop.

**Full gate run after the shared constant modules, 2026-11-30.** Compiler built
from the changed sources by the seed and then by itself. Rebuild comparison
passes (LLVM SHA256
`1F68DDFF69E1B2FC57D836264214BC303D4DAA6438B4A1AA22E05ACEDEDCEAA8`), 1004
conformance assertions pass, and `run-gates.ps1` gives 112 passed, 7 failed,
26 skipped. Three of the seven were fixed module lists that lacked the shared
modules (`byte-text`, `llvm-format`, `self-hosting/package-check`); they are
repaired and pass when rerun. The other four are `debug-capability`,
`concurrent-compilation`, `support-install-check` and `host-ide`, described
above.

**Fixed module lists.** Gates that compile through the seed name every module
file they need. When a UBECore module starts using another module, add that
module to every list that names the first one. Search the test scripts for the
module name; `CharacterCodes` and `ErrorNumbers` go first in each list.

**How each clean-up step is verified.** Byte-identical LLVM is not usable as a
check: the compiler numbers every declaration and embeds source positions, so
adding one constant changes thousands of lines. Each step is verified by:

1. `runtime/managed-source-identities.ps1 -Write` when a file listed in
   `runtime/managed-support-sources.txt` changed.
2. `bootstrap/tools/build-compiler.ps1` with the seed, to prove the VB6 path
   still builds the sources.
3. `bootstrap/tests/self-hosting/rebuild-check.ps1`, started from a compiler
   that was itself built from the changed sources. Started from an older
   compiler it fails, because support sources are compiled into every program
   and need one build to settle.
4. `bootstrap/tests/self-hosting/check.ps1` and the gates that cover the module.

**Done.** `std-lib/src/portable/Utf8.bas`: 19 named constants replace 32 bare
numbers. Steps 1–4 pass; `std-lib/tests/unicode-scalars/check.ps1` round-trips
all 1,112,064 scalars at O0 and O2.

**Done.** Two shared public constant modules in `std-lib/src/portable/`, by the
owner's decision: `CharacterCodes.bas` (ASCII character codes) and
`ErrorNumbers.bas` (the VB6 run-time error numbers UBECore reports). They are
the first two sources in `std-lib/UBECore.UBE`, `compiler/Compiler.UBE` and
`runtime/managed-support-sources.txt`. Other modules write
`CharacterCodes.Comma` and `ErrorNumbers.Overflow` in full.

**Done.** `InvariantNumbers.bas` and `ByteText.bas` use the shared modules and
a few private constants. Verified by the full gate run above.

**Done.** Two more shared public constant modules, registered directly after
`ErrorNumbers.bas` in the same three lists:

- `FileFailures.bas`: the values file operations report through `Failure`, as
  `../std-lib/FILE-BYTES-CONTRACT.md` defines them.
- `FloatFormats.bas`: the fixed numbers of the IEEE Single and Double formats,
  the `Kind` values of `BinaryFloatValues.TryDecode`, and the scratch size
  `BinaryFloat.TryDecimalDigits` needs.

`ErrorNumbers.bas` gained `DeviceIOError` (57) and `FileAlreadyExists` (58).

**Done.** The rest of UBECore: `WindowsPaths`, `WindowsArguments`,
`WindowsImages`, `FileBytes`, `StandardStreams`, `BinaryFloat`,
`BinaryFloatValues`, `BinaryFloatMath`, `BinaryFloatText`, `BinaryFloatPower`,
`Text`, `TextPublication` and `ByteBuffers`. `BinaryFloatMath` now has public
names for its `Operation` argument and `StandardStreams` for its `Stream`
argument. Bare numbers in UBECore outside constant declarations went from about
700 to about 150; most of those left are the number 2 in binary arithmetic.

Verified on 2026-11-30 with a compiler built from the final sources by the seed
and then by itself:

- `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <UBE.exe>`
  passes; successive compiler LLVM is byte-identical, SHA256
  `8438F71471BAAB45A0A7A781C84B79AFB77DE911CABC64A782F0849BB2EEDF3B`.
- `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>`
  passes 1012 assertions. The count rose from 1004 because its `UnicodeScalars`
  case now lists two shared modules.
- `bootstrap/tools/run-gates.ps1`: 114 passed, 5 failed, 26 skipped. Four
  failures are the known ones above (`debug-capability`,
  `concurrent-compilation`, `support-install-check`, `host-ide`). The fifth was
  the conformance gate itself, whose `UnicodeScalars` case lacked the shared
  modules; it is repaired and passes as shown in the line above.

Left as numbers on purpose, because their reason is not recorded and a name
would be a guess: four bounds in `BinaryFloatPower.Exact` and `TryFinite`
(11, 13, 34 and 12), and the bounds of fixed-size local arrays.

**Found, not changed.** Two `Failure` values disagree with
`FILE-BYTES-CONTRACT.md`. `WindowsPaths` reports 3 for an allocation failure
(the contract says 8, and 3 means "open failed"); its test README documents 3.
`WindowsImages` reports 16 for "not a valid image" (the contract says 16 means
"flush failed"). Both now have a private named constant with a comment. Changing
the values is a behavior change and needs the owner's decision.

**Declaration numbers in `support-roles-check.ps1`.** That gate compares
hand-counted declaration numbers for `Text.bas`, `ManagedMemory.bas` and
`BinaryFloatPower.bas`. Adding or removing a module-level declaration in one of
them shifts the expected numbers. A wrong number for the power function exits
with 18 plus the case number, which reads like the probe's "unexpected error"
code but is the eleventh role mismatch.

**Done.** The compiler's 20 bare runtime error numbers (`SetError(5)`,
`Err.Raise 5` and the like, in `CompilerAssets`, `NativeBackend`,
`NativeToolArguments`, `OutputPublication` and `SourceScanner`) use
`ErrorNumbers`. Verified on 2026-11-30: the seed and the self-built compiler
build the sources; `rebuild-check.ps1` passes (LLVM SHA256
`63B583DB773F3671CB269F8C1FB7385B082DBD748A4988FE3C49A8BE81CBD031`);
conformance passes 1012 assertions; `run-gates.ps1` gives 114 passed, 5
failed, 26 skipped. The fifth failure, `source-scanning/allocation-check.ps1`,
lacked `ErrorNumbers` in its module list and passes after the repair.

**Done.** The compiler's fixed text is readable. The owner chose the order on
2026-11-30 (readable text first, then the diagnostic numbers) and left the
design to Claude. Decision: a readable catalog and a generated module, not
`String` literals in the compiler source. Reasons:

- `Bytes = "text"` is not available: `lang-doc/conversion-table.md` lets arrays
  assign only from the same element type and rank.
- A `String` literal in a compiled UBE program is a managed allocation on every
  evaluation (`NativeText.Literal` calls `Text.FromUtf8`). Using `String` in the
  compiler would link the collector into it and need managed `String` in the
  seed. Making literals static is now a Roadmap item.

What exists: `text/catalog.json` (131 texts in seven groups),
`../bootstrap/tools/compiler-text.ps1` (writes or verifies the module), and the
generated `src/CompilerText.bas`. `text/README.md` describes the format and the
four functions. `build-compiler.ps1` verifies the module against the catalog
before every build. The byte tables are gone from `CompilerMessages` (1,149
lines to 136), `PrimitiveRoles` (1,831 to 665), `ManagedSupport`,
`NativeToolArguments`, `OutputPublication`, `CompilerAssets` and
`CompilerCommand`.

Two facts worth keeping:

- The seed accepted at most 262,144 tokens per project
  (`MaximumProjectTokens` in `../bootstrap/src/SourceParser.bas`) and the
  compiler was close to it. A generated line per character went over the limit,
  so the module packs seven characters into each LongLong constant. The limit
  was raised to 524,288 on 2026-12-01, when `Property` procedures took the
  compiler past it.
- `CompilerText` depends only on `BufferPrimitives`. Keep it that way: every
  fixed module list that names one of the seven modules above now also names
  `CompilerText.bas`, and a wider dependency would have to be added to each.

Verified on 2026-11-30 with a compiler built from the final sources by the seed
and then by itself: `rebuild-check.ps1` passes (LLVM SHA256
`2DCFA3C74036E6C687E2DDCD1FDF27D2AB2009DDD6C69A05EB40247ED12B461F`);
conformance passes 1012 assertions; `run-gates.ps1` gives 115 passed, 4 failed,
26 skipped, and the four are the known failures above.

Not converted: the keyword recognizer `SyntaxTokens.WordCode` and
`SyntaxTokens.IsLifecycleName` compare character codes directly, and
`ManagedSupport.NeedsSource` spells three primitive namespaces inline. They
belong to the readability pass.

**Next: name the diagnostic numbers.** About 500 bare numbers are diagnostic
identities: `Reject(..., Code, Reason)` calls and `Failure`, `Stage` and `Mode`
values. `CompilerMessages.TryWriteError` prints them to the user as
`(operation/code/reason)` with no message text. `ExpressionBinder` has the most
(142 sites), then `DeclarationBinder`, `ProjectLoader`, `NativePlanning`,
`SourceScanner` and `SourceParser`. Only the scanner's codes are documented
(`../bootstrap/SOURCE-SCANNING.md`); the rest have to be read from each site.
Tests assert the numbers, so the values must not change.

How it is done, so the remaining modules follow the same pattern:

- Each module declares its codes and reasons as constants directly under its
  header, grouped by code, and passes the names to `Reject`. One number may have
  two names when a module uses it for unrelated conditions.
- The codes of `DeclarationBinder.BindingDiagnostic` are public constants of
  `DeclarationBinder` (`DuplicateName` 1, `UnknownName` 2, `InvalidUse` 3,
  `AmbiguousName` 4, `InvalidEntry` 5, `LimitExceeded` 6, `OutOfStorage` 7,
  `Unsupported` 8, `InvalidFacts` 9, `InvalidArguments` 10, `InvalidConstant`
  11, `UnknownLabel` 12). Every module that reports a `BindingDiagnostic` uses
  them and declares only its own reasons. A cancelled request reports
  `SourceScanner.Cancelled` (104).
- The scanner and the parser keep private codes; their meanings differ.

Named so far (2026-11-30), about 400 sites: `SourceScanner`, `SourceParser`,
`DeclarationBinder`, `ExpressionBinder`, `PrimitiveRoles`, `NativePlanning`,
`AggregateLayout`, `ManagedSupport`, `ConditionalExpressions`,
`ConditionalSource`. These are all the modules that report through `Reject`.
Verified on 2026-11-30 with a compiler built from these sources by the seed and
then by itself: `rebuild-check.ps1` passes (LLVM SHA256
`95671CA61CB9AFA56E4566872FEDB72A2D3B43860346764E35D512C5D425E88E`);
conformance passes 1012 assertions; `run-gates.ps1` gives 116 passed, 3 failed,
26 skipped. The three failures are the known ones (`debug-capability`,
`concurrent-compilation`, `support-install-check`). `host-ide` passed in this
run. Its earlier timeouts have a more likely cause than the locked workstation
first suspected: the owner reported that VB6 sometimes starts with a
"VB 6 Resource Editor" message box that blocks it until closed (see `../VB6.md`).

Still to name: the modules that report through `Failure`,
`FailureCode`/`FailureReason`, `Stage`, `Mode` or `Operation` values instead of
`Reject` (`ProjectLoader`, `ProjectManifest`, `ProjectSyntax`,
`OutputPublication`, `NativeLowering`, `NativeStorage`, `NativeFrames`,
`NativeEmission`, `NativeBackend`, `NativeEscapes`, `NativeCompilation`,
`CompilationRequest`, `LLVMWriter` and smaller ones). A survey of their number
spaces is the first step; many `Failure` values are probably `FileFailures`.

**Paused on 2026-11-30** when the owner asked for a complete verification of the
specifications against his vision; that audit comes first. The audit is written
up in `../project-docs/Specification-Audit.md` and waits for the owner's
decisions. Do not build new language features, and do not treat a rule in
`../lang-doc/` as settled because it says "approved" or "frozen", until those
decisions are in. Five things the compiler already implements are among them:
the error model without propagation to the caller, the garbage collector and
delayed `Class_Terminate`, the mandatory `UBE SOURCE` file header, the ban on
`$` names with `As` required everywhere, and `String` as immutable text. The survey of the
remaining number spaces is finished and read-only. Its main results:

- Emission `FailureCode` uses the `DeclarationBinder` codes; reasons 56, 60, 61,
  62 and 64 need public constants in `NativeEmission` (62 is written in five
  modules).
- `LLVMWriter.WriterState.Failure` has its own values 1 to 4 (98 sites of `= 1`
  in 15 modules); it is not the `FileFailures` space despite the name.
- `ProjectLoader` reports Stage 1 to 9 as the printed "operation"; its Code
  field mixes file failures, manifest codes, scanner and parser codes and its
  own 3, 4, 11 and 12. `ProjectManifest` has codes 1 to 12.
- File failures in `CompilationRequest`, `CompilerAssets`, `OutputPublication`,
  `NativeBackend`, `NativeToolArguments` and `NativeCompilation` should use
  `FileFailures`; values 17, 18, 19, 100 to 103, 120 and 121 are not in it.
- Inconsistencies found, not changed: allocation failure is 3 in some modules
  and 8 in others; `NativeCompilation` copies a file failure into the writer
  failure field; "invalid internal facts" is reported three different ways.

While normalizing, fifteen modules in `compiler/src` were found with mixed line
endings in the working copy and were rewritten as CRLF. Git stores them with LF
either way, so this produces no diff.

### Paused: Resume here — owner-requested pause, 2026-11-28

The compiler/seed identities in this older suffix handoff are superseded by the
completed If correction recorded in `tests/if-errors/README.md`. Its outstanding broader tasks remain paused.

The owner requested stopping after the suffix issue, because agent usage is nearly
exhausted. That issue is complete; the broader architecture goal is paused and
not complete. Preserve this worktree, including untracked fixtures and docs.
No commit or push was requested. Root `Workplan.md` is the resumable checklist.

Latest decisions: numeric LongLong suffix is `&&`; `^` is exclusively powers;
identifier type suffixes are removed and declarations require `As datatype`.
Ordinary strings retain both ampersands in `"&&"`. `Compiler.UBE` may retain
explicit standard-library sources for bootstrap compatibility. Ordinary library
lookup uses editable source and a content manifest, with no mandatory cache/index.
Earlier owner decisions remain in `../project-docs/Architecture-Decisions.md`.

Current tested compiler: `%TEMP%/ube library suffix combined compiler revised
20261128/UBE.exe`, SHA-256
`610D4C6DF1430CEB7504867CEE274CC4986373086F343A1F8081AD686E148E15`.
Fresh seed: `%TEMP%/ube lease seed d421c8bc-2e3c-4a9c-9d9a-7e5c8bec0331/UBE-Bootstrap.exe`.
Old D00694FF and earlier compilers cannot compile the new `&&` source tree.

The updated floating frontend gate passed 10 positive fixtures at O0/O2, two
changed-output controls, eight existing rejections and 18 new suffix/missing-As
rejections with preserved outputs. Command:
`rtk proxy powershell -NoProfile -File runtime/tests/floating-point/frontend/check.ps1
-CompilerExe <current compiler> -SeedExe <fresh seed>`.
Evidence: `%TEMP%/ube floating frontend 00b706dc-6733-4877-a1f0-0a378f80a28c`.
Scanner/parser/conditional/read cancellation gates and negative controls also pass
on this compiler; exact six commands and evidence are in
`tests/scanner-cancellation/README.md`.

Repeated self-build gate passed:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1
-InitialCompilerExe <current compiler>`.
Evidence: `%TEMP%/ube compiler rebuild 21f51aed-b47d-42ac-b44a-e69c4b42f8db`.
The first and second self-builds have byte-identical LLVM (SHA-256
`7F88B14DE50ECFA1A2F15D680348C271E6E0088379FE70BF88E77A857166238D`);
native images differ only in the COFF timestamp. Second self-build executable SHA-256:
`79AE1436A82BA42CA2F6B77FCF479F3E8600434469C81D6067896E3CE792AEDC`.

The already-running common conformance gate completed before stopping:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
-CompilerExe <current compiler> -BootstrapExe <fresh seed>` passed all 1004
CLI assertions. Evidence: `%TEMP%/ube compiler conformance
ae66de3b-5fb9-4b7b-8eba-87f91d761260`. No further root test processes remain.

Seed suffix gates passed: `bootstrap/tests/source-scanning/suffix-host-check.ps1`
checks the actual lexer (`2^3` separation, decimal/hex `&&`, retained numeric `&`,
unchanged quoted ampersands), evidence suffix `d55412dc-e016-4cdd-87e0-a2965f703e64`;
`bootstrap/tests/source-scanning/syntax-check.ps1 -BootstrapExe <fresh seed>`
passes 33 cases, evidence `6f21d3d8-ee25-45dc-97d1-7905cfdedfab`.
Integer type/arithmetic O0/O2 gates also pass. Other migrated bootstrap fixtures
were not all rerun. Seed emission capacity is now 1048576 lines with its existing
32 MiB text bound unchanged; an actual AddLine boundary/negative-control gate
passes. The previous 500000-line bound rejected the expanded compiler at
20459812 characters; the retained pre-suffix compiler needed 505853 lines.

Suffix reference/grammar/public documentation is reconciled; static validator
passes 278 HTML files, 4807 references and 191 word pages. Browser rendering is
unverified because the browser access host was unavailable. Resolver extended
focused gate passes 40 O0/O2 assertions, evidence
`%TEMP%/ube standard library babfd2e0-3f03-4776-9b72-69c4ca90d6bd`.
No API isolation/concurrency
acceptance has been substituted by that focused test.

Resume priorities, without treating these as completed:

1. Diagnose the fresh debug-capability API regression. The existing gate failed
   with probe exit 10, meaning its first `CompilationRequest.TryCompile` failed;
   the earlier CLI cases passed. Command: `compiler/tests/debug-capability/check.ps1
   -CompilerExe <current compiler>`; evidence
   `%TEMP%/ube debug capability dc7b242b-7b2c-4ed2-ba0b-77f9123dd181`.
   This could be fixture installation assumptions after automatic lookup; that
   is an investigation lead, not a diagnosed cause. Do not weaken the assertion.
2. Finish ordinary-library API isolation/concurrency and remaining resolver
   acceptance. Focused O0/O2 lookup, private-helper/module initialization,
   visibility refusal, edited-source reload and unused-body checks pass.
   Full default-catalog scalar emission contains only Main and its module
   initializer. Still test concurrent API requests with distinct catalogs,
   nominal types/classes, Friend visibility and explicit-source overlap. Resolve
   shared identity when a project explicitly lists a catalog source; current
   separate-domain declarations are not an established final identity contract.
   Text-support dependency selection is conservative, and the full catalog still
   causes private-support parsing even when emitted support is unnecessary.
   Refine this through semantic dependencies, not text-based source filtering.
   Repair stale `bootstrap/tests/native-intrinsics/Probe.bas` emitter signature
   and dependencies; finish resolver public/API documentation after qualification.
3. Rerun the strengthened primitive-authority gate. The 52-assertion run at
   `%TEMP%/ube primitive authority f0e96798-8c60-4bd3-85d2-2f112dd2ffdc` passed,
   but its altered-install case omitted the newly required library folder and
   therefore could fail for the wrong reason. The harness now copies `library`,
   proves the unmodified installation works, and requires rejection at the edited
   TextPublication.bas. These stronger checks have not been run. A duplicate
   ThreadPrimitives fixture entry was also removed after the public catalog gained it.
4. Run final concurrent compilation/output ownership acceptance and direct
   binder/layout/planner cancellation integration. Existing narrower leases,
   cancellation, checked publication and allocation-pressure proofs remain valid
   only for their recorded scopes. Post-pressure-fix benchmark timing is unmeasured.

### Paused: Current: architecture review fixes — 2026-11-28

The owner authorized fixing the architecture review findings. Arithmetic grouping
and backend diagnostic preservation now have the scoped qualification below.
The goal remains active: cancellation coverage, runtime primitive safety,
approved same-output conflict refusal, performance evidence and remaining
architecture-contract closure are not complete. Debug reporting has focused
qualification; combined-tree regression checks remain pending.
Owner decisions and remaining details live in
`../project-docs/Architecture-Decisions.md`. The owner subsequently authorized and requested corresponding language-reference and public documentation updates; the earlier exclusion no longer applies.

The owner also requires automatic standard-library discovery for ordinary projects.
`Compiler.UBE` currently enumerates 21 standard-library source modules (including
target-specific Windows helpers); the owner subsequently approved retaining these
explicit entries for bootstrap compatibility. The compiler must use the configured target library
location and ordinary declaration/dependency lookup, with no per-project source
inventory required from ordinary programs. The resolver must preserve package
visibility and the private validated runtime-support domain. Library edits must
work from source without a mandatory generated-index refresh. Implementation and
qualification are in progress; no seed automatic-library resolver is required.

The latest owner-approved lexical change uses `&&` for LongLong numeric literals,
reserves `^` exclusively for exponentiation, and removes identifier type suffixes
in favor of explicit `As datatype`. UBE scanner/parser/literal binding and production
numeric spellings have been migrated; fresh seed and focused qualification are
pending. Old qualified compiler artifacts cannot consume the migrated sources.
The normative decision is in `../project-docs/Architecture-Decisions.md`.

The first combined library/suffix compiler was built from the fresh `&&` seed at
`%TEMP%/ube lease seed d421c8bc-2e3c-4a9c-9d9a-7e5c8bec0331/UBE-Bootstrap.exe`.
Artifact: `%TEMP%/ube library suffix combined compiler revised 20261128/UBE.exe`,
SHA-256 `610D4C6DF1430CEB7504867CEE274CC4986373086F343A1F8081AD686E148E15`.
The build's source/asset identity guard passed; repeated self-build and common
conformance are in progress. It does not yet replace the earlier qualified gates.

The previously unqualified O0 native-backend cancellation path now passes with
`rtk proxy powershell -NoProfile -File compiler/tests/backend-cancellation/check.ps1
-CompilerExe <that combined artifact> -Optimization 0`.
Evidence: `%TEMP%/ube backend cancellation 30e1f6ba-486a-450d-9459-6474effd36e1`.
Both pre-launch and running-child stop cases require exact code 104, released
owners, no remaining child, unaffected caller and successful subsequent tool.
An earlier O0 build exposed 4496/5880-byte spill frames in expanded LookupName
and OutputConflictText; extracting focused helpers preserved behavior and this
actual native O0 gate now links and passes without an added stack-probe shim.

### Output reservation qualification

The final focused lease gate passed with
`rtk proxy powershell -NoProfile -File bootstrap/tests/output-publication/lease-check.ps1
-BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed b90dd7a2-c84a-4d71-9275-4a526cab1c11/UBE-Bootstrap.exe"
-CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube architecture combined compiler 20261128/UBE.exe"`.
Evidence: `%TEMP%/ube publication 9ad77878-9602-4eeb-a35a-1d7ef8538057`.
O0/O2 cases cover namespace/case/hardlink/junction aliases, independent outputs,
release/reacquisition and original-byte preservation. Process tests cover native,
seed and product contenders, refusal before project load and owner-process exit.
Real replacement retains both old/new inode identities until release and rejects
an obsolete snapshot. Invalid UTF-8/token kind and injected close failure/retry
preserve ownership and primary failure. The process driver is O0; the close-fault
driver remains optnone with production callees compiled at O0/O2.

The previous publication regression also passed 23 cases and 118 preparation
allocation-fault sites at O0/O2 with its negative control. These do not exhaust
allocation faults in the new reservation code. Cross-session/different-user
execution and the final complete concurrent-request gate remain unqualified.
The protocol coordinates cooperating processes on one machine. Its exact
platform normalization and lifetime contract are in `../std-lib/LEASE-CONTRACT.md`.

### Checked publication and allocation-pressure collection

The combined compiler at `%TEMP%/ube checked publication corrected compiler/UBE.exe`
has SHA-256 `D00694FF12F90ECD2B75928B93827A131F13EF3FD44F14C386F8F18E3797F43D`.
It includes checked String publication in installed UBE support, specific
collector/monitor authority checks, output leases, allocation-pressure collection
and the cancellation changes described below. Building it alone does not prove
integrated conformance; broader regression qualification is in progress.

The combined compiler passed all 1004 common CLI conformance assertions with
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
-CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube checked publication corrected compiler/UBE.exe"
-BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed 46477fc8-0230-44ab-8a04-d579b9dd0543/UBE-Bootstrap.exe"`.
Evidence: `%TEMP%/ube compiler conformance a7199d21-ff53-4c3c-bcb8-e3fed0bb0b87`.
This covers exact CLI/native behavior and malformed-input/output preservation,
including backend failure and timeout recovery. The artifact predates later
frontend cancellation and automatic-library-resolution edits; it does not qualify
those changes or replace the remaining repeated self-build/concurrency gates.

`rtk proxy powershell -NoProfile -File compiler/tests/primitive-authority/check.ps1
-CompilerExe <combined compiler>` passed 52 gate assertions plus source assertions
at O0/O2. These cover the full ordinary public UBECore package, malformed UTF-8
and scalar counts, unchanged destination and repairable candidates, cross-thread/
consumed/abandoned misuse, custom reversed-byte construction, supplementary scalars
and embedded NUL, restricted-role redeclarations/copies/renaming, modified installed
identities and a changed-value negative control. Evidence: `%TEMP%/ube primitive
authority cb87cccc-5319-4683-97ed-f82e7eaa926e`. Unicode validation remains in UBE;
ordinary library discovery does not confer internal support authority.

Allocation-pressure scheduling uses the existing precise collector and allocation
safe point. The focused replacement workload previously retained 1028 allocations
after 512 iterations with only nine roots; explicit collection reduced it to four.
The corrected runtime collects at bounded allocation pressure while preserving
live values, construction roots, thread coordination and existing Err.
`rtk proxy powershell -NoProfile -File compiler/tests/performance/pressure-check.ps1
-CompilerExe <combined compiler>` passed 12 O0/O2 cases, including concurrent
allocating workers and explicit collection controls. Evidence: `%TEMP%/ube
allocation pressure 87b48578-301d-42d6-9801-e6c7b4c2a88d`.
The managed fault, graph, rendezvous and metadata-growth suites and native thread
lifecycle gate also pass. Exact commands, negative controls and artifact identities
are recorded in `tests/performance/RESULTS.md`. No post-fix timing improvement is
claimed; the earlier benchmark table remains a pre-fix measurement.

### Debug capability reporting and O0 frame corrections

Successful output requested with Line, Full or default Full now reports
`W_DEBUG_UNAVAILABLE`; None remains silent. `RequestDiagnostic` exposes the
requested unavailable mode only after successful publication and resets it on
each request. Failure diagnostics remain primary; CLI stdout and success status
are unchanged. This is capability reporting, not source-debugging implementation.

`rtk proxy powershell -NoProfile -File compiler/tests/debug-capability/check.ps1
-CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube debug capability stable compiler/UBE.exe"`
passed 127 assertions. The gate covers the four debug selections, O0/O2 and four
CLI commands, exact warning/stdout/status, identical emitted IR without debug
metadata, executable result 42, failure/alias-output preservation without success
warnings, and direct API O0/O2 metadata/reset/isolation without command rendering.
Evidence: `%TEMP%/ube debug capability a617f03a-39c3-4f24-9a2f-bc2f3cfda50a`.

The full-source O0 API fixture initially failed to link because LLVM introduced
unavailable `__chkstk` calls in large emitter/coordinator procedures and the first
warning formatter. The concise warning, shared aggregate-argument classification
in `ManagedLayouts.IsAggregateArgument`, and extraction of the unchanged quota
predicate into `NativeCompilation.NeedsReplay` reduce spill pressure. The final
API packages include these corrections and link/run without a test stack helper.
The CLI executable predates those refactorings; repeated self-build and broad
regression qualification of the combined tree remain to be rerun after other
active production edits settle. Conditional project checks also passed; evidence
`%TEMP%/ube conditional projects daf57fd3-c095-479d-883d-155056b303e1`.

### Native-tool cancellation qualification

Request diagnostic integration is in progress: `CompilerMessages.CancelledError`
prints `E_CANCELLED`; the request maps the emitter/backend's explicit code 104
without inspecting a later stop flag to relabel another failure. A pre-stopped
request exits before reserving output, and the final stop checkpoint is immediately
before `TryCommit`. Successful commit is not retrospectively called cancelled.
`compiler/tests/request-cancellation/check.ps1` checks exact rendering, metadata
reset, no owners acquired by the stopped request, unchanged destination and a
subsequent unrelated request's ordinary load failure at O0/O2.

This gate now passes at O0/O2 using the combined compiler at
`%TEMP%/ube architecture combined compiler 20261128/UBE.exe`. Exact command:
`rtk proxy powershell -NoProfile -File compiler/tests/request-cancellation/check.ps1
-CompilerExe <that executable>`. Evidence: `%TEMP%/ube request cancellation
7bedbfb2-c5de-4dce-9eec-941c65fcb577`. The initial output-error-8 failure was traced
to a missing lease dispatch in the seed emitter and corrected there; the
load-error assertion was retained. Initial failure evidence:
`%TEMP%/ube request cancellation 80a9ed27-300e-4cdc-a11e-49349a23ada0`
and `e0838c23-a671-414f-bdc0-7334bb8d3392`.

Scanner validation now checks stop at entry and after each 256 Unicode scalars,
returning explicit scanner code 104 with its byte/line/column location. Request
loading maps that explicit code to E_CANCELLED. The focused gate
`rtk proxy powershell -NoProfile -File compiler/tests/scanner-cancellation/check.ps1
-CompilerExe <b6d42 second self-build compiler>` passes at O0/O2: cancelled begin/scan,
zero published token count, unaffected scanner success and unchanged malformed
UTF-8 diagnostic. Evidence: `%TEMP%/ube scanner cancellation
47d7331f-0682-47d8-a1bf-e7ce81f7584a`. Before the change, the same fixture failed
exactly with exit 11 (`a60c0481-4eed-4b7e-b6ad-f6a90cc32714`). Frontend fixture
source inventories now include ThreadPrimitives where they embed SourceScanner.
Subsequent deterministic gates now qualify mid-loop scanner/parser cancellation
(17 cases), conditional traversal (six cases), and cancellable chunked source
reads with primary-error/failed-close ownership preservation, at O0/O2 with
disabled-checkpoint negative controls. Exact commands and evidence are in
`tests/scanner-cancellation/README.md`. This is checkpoint-count evidence, not
a deadline for blocked OS operations. Final binder/layout/planner and combined
request qualification remain pending after library and suffix integration.
The existing scanner regression gate also passes all 90 O0/O2 groups:
`rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1
-BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed 46477fc8-0230-44ab-8a04-d579b9dd0543/UBE-Bootstrap.exe"`.
It checks exact token/location/diagnostic fields, large comments/token counts,
malformed input and changed-input controls. Evidence: `%TEMP%/ube source scanning
08155887-5d58-463f-8ba0-a49dd56cab61`.

Emitter follow-up: `NativeEmission.Charge` now checks stop requests every 256
work units, so a single large procedure can stop without reaching its end.
`TryContinue` also supplies symbol, worker-launch and output-chunk checkpoints.
It preserves an already recorded failure, otherwise records code 104 and the
current source node. Existing quota failure precedence is retained.

The focused `compiler/tests/emission-cancellation/Probe.bas` first reproduced
the missing checkpoint with exact exit 2 on an immutable package whose
`NativeEmission.bas` hash matched the then-current source. Evidence:
`%TEMP%/ube emission cancellation baseline
3b329c63-3933-4588-bebf-14b77684f4c9`.
After the change, the real source fixture passed at O0 and O2: stop within 256
charges, preservation of earlier failure/node/work count, unaffected caller
work, and unchanged maximum-work quota failure. Evidence:
`%TEMP%/ube emission cancellation
701d9212-fb0d-4fdc-9d05-2786c7548f30` (`o0/probe.exe`, `o2/probe-o2.exe`).
Both used the lease-capable seed at `%TEMP%/ube lease seed
f949d604-d4b8-4154-b0ed-89dda7d7b140/UBE-Bootstrap.exe`.

Reproduction command is `rtk proxy powershell -NoProfile -File
compiler/tests/emission-cancellation/check.ps1 -CompilerExe <compatible compiler>`.
The initial harness incorrectly required the seed's stdout to contain only
BUILD OK; the seed also prints its module inventory. That assertion is corrected.
A rerun caught unrelated Text-publication source changes before their generated
templates were ready. Qualification therefore ran the earlier coherent O0 package
directly and built its immutable copy with Optimization 2; hashes of both changed
emitter source files matched the worktree. The complete harness against the final
integrated tree remains pending. These focused checks do not prove cancellation
propagation through complete compiler requests or their final publication path.

`NativeBackend.TryRun` checks the calling thread's stop request before creating
its log/child and in the existing 50 ms wait loop. It returns the distinct
`NativeBackend.Cancelled` failure code 104 and follows the existing terminate,
wait and close cleanup path. A previously observed tool/I/O failure still takes
its existing cleanup edge; a later stop does not relabel that failure.

Command: `rtk proxy powershell -NoProfile -File
compiler/tests/backend-cancellation/check.ps1 -CompilerExe
"C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b6d42d2d-883c-4198-b223-776c5aa59025/generation-2/UBE.exe"`.
The gate builds an immutable source package at O2 and passed both cases:
pre-stopped worker creates no log/child; stopping after an independent native
child creates its marker completes within the 10-second assertion deadline.
Both require code 104, zero retained file/process owners, no surviving child,
an unaffected calling thread and a successful subsequent real native tool.
Evidence: `%TEMP%/ube backend cancellation
6d6ed6eb-9d00-4e66-845f-2b7bd222a7cd`.

The same command with `-WithoutCancellation -Modes 2` removes only the two
checks from the packaged source. It fails as expected with probe exit 6 (worker
not complete within 10 seconds), after the child-start marker was observed.
Evidence: `%TEMP%/ube backend cancellation
10d2c766-e58a-4f65-8cb1-986bd5eaf3a4`.
The first fixture attempt supplied an invalid empty native command line; that
fixture failure is not qualification evidence. The corrected fixture supplies
a valid argv[0].

This gate does not establish a 50 ms wall-clock guarantee, descendant-process
drain, injected cleanup-failure retry, O0 backend execution, full compilation
diagnostic classification or cancellation in frontend/individual emitter loops.
Those broader cancellation requirements remain open. Existing general process
ownership tests are not substituted for the missing cancellation-specific cases.

### Qualified arithmetic and backend diagnostics

Both ordinary parser paths now put multiplication/division above integer division
above Mod. The UBE parser makes powers left-associative and prevents a signed
exponent from absorbing the next power. Conditional expressions use the same
relative order, including concatenation below addition. Checked numeric/failure
semantics remain unchanged. Existing old-grouping fixtures were corrected against
the independent VB6 oracle, with additional runtime and parenthesized controls.
An audit of 75 compiler/library source files found no production mixed-arithmetic
expression requiring a preserving rewrite.

Failed native tools now retain bounded request-owned diagnostic text before
cleanup, preserving tool identity, valid UTF-8, primary status and output ownership.
Malformed/control bytes are sanitized and truncation is explicit. Public legacy
entry points delegate to the diagnostic-aware implementations.

Fresh bootstrap qualification exposed three missing Kernel32 imports required by
the existing IDE-session runtime. The VB6 backend now emits them; the shared test
linker reads the reviewed canonical definition rather than retaining a stale copy.
`bootstrap/tools/native-imports.ps1` also checks seed/runtime import parity.

All commands below use `rtk proxy powershell -NoProfile -File`.
Qualified UBE executable: `%TEMP%/ube compiler rebuild
b6d42d2d-883c-4198-b223-776c5aa59025/generation-2/UBE.exe`, SHA256
`C5ED6B2976C03D6D0EEC754E480E7C5E7F488125DEEB6EAD13A142E02E38088F`.
Fresh seed: `%TEMP%/ube native compilation
c989953f-8904-446d-bfbf-f804e1e1a321/build/UBE-Bootstrap.exe`.
The first repaired UBE compiler (used for the focused gates before the fixed-point
run) is `%TEMP%/ube arithmetic repair
dbf3d62e-8bcd-4e90-9c70-12a6e8db379a/UBE.exe`, SHA256
`A90A2859B386714A0C8C693F1E749B9E8DF8948126F9D94E6198F5D22F5077C1`.

| Gate | Result and retained evidence under %TEMP% |
|---|---|
| `bootstrap/tests/integer-operations/check.ps1 -CompilerExe <first repaired UBE>` | O0/O2 value, overflow, evaluation/failure, negative control, recovery and rejection gates PASS; `ube integer operations fe148b7c-04b8-46a8-9e64-be6869e1136a` |
| Same command with `<fresh seed>` | Same O0/O2 gates PASS; `ube integer operations 3a0b56d3-e4ed-4062-980f-c7cd04ed9f61` |
| `runtime/tests/floating-point/frontend/check.ps1 -SeedExe <first repaired UBE> -CompilerExe <first repaired UBE>` | Nine source fixture families O0/O2, worker control, eight rejected-source/output-preservation cases PASS; `ube floating frontend b07e5ce6-c0e9-4f17-a4ad-d4f26e37988c` |
| `compiler/tests/conditional-compilation/expression-check.ps1 -CompilerExe <first repaired UBE>` | 64 cases O0/O2 plus changed-result controls PASS; `ube conditional expressions 8fe15684-adc7-4472-9244-1d2184ffd100` |
| `compiler/tests/backend-diagnostics/check.ps1 -CompilerExe <first repaired UBE>` | 43 assertions PASS; original compiler fails the missing-detail control; `ube backend diagnostics 6bf11a3b-1f10-45d3-91bd-22bf3406355e` |
| `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <first repaired UBE>` | Both builds and source/asset parity PASS; exact LLVM SHA256 `E1461550C5D6690E5130786B3656572249CD969E3A17C2149C95A4E5F913E578`; native differences only COFF timestamp; `ube compiler rebuild b6d42d2d-883c-4198-b223-776c5aa59025` |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <qualified UBE> -BootstrapExe <fresh seed>` | 1004 CLI assertions PASS; `ube compiler conformance 99c2a70b-ab4c-47a3-86ac-1f787dadf6bf` |
| `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <fresh seed>` | Complete existing isolation, failure/cancellation, backend timeout/recovery, IDE-context and class-layout gates PASS; `ube concurrent compilation 78c44849-5843-4f14-9b24-6578a4132e81` |
| `std-lib/tests/unicode-scalars/check.ps1 -CompilerExe <qualified UBE>` | O0/O2: 35 groups, all 1,112,064 scalars with exact independent bytes and changed-scalar controls PASS; `ube unicode scalars b00d3093-969b-4128-9dd3-60b9219be85d` |
| `std-lib/tests/floating-point/check.ps1 -CompilerExe <qualified UBE>` | O0/O2: 97 exact IEEE conversion cases, failure/stale Err and changed-oracle controls PASS; `ube floating point 95837631-cad9-4f90-aa67-037a8a2d43dd` |
| `bootstrap/tests/source-parsing/check.ps1` | 46 AST/limit/recovery cases PASS on corrected parser before the separate import fix; `ube source parsing f1fe4daf-a2d1-4282-8137-4349e7e3baa1` |
| `bootstrap/tests/native-compilation/check.ps1 -BootstrapExe <fresh seed>` | 26 native groups PASS after import fix, including source failure oracle and backend preservation; `ube native compilation 8cd875da-5921-49d5-8337-c28bfcae960c` |

VB6 builds and gates executing copied LLVM test tools required automatically
reviewed outside-sandbox execution after explicit registry/permission failures.
Those environmental failures are not passing gate results. The native backend
and common-conformance failures with the earlier seed exposed the missing imports;
the corrected seed and shared fixture passed the reruns listed above.
The initial updated integer fixture still expected the former nonoverflowing
grouping for `A * B \ B`; it was corrected to require intermediate overflow and
paired with explicit `A * (B \ B)` success before the final passing run.

The existing concurrency gate proves regression safety for arithmetic/diagnostic
changes; its competing-publication assertion does not prove the newly approved
conflict-refusal policy. Debug reporting and cancellation improvements remain
unqualified. Backend capture-specific allocation/read/close fault injection and
same-process diagnostic-detail isolation have not yet been independently exercised.

### Earlier arithmetic contract decision

During the owner-requested architecture review, the owner explicitly selected
VB6 arithmetic order of operations. The normative specification and ordinary
and conditional grammars now reflect that decision. Multiplication/division
bind tighter than integer division, then Mod; powers associate left to right.
Leading numeric signs are operators, preserving `-2 ^ 2 = -4` and `2 ^ -2 = 0.25`.

The review changed definitions only. Both ordinary-source compiler paths and
conditional-expression evaluation still require a focused implementation pass.
Prior arithmetic acceptance does not qualify the corrected grouping. Preserve
the established numeric type, checked-range and failure contracts while correcting
grouping. Audit affected numerical-library expressions and tests, then run the
relevant numerical, self-host and concurrency gates before claiming conformance.

Evidence: the native VB6 oracle in `%TEMP%/ube review vb6 arithmetic
6ff8924f-58ec-479f-8189-b5f30a60b3fd` passed twelve variable-input assertions
with exact exit zero, including `8 * 5 Mod 3 = 1` and `2 ^ 3 ^ 2 = 64`.
The current UBE compiler recorded below returned 16 for the Mod example at both
O0/O2, with explicit-parentheses controls. UBE probe source/manifests and its
rerunnable script are in `%TEMP%/ube architecture review
42d0cb12-27a7-43bf-b444-33c85f231040`. Full architecture findings are in the local
Agent-ideas.md ledger. No production compiler change or fresh full regression
qualification was performed by this review.

