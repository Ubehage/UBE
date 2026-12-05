# Compiler records

This file holds the records of finished compiler work that has no feature
document and no test folder of its own. Each record says what the work was,
what was decided, and which commands and results verified it.

The last part, "Paused work", holds the notes of two tasks that were started
and not finished. `Roadmap.md` lists what remains of them.

The compiler names, counts and hashes in a record are those of the day the
record was made. Evidence directories are under `%TEMP%`. The *seed* is the
VB6-built bootstrap compiler. *O0* and *O2* are the unoptimized and the
optimized build.

## The compiler project (2026-11-27)

`compiler/Compiler.UBE` is the project file of the compiler. It lists the
compiler's sources in order: its own under `src/` and the library's under
`../std-lib/`.

- Packaging resolves the paths from this project file and keeps the checks
  that every source lies inside the repository and is the expected file.
- The build and rebuild scripts make a staged project that holds everything
  it needs and compile that.
- A `Source` path that points to a parent folder is not accepted by the
  compiler, so the project is not compiled directly from where it lies.
- No change to the language was made for this.
- No compiler executable is kept in the repository. How to build is in
  [README.md](README.md).

Verification:

`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/package-check.ps1`
passes 483 assertions. Evidence: `%TEMP%/ube self-host sources
af6031dd-27e7-41f3-8e48-250e402b27d2`.

`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b9d3c241-23a1-46db-8784-8f7377ac18d3/generation-2/UBE.exe"`
passes both staged builds (35945/36124 ms), current source/asset parity, identical
LLVM and native equality except the COFF timestamp. Evidence:
`%TEMP%/ube compiler rebuild 06eca12a-31b9-4645-a86e-3dc02bda005e`.
Final executable SHA256:
`CBCA42A7FFAD92AD48A7975773415873CD7F70CAA8465EF4B5C8B379D0CAB01B`.

Common conformance was run the same day on the compiler built just before the
project file moved into `compiler/`:
`bootstrap/tests/self-hosting/check.ps1 -CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b9d3c241-23a1-46db-8784-8f7377ac18d3/generation-2/UBE.exe" -BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube escape capacity e0874b0b-5f73-44cd-8072-0af838a0162f/seed/UBE-Bootstrap.exe" -CompilerOnly`:
PASS 518 CLI assertions, including source execution, diagnostics, failed-build
output preservation and recovery.
Evidence: `%TEMP%/ube compiler conformance 917f8223-298f-43b6-b999-dabd76c44860`.

## Checked integer operations and Unicode scalar codecs

### What was built

- The seed and the compiler accept the whole-number operators `*`, `\` and
  `Mod`, work them out for constants, and emit code for them. The existing
  rules for widening, errors and order of evaluation apply.
- Division or `Mod` by zero is error 11. A result that does not fit is error
  6. The lowest value of a signed type `Mod -1` is zero, without an error;
  the same value divided by -1 with `\` is error 6.
- The grouping of these operators is VB6's. It was corrected on 2026-11-28;
  see the next record.
- The UBECore procedures `Utf8.TryDecodeScalar` and `Utf8.TryEncodeScalar`
  decode and encode one Unicode scalar value in counted `Byte` storage. They
  are ordinary UBE code. Their declarations and their rules for failure,
  publication and threads are in `../std-lib/UNICODE-SCALARS.md`.
- The helpers have no shared changing state, allocate nothing and add no
  runtime ownership. No third-party dependency was added. The existing UTF-8
  validation is used, not copied.

`/` and `^` came later, with `Single` and `Double`
([FLOATING-POINT.md](FLOATING-POINT.md)).

### Verification

The seed was `%TEMP%\ube source semantics cf7c9be7-1c06-4b32-8910-5fb75d3b6825\build\UBE-Bootstrap.exe`;
the first compiler was `%TEMP%\ube integer codec compiler final\UBE.exe`.
At that time the runtime was 152116 bytes with 42 reviewed imports, and the
catalog had 177 templates / 24032 bytes / checksum 1886443.

`rtk proxy powershell -NoProfile -File bootstrap/tests/integer-operations/check.ps1 -CompilerExe <compiler>`
passed at O0/O2 with both final seed and actual UBE compiler. Evidence:
`ube integer operations 645ccce3-c497-4764-8be9-bc1df83a562c` and
`ube integer operations b5b11006-35b7-4caf-b0e3-17f5ffc660e8`.
The gate checks all integer widths, promotion and intermediate/narrowing
overflow, signs/extrema, constant/runtime agreement, exact evaluation and
failure order, handler/default continuation, changed-input rejection and
recovery. Sixteen numerical/Mod-spacing negatives preserve prior IR and EXE.
Before the work, the compiler refused the three operators and accepted an
addition as a control; that run is kept in
`4ff6605a-5478-4ea5-a785-78a161bb7b86`. The spacing fault of a malformed
`Mod`, reproduced independently, is `fca7b2fa-9398-4953-9261-81ac0c0ed8ba`.

`rtk proxy powershell -NoProfile -File std-lib/tests/unicode-scalars/check.ps1 -CompilerExe <compiler>`
passed for the same seed and UBE compiler in
`ube unicode scalars f621e0e5-196e-4e61-9ac2-adfa0456a7da` and
`ube unicode scalars 93bbd1ea-ca54-4058-9257-dd3572c2800e`.
Each checks 35 boundary/malformed/span/publication groups, all 1,112,064 valid
scalar round trips and exact independent .NET UTF-8 bytes at O0/O2, plus a
changed-scalar negative control.

Regression gates, run with `-BootstrapExe <79867c1f host>` (the seed before
the last correction, which was to the spacing of a malformed `Mod`):

| Gate under `bootstrap/tests/` | Result | Evidence |
|---|---|---|
| `source-scanning/check.ps1` | 86 groups | `52807993-ee25-4923-920e-6bf977bc1822` |
| `source-scanning/utf8-check.ps1` | 37 cases at O0/O2 plus changed input | `1b5da3f6-95c8-4b1a-b7a0-8cf139bf5daa` |
| `native-values/check.ps1` | 38 UBE fragments / 119 vectors and negative control | `6c29a3fd-d77a-48f1-b607-b8a3bc65d9d7` |
| `llvm-format/check.ps1` | 177 exact templates and malformed/negative controls | `6600acb3-7797-4820-b217-0545f6347408` |
| `native-lowering/check.ps1` | Passed, including actual O0/O2 compiler objects, reviewed imports, language/system behavior, 11 CallNew fault sites and all 54 dynamic-storage groups | `211577be-a565-43c8-bbe7-ba5349776c36` |
| `concurrent-compilation/check.ps1` | Passed, including isolated native backend timeout followed by recovery | `de75a800-9d45-40ce-bad1-fec58fc90ef0` |

After the correction, `source-semantics/check.ps1` passed 76 cases on the
final seed, and `source-scanning/syntax-check.ps1` passed 13 cases
(`fbb735c0-8a79-4d0d-86d2-3887b41d7fb6`).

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

Every command exited zero. The build by the seed took 17200 ms; the two
self-builds took 16563/16597 ms. Source ledgers and all native assets match
the repository. Both self-builds emitted exact LLVM SHA256
`32A09DCAE7FFD77A2947C31CA960EC138569186F940FBF42B029FB1BBC99C044`.
Their executables differ only in the four-byte COFF time stamp at offset 128.
Final common conformance passed 1004 assertions for seed and the second self-build in
`ube compiler conformance a86e5700-daba-48f3-972d-f638c16dd0e3`, plus 518 for
the first self-build in `ube compiler conformance b96072e6-6af5-4ca1-9812-d8c99fef8ebf`.
The common corpus has nine families since then; the arithmetic and Unicode
fixtures were added.

## VB6 grouping of arithmetic, and messages of failed native tools (2026-11-28)

### What was built

Arithmetic:

- The seed's parser and the compiler's parser group operators as VB6 does:
  `*` and `/` bind tighter than `\`, and `\` binds tighter than `Mod`.
- `^` groups from the left (`2 ^ 3 ^ 2` is 64). A sign in front of a number
  is an operator: `-2 ^ 2` is -4 and `2 ^ -2` is 0.25. A signed exponent
  does not take the next `^` with it.
- The expressions of `#If` use the same order, with `&` below `+`.
- The rules for checked ranges, types and failures did not change.
- 75 source files of the compiler and the library were read; none had a
  mixed expression that needed rewriting to keep its meaning.

VB6 itself was asked: a VB6 program in
`%TEMP%/ube review vb6 arithmetic 6ff8924f-58ec-479f-8189-b5f30a60b3fd`
passed twelve assertions with variable input and exit zero, including
`8 * 5 Mod 3 = 1` and `2 ^ 3 ^ 2 = 64`. The compiler before the change gave
16 for the `Mod` example at O0 and O2.

Messages of a failed native tool:

- When a native tool (clang, the linker) fails, the request keeps a bounded
  part of the tool's output before clean-up. It keeps the tool's name, valid
  UTF-8, the first status and the ownership of the output.
- Bytes that are malformed or control characters are replaced. A cut text
  says that it was cut.
- The older public entry points call the new ones.

Imports: the seed's backend did not emit three Kernel32 imports that the
IDE-session runtime needs. It does now. The shared test linker reads the
reviewed definition file instead of a copy of its own, and
`bootstrap/tools/native-imports.ps1` checked that the seed and the runtime
import the same, until the two runtimes were separated on 2026-12-05; since
then `std-lib/tools/build-runtime.ps1` writes and checks the compiler's list.

### Verification

All commands use `rtk proxy powershell -NoProfile -File`.
Qualified UBE executable: `%TEMP%/ube compiler rebuild
b6d42d2d-883c-4198-b223-776c5aa59025/generation-2/UBE.exe`, SHA256
`C5ED6B2976C03D6D0EEC754E480E7C5E7F488125DEEB6EAD13A142E02E38088F`.
Fresh seed: `%TEMP%/ube native compilation
c989953f-8904-446d-bfbf-f804e1e1a321/build/UBE-Bootstrap.exe`.
The first repaired UBE compiler (used for the focused gates before the
rebuild comparison) is `%TEMP%/ube arithmetic repair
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

The integer fixture was corrected with this work: `A * B \ B` must overflow
in the multiplication, and `A * (B \ B)` must succeed.

Not checked: fault injection for allocation, read and close while the tool's
output is captured, and whether two requests in one process keep their tool
messages apart.

## The `&&` suffix for `LongLong` numbers (2026-11-28)

### What was built

- A `LongLong` number written in a program has the suffix `&&`
  (`../lang-doc/language-spec.md`, section 3.3). Decimal and hexadecimal
  numbers take it. The suffix `&` for `Long` stays.
- `^` is only the power operator. It was the `LongLong` suffix before.
- Inside a text, `"&&"` is two ampersands.
- A compiler from before this change cannot compile the sources after it.
- The seed can emit 1048576 lines; its bound of 32 MiB of text did not
  change. The earlier bound of 500000 lines refused the larger compiler at
  20459812 characters; the compiler before the change needed 505853 lines.
  A gate checks the line bound itself with a negative control.

**Removed since:** the same change removed type characters on names
(`Dim s$`) and required `As` in every declaration. That is not VB6. Type
characters and `Const` without `As` were brought back on 2026-11-30; the
record is `tests/type-characters/README.md`.

The decision is in
[Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#the-longlong-literal-suffix).

### Verification

Compiler: `%TEMP%/ube library suffix combined compiler revised
20261128/UBE.exe`, SHA-256
`610D4C6DF1430CEB7504867CEE274CC4986373086F343A1F8081AD686E148E15`.
Seed: `%TEMP%/ube lease seed d421c8bc-2e3c-4a9c-9d9a-7e5c8bec0331/UBE-Bootstrap.exe`.

- `rtk proxy powershell -NoProfile -File runtime/tests/floating-point/frontend/check.ps1
  -CompilerExe <current compiler> -SeedExe <fresh seed>`: 10 positive
  fixtures at O0/O2, two changed-output controls, eight existing rejections
  and 18 new suffix/missing-As rejections with preserved outputs.
  Evidence: `%TEMP%/ube floating frontend 00b706dc-6733-4877-a1f0-0a378f80a28c`.
  The missing-`As` rejections no longer apply.
- `rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1
  -InitialCompilerExe <current compiler>`: passed.
  Evidence: `%TEMP%/ube compiler rebuild 21f51aed-b47d-42ac-b44a-e69c4b42f8db`.
  The first and second self-builds have byte-identical LLVM (SHA-256
  `7F88B14DE50ECFA1A2F15D680348C271E6E0088379FE70BF88E77A857166238D`);
  native images differ only in the COFF timestamp. Second self-build executable SHA-256:
  `79AE1436A82BA42CA2F6B77FCF479F3E8600434469C81D6067896E3CE792AEDC`.
- `rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
  -CompilerExe <current compiler> -BootstrapExe <fresh seed>` passed all 1004
  CLI assertions. Evidence: `%TEMP%/ube compiler conformance
  ae66de3b-5fb9-4b7b-8eba-87f91d761260`.
- `bootstrap/tests/source-scanning/suffix-host-check.ps1` checks the seed's
  real lexer (`2^3` separation, decimal/hex `&&`, retained numeric `&`,
  unchanged quoted ampersands), evidence suffix `d55412dc-e016-4cdd-87e0-a2965f703e64`.
- `bootstrap/tests/source-scanning/syntax-check.ps1 -BootstrapExe <fresh seed>`
  passes 33 cases, evidence `6f21d3d8-ee25-45dc-97d1-7905cfdedfab`.
- The static validator of the manual passes 278 HTML files, 4807 references
  and 191 word pages. How the pages look in a browser was not verified.

Not all other bootstrap fixtures that were changed for the suffix were run
again at that time.

## Paused work

`Roadmap.md` lists these two tasks under "Paused earlier work". The parts
that were finished are recorded here with their evidence. The parts that are
open are marked.

### Code clean-up of the compiler and UBECore (started 2026-11-30)

The task: give bare numbers names, then improve readability, without
changing behaviour. It is refactoring, not rewriting. It was paused on
2026-11-30 when the language was redefined.

#### How a step is verified

Comparing LLVM byte for byte does not work as a check here. The compiler
numbers every declaration and embeds source positions, so one added constant
changes thousands of lines. Each step is verified by:

1. `runtime/managed-source-identities.ps1 -Write` when a file listed in
   `runtime/managed-support-sources.txt` changed.
2. `bootstrap/tools/build-compiler.ps1` with the seed, to prove the VB6 path
   still builds the sources.
3. `bootstrap/tests/self-hosting/rebuild-check.ps1`, started from a compiler
   that was itself built from the changed sources. Started from an older
   compiler it fails, because support sources are compiled into every program
   and need one build to settle.
4. `bootstrap/tests/self-hosting/check.ps1` and the gates that cover the module.

Gates that compile through the seed name every module file they need. When a
UBECore module starts to use another module, add that module to every list
that names the first one. Search the test scripts for the module name.
`CharacterCodes` and `ErrorNumbers` go first in each list.

`runtime/tests/managed-text/support-roles-check.ps1` compares declaration
numbers counted by hand for `Text.bas`, `ManagedMemory.bas` and
`BinaryFloatPower.bas`. Adding or removing a module-level declaration in one
of them moves the expected numbers. A wrong number for the power function
exits with 18 plus the case number. That looks like the probe's "unexpected
error" code but is the eleventh role mismatch.

#### Done: named constants in UBECore

- `std-lib/src/portable/Utf8.bas`: 19 named constants replace 32 bare
  numbers. `std-lib/tests/unicode-scalars/check.ps1` round-trips all
  1,112,064 scalars at O0 and O2.
- Four shared public constant modules in `std-lib/src/portable/`. They are
  the first sources, in this order, in `std-lib/UBECore.UBE`,
  `compiler/Compiler.UBE` and `runtime/managed-support-sources.txt`. Other
  modules write the names in full (`CharacterCodes.Comma`,
  `ErrorNumbers.Overflow`).

  | Module | Holds |
  |---|---|
  | `CharacterCodes.bas` | ASCII character codes |
  | `ErrorNumbers.bas` | The VB6 run-time error numbers that UBECore reports. It gained `DeviceIOError` (57) and `FileAlreadyExists` (58) |
  | `FileFailures.bas` | The values that file operations report through `Failure`, as `../std-lib/FILE-BYTES-CONTRACT.md` defines them |
  | `FloatFormats.bas` | The fixed numbers of the IEEE Single and Double formats, the `Kind` values of `BinaryFloatValues.TryDecode`, and the scratch size `BinaryFloat.TryDecimalDigits` needs |

- The rest of UBECore: `InvariantNumbers`, `ByteText`, `WindowsPaths`,
  `WindowsArguments`, `WindowsImages`, `FileBytes`, `StandardStreams`,
  `BinaryFloat`, `BinaryFloatValues`, `BinaryFloatMath`, `BinaryFloatText`,
  `BinaryFloatPower`, `Text`, `TextPublication` and `ByteBuffers`.
  `BinaryFloatMath` has public names for its `Operation` argument and
  `StandardStreams` for its `Stream` argument.
- Bare numbers in UBECore outside constant declarations went from about 700
  to about 150. Most of those left are the number 2 in binary arithmetic.
- Left as numbers on purpose, because their reason is not recorded and a
  name would be a guess: four bounds in `BinaryFloatPower.Exact` and
  `TryFinite` (11, 13, 34 and 12), and the bounds of fixed-size local arrays.

Verified on 2026-11-30 with a compiler built from the final sources by the seed
and then by itself:

- `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <UBE.exe>`
  passes; successive compiler LLVM is byte-identical, SHA256
  `8438F71471BAAB45A0A7A781C84B79AFB77DE911CABC64A782F0849BB2EEDF3B`.
- `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>`
  passes 1012 assertions. The count rose from 1004 because its `UnicodeScalars`
  case now lists two shared modules.
- `bootstrap/tools/run-gates.ps1`: 114 passed, 5 failed, 26 skipped. Four
  were the failures known then (`debug-capability`, `concurrent-compilation`,
  `support-install-check`, `host-ide`). The fifth was the conformance gate
  itself, whose `UnicodeScalars` case lacked the shared modules; it was
  repaired and passes as shown in the line above.

**Found, still open.** Two `Failure` values disagree with
`FILE-BYTES-CONTRACT.md`. `WindowsPaths` reports 3 for an allocation failure
(the contract says 8, and 3 means "open failed"); its test README documents
3. `WindowsImages` reports 16 for "not a valid image" (the contract says 16
means "flush failed"). Both have a private named constant with a comment.
Changing the values changes behaviour and needs the owner's decision.

#### Done: error numbers in the compiler

The compiler's 20 bare run-time error numbers (`SetError(5)`, `Err.Raise 5`
and the like, in `CompilerAssets`, `NativeBackend`, `NativeToolArguments`,
`OutputPublication` and `SourceScanner`) use `ErrorNumbers`.

Verified on 2026-11-30: the seed and the self-built compiler build the
sources; `rebuild-check.ps1` passes (LLVM SHA256
`63B583DB773F3671CB269F8C1FB7385B082DBD748A4988FE3C49A8BE81CBD031`);
conformance passes 1012 assertions; `run-gates.ps1` gives 114 passed, 5
failed, 26 skipped. The fifth failure, `source-scanning/allocation-check.ps1`,
lacked `ErrorNumbers` in its module list and passes after the repair.

#### Done: the compiler's fixed text is readable

The texts the compiler prints or compares are in a readable catalog,
`text/catalog.json` (131 texts in seven groups on 2026-11-30).
`../bootstrap/tools/compiler-text.ps1` writes or checks
the generated module `src/CompilerText.bas`. `text/README.md` describes the
format and the functions. `build-compiler.ps1` checks the module against the
catalog before every build.

Decision: a catalog and a generated module, not `String` literals in the
compiler's source. Reasons:

- `Bytes = "text"` is not available: an array is assigned only from an array
  of the same element type and rank.
- A `String` literal in a compiled program is a managed allocation each time
  it is evaluated (`NativeText.Literal` calls `Text.FromUtf8`). `String` in
  the compiler would link the collector into it and need managed `String` in
  the seed. Making literals static is an item in `Roadmap.md`.

Facts to keep:

- The byte tables are gone from `CompilerMessages` (1,149 lines to 136),
  `PrimitiveRoles` (1,831 to 665), `ManagedSupport`, `NativeToolArguments`,
  `OutputPublication`, `CompilerAssets` and `CompilerCommand`.
- The seed accepts a limited number of tokens for a project
  (`MaximumProjectTokens` in `../bootstrap/src/SourceParser.bas`; 262,144
  then, 524,288 since 2026-12-01). One generated line for each character
  went over the limit, so the module packs seven characters into each
  `LongLong` constant.
- `CompilerText` depends only on `BufferPrimitives`. Keep it that way: every
  fixed module list that names one of the seven modules above also names
  `CompilerText.bas`, and a wider dependency would have to be added to each
  list.

Verified on 2026-11-30 with a compiler built from the final sources by the seed
and then by itself: `rebuild-check.ps1` passes (LLVM SHA256
`2DCFA3C74036E6C687E2DDCD1FDF27D2AB2009DDD6C69A05EB40247ED12B461F`);
conformance passes 1012 assertions; `run-gates.ps1` gives 115 passed, 4 failed,
26 skipped, and the four were the failures known then.

Not converted, left for the readability pass: the keyword recognizer
`SyntaxTokens.WordCode` and `SyntaxTokens.IsLifecycleName` compare character
codes directly, and `ManagedSupport.NeedsSource` spells three primitive name
spaces inline.

#### Partly done: names for the diagnostic numbers

About 500 bare numbers are the identities of diagnostics: the `Code` and
`Reason` of `Reject(...)` calls, and `Failure`, `Stage` and `Mode` values.
`CompilerMessages.TryWriteError` prints them to the user as
`(operation/code/reason)` with no message text. Only the scanner's codes are
documented (`../bootstrap/SOURCE-SCANNING.md`). Tests assert the numbers, so
the values must not change.

The pattern:

- Each module declares its codes and reasons as constants directly under its
  header, grouped by code, and passes the names to `Reject`. One number may
  have two names when a module uses it for unrelated conditions.
- The codes of `DeclarationBinder.BindingDiagnostic` are public constants of
  `DeclarationBinder`. Every module that reports a `BindingDiagnostic` uses
  them and declares only its own reasons.

  | Code | Name |
  |---|---|
  | 1 | `DuplicateName` |
  | 2 | `UnknownName` |
  | 3 | `InvalidUse` |
  | 4 | `AmbiguousName` |
  | 5 | `InvalidEntry` |
  | 6 | `LimitExceeded` |
  | 7 | `OutOfStorage` |
  | 8 | `Unsupported` |
  | 9 | `InvalidFacts` |
  | 10 | `InvalidArguments` |
  | 11 | `InvalidConstant` |
  | 12 | `UnknownLabel` |

- A cancelled request reports `SourceScanner.Cancelled` (104).
- The scanner and the parser keep private codes; their meanings differ.

Done (2026-11-30), about 400 places: every module that reports through
`Reject`: `SourceScanner`, `SourceParser`, `DeclarationBinder`,
`ExpressionBinder`, `PrimitiveRoles`, `NativePlanning`, `AggregateLayout`,
`ManagedSupport`, `ConditionalExpressions`, `ConditionalSource`.

Verified on 2026-11-30 with a compiler built from these sources by the seed and
then by itself: `rebuild-check.ps1` passes (LLVM SHA256
`95671CA61CB9AFA56E4566872FEDB72A2D3B43860346764E35D512C5D425E88E`);
conformance passes 1012 assertions; `run-gates.ps1` gives 116 passed, 3 failed,
26 skipped. The three were `debug-capability`, `concurrent-compilation` and
`support-install-check`.

**Open:** the modules that report through `Failure`,
`FailureCode`/`FailureReason`, `Stage`, `Mode` or `Operation` values instead
of `Reject`: `ProjectLoader`, `ProjectManifest`, `ProjectSyntax`,
`OutputPublication`, `NativeLowering`, `NativeStorage`, `NativeFrames`,
`NativeEmission`, `NativeBackend`, `NativeEscapes`, `NativeCompilation`,
`CompilationRequest`, `LLVMWriter` and smaller ones. Their number spaces
were surveyed (read only). The results:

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

#### A note on one gate

`bootstrap/tests/host-ide/check.ps1` timed out in `VB6.EXE /runexit` three
times on 2026-11-30 and passed in later runs. The likely cause: VB6
sometimes starts with a "VB 6 Resource Editor" message box that blocks it
until it is closed (see `../VB6.md`).

### Architecture-review follow-up (started 2026-11-28)

The review's decisions are in
`../project-docs/Architecture-Decisions.md`. The list of what remains is in
`../Workplan.md` under "Architecture review follow-up". The work was paused
on 2026-11-28. The parts below were finished and verified within their
stated scope.

#### Open

1. Library use through the compilation interface: requests at the same time
   with different catalogs, nominal types and classes, `Friend` visibility,
   and a project that lists a catalog source itself. When a project lists a
   catalog source, the two declarations are in separate domains today; which
   identity they share is not decided. The choice of text-support
   dependencies is cautious, and the whole catalog still causes private
   support to be parsed when no support is emitted. Refine this through
   semantic dependencies, not by filtering source text. Write the public
   documentation of the resolver after it is verified. (The stale probe of
   `bootstrap/tests/native-intrinsics/` is no longer a task: that gate was
   retired on 2026-11-30, `../bootstrap/RECORDS.md`, "Gates retired on
   2026-11-30".)
2. Run the strengthened primitive-authority gate (see "Checked publication"
   below).
3. Run the final gate for concurrent compilation and same-output ownership
   ([CONCURRENCY.md](CONCURRENCY.md), "Same-output ownership"), and put
   cancellation into the binder, the layout pass and the planner. Timing
   after the allocation-pressure change is not measured.

The gate `compiler/tests/debug-capability/check.ps1`, which failed when the
work was paused, passes again since 2026-12-05 (`Roadmap.md`).

#### Finding the standard library automatically

An ordinary project does not list the sources of the standard library. The
compiler looks the library up in the configured library location and
resolves declarations and their dependencies from the editable source. No
generated index has to be refreshed after a library edit. The resolver keeps
package visibility and keeps the private, checked runtime-support domain
apart. `Compiler.UBE` may keep its explicit library sources so that the seed
can build it; the seed needs no resolver. The decision is in
[Architecture-Decisions.md](../project-docs/Architecture-Decisions.md#automatic-standard-library-discovery).

Verified so far: lookup at O0/O2, private helpers and module start-up,
refusal by visibility, reload of an edited source and bodies that are not
used. A program of numbers only, with the whole default catalog, emits only
`Main` and the start-up of its module. The resolver gate passes 40 O0/O2
assertions, evidence
`%TEMP%/ube standard library babfd2e0-3f03-4776-9b72-69c4ca90d6bd`.
What is open is item 1 above.

#### Output reservation

The rule and what is built are in [CONCURRENCY.md](CONCURRENCY.md),
"Same-output ownership".

`rtk proxy powershell -NoProfile -File bootstrap/tests/output-publication/lease-check.ps1
-BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed b90dd7a2-c84a-4d71-9275-4a526cab1c11/UBE-Bootstrap.exe"
-CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube architecture combined compiler 20261128/UBE.exe"`
passed. Evidence: `%TEMP%/ube publication 9ad77878-9602-4eeb-a35a-1d7ef8538057`.

- O0/O2 cases cover namespace/case/hardlink/junction aliases, independent
  outputs, release/reacquisition and original-byte preservation.
- Process tests cover native, seed and product contenders, refusal before
  project load and owner-process exit.
- A real replacement keeps the identities of the old and the new file until
  release and rejects an obsolete snapshot.
- Invalid UTF-8, a wrong token kind and an injected close failure with retry
  keep the ownership and the first failure.
- The process driver is O0; the close-fault driver remains optnone with
  production callees compiled at O0/O2.

The earlier publication gate also passed 23 cases and 118 preparation
allocation-fault sites at O0/O2 with its negative control. Not covered:
every allocation fault in the reservation code, another session or user, and
the complete gate with requests at the same time.

#### Checked publication and collection under allocation pressure

Compiler: `%TEMP%/ube checked publication corrected compiler/UBE.exe`,
SHA-256 `D00694FF12F90ECD2B75928B93827A131F13EF3FD44F14C386F8F18E3797F43D`.

What was built:

- `String` publication is checked in installed UBE support
  ([TEXT-SUPPORT.md](TEXT-SUPPORT.md), "Publishing text made by other
  code"), with authority checks for the collector and the monitor roles.
  Finding a library through ordinary lookup gives it no authority of
  internal support.
- The runtime collects when allocation pressure passes a bound, at the
  existing safe point for allocation, with the existing collector. Live
  values, construction roots, thread coordination and `Err` are kept. Before
  the change a test workload kept 1028 allocations after 512 rounds with
  only nine roots; an explicit collection reduced them to four.

Verification:

- `rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
  -CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube checked publication corrected compiler/UBE.exe"
  -BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed 46477fc8-0230-44ab-8a04-d579b9dd0543/UBE-Bootstrap.exe"`
  passed all 1004 common CLI conformance assertions.
  Evidence: `%TEMP%/ube compiler conformance a7199d21-ff53-4c3c-bcb8-e3fed0bb0b87`.
- `rtk proxy powershell -NoProfile -File compiler/tests/primitive-authority/check.ps1
  -CompilerExe <combined compiler>` passed 52 gate assertions plus source assertions
  at O0/O2. Evidence: `%TEMP%/ube primitive
  authority cb87cccc-5319-4683-97ed-f82e7eaa926e`. They cover the full
  ordinary public UBECore package, malformed UTF-8 and scalar counts, an
  unchanged destination and candidates that can be repaired, misuse across
  threads and of consumed or abandoned candidates, custom construction of
  reversed bytes, supplementary scalars and an embedded NUL, restricted
  roles that are declared again, copied or renamed, changed installed
  identities and a changed-value negative control.
- `rtk proxy powershell -NoProfile -File compiler/tests/performance/pressure-check.ps1
  -CompilerExe <combined compiler>` passed 12 O0/O2 cases, including concurrent
  allocating workers and explicit collection controls. Evidence: `%TEMP%/ube
  allocation pressure 87b48578-301d-42d6-9801-e6c7b4c2a88d`.
- The managed fault, graph, rendezvous and metadata-growth suites and the
  native thread lifecycle gate also pass. Commands, negative controls and
  artifact identities are in `tests/performance/RESULTS.md`. The benchmark
  table there was measured before this change.

**Open:** the primitive-authority gate was made stronger afterwards and that
form has not been run. A later 52-assertion run
(`%TEMP%/ube primitive authority f0e96798-8c60-4bd3-85d2-2f112dd2ffdc`)
passed, but its case with a changed installation left out the `library`
folder and could so fail for the wrong reason. The harness now copies
`library`, proves that the unchanged installation works, and requires the
refusal at the edited `TextPublication.bas`.

#### Debug information requests

What the compiler does and what the gate checks are in
`tests/debug-capability/README.md`.

`rtk proxy powershell -NoProfile -File compiler/tests/debug-capability/check.ps1
-CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube debug capability stable compiler/UBE.exe"`
passed 127 assertions.
Evidence: `%TEMP%/ube debug capability a617f03a-39c3-4f24-9a2f-bc2f3cfda50a`.

For the unoptimized build to link without `__chkstk`, the warning text was
shortened, the shared test for an aggregate argument became
`ManagedLayouts.IsAggregateArgument`, and the quota test became
`NativeCompilation.NeedsReplay`. `LookupName` and `OutputConflictText` (4496
and 5880 bytes of frame) were split the same way. The conditional project
checks passed after these changes; evidence
`%TEMP%/ube conditional projects daf57fd3-c095-479d-883d-155056b303e1`.

#### Stopping a compilation

A request that was asked to stop ends with `E_CANCELLED`. The code is 104
everywhere.

What was built:

- **Request.** `CompilerMessages.CancelledError` prints `E_CANCELLED`. The
  request passes on code 104 from the emitter or the backend. It does not
  look at a later stop flag to rename another failure. A request that is
  stopped before it starts ends before it reserves the output. The last
  check is immediately before `TryCommit`. A commit that succeeded is never
  called cancelled afterwards.
- **Scanner.** Validation checks for a stop at entry and after every 256
  Unicode scalar values. It returns scanner code 104 with byte, line and
  column. Loading maps the code to `E_CANCELLED`.
- **Emitter.** `NativeEmission.Charge` checks every 256 units of work, so
  one large procedure can stop before its end. `TryContinue` adds checks at
  each symbol, at the start of a worker and at each output chunk. A failure
  already recorded is kept; otherwise code 104 and the current source node
  are recorded. A quota failure keeps its precedence.
- **Native tools.** `NativeBackend.TryRun` checks the calling thread's stop
  request before it creates the log and the child process, and in its
  existing wait loop of 50 ms. It returns `NativeBackend.Cancelled` (104)
  and uses the existing path of terminate, wait and close. A tool or
  input/output failure seen earlier keeps its own path; a later stop does
  not rename it.

Verification:

| Gate | Result | Evidence under `%TEMP%` |
|---|---|---|
| `rtk proxy powershell -NoProfile -File compiler/tests/request-cancellation/check.ps1 -CompilerExe <that executable>` with `ube architecture combined compiler 20261128/UBE.exe` | Passes at O0/O2: exact rendering, metadata reset, no owners acquired by the stopped request, unchanged destination, and a later unrelated request's ordinary load failure | `ube request cancellation 7bedbfb2-c5de-4dce-9eec-941c65fcb577` |
| `rtk proxy powershell -NoProfile -File compiler/tests/scanner-cancellation/check.ps1 -CompilerExe <b6d42 second self-build compiler>` | Passes at O0/O2: cancelled begin/scan, zero published token count, unaffected scanner success and unchanged malformed UTF-8 diagnostic. Before the change the same fixture failed with exit 11 (`a60c0481-4eed-4b7e-b6ad-f6a90cc32714`) | `ube scanner cancellation 47d7331f-0682-47d8-a1bf-e7ce81f7584a` |
| Mid-loop scanner and parser cancellation (17 cases), conditional traversal (six cases), cancellable chunked source reads | Pass at O0/O2 with negative controls that switch the checks off. Commands and evidence: `tests/scanner-cancellation/README.md` | |
| `rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1 -BootstrapExe "C:/Users/Ubehage/AppData/Local/Temp/ube lease seed 46477fc8-0230-44ab-8a04-d579b9dd0543/UBE-Bootstrap.exe"` | All 90 O0/O2 groups | `ube source scanning 08155887-5d58-463f-8ba0-a49dd56cab61` |
| `rtk proxy powershell -NoProfile -File compiler/tests/emission-cancellation/check.ps1 -CompilerExe <compatible compiler>` (run on the O0 package and its O2 copy, with the seed `ube lease seed f949d604-d4b8-4154-b0ed-89dda7d7b140/UBE-Bootstrap.exe`) | O0 and O2: stop within 256 charges, earlier failure, node and work count kept, the caller's work unaffected, quota failure unchanged. Before the change the probe failed with exit 2 (`ube emission cancellation baseline 3b329c63-3933-4588-bebf-14b77684f4c9`) | `ube emission cancellation 701d9212-fb0d-4fdc-9d05-2786c7548f30` (`o0/probe.exe`, `o2/probe-o2.exe`) |
| `rtk proxy powershell -NoProfile -File compiler/tests/backend-cancellation/check.ps1 -CompilerExe "C:/Users/Ubehage/AppData/Local/Temp/ube compiler rebuild b6d42d2d-883c-4198-b223-776c5aa59025/generation-2/UBE.exe"` | O2, both cases: a worker stopped before the start creates no log and no child; a stop after a native child wrote its marker completes within the 10-second limit of the assertion. Both require code 104, no file or process owner left, no surviving child, an unaffected calling thread and a later native tool that works | `ube backend cancellation 6d6ed6eb-9d00-4e66-845f-2b7bd222a7cd` |
| The same with `-WithoutCancellation -Modes 2` (the two checks removed from the packaged source) | Fails as it must, with probe exit 6 | `ube backend cancellation 10d2c766-e58a-4f65-8cb1-986bd5eaf3a4` |
| `rtk proxy powershell -NoProfile -File compiler/tests/backend-cancellation/check.ps1 -CompilerExe <that combined artifact> -Optimization 0` with `ube library suffix combined compiler revised 20261128/UBE.exe` | O0, both cases, with the same requirements | `ube backend cancellation 30e1f6ba-486a-450d-9459-6474effd36e1` |

Not shown by these gates: a promise of 50 ms in real time, the end of
grandchild processes, a retry after an injected clean-up failure, and
cancellation through a whole request with its publication. The scanner gates
count checks; they give no time limit for an operation that is blocked in
the operating system. The complete emission harness was not run against the
final sources. Cancellation in the binder, the layout pass and the planner
is open (item 3 above).
