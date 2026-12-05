# Self-hosting gates

This folder holds three scripts. [SELF-HOSTING.md](../../SELF-HOSTING.md)
explains what self-hosting is.

| Script | Checks |
|---|---|
| `check.ps1` | The seed and the UBE compiler behave the same on the command line, for a common set of test programs. |
| `rebuild-check.ps1` | The UBE compiler, built by itself twice, gives the same result both times. |
| `package-check.ps1` | The compiler source package is made correctly. It builds no compiler. |

## Command-line conformance (`check.ps1`)

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/self-hosting/check.ps1 -CompilerExe <actual-UBE-compiler.exe> -BootstrapExe <UBE-Bootstrap.exe> -Clang 'C:\Program Files\LLVM\bin\clang.exe'
```

The UBE compiler must already have its files `llvm/templates.bin`,
`llvm/windows-runtime.ll` and `llvm/kernel32.def` beside its executable. The
script does not replace them and adds nothing to the UBE executable. Both
compilers get only their `--emit-llvm` and `--build` commands. One command
that is incomplete on purpose checks the usage exit code 2.

### The test programs

Every source is copied into its own project. There are nine families of
programs:

| Family | Covers |
|---|---|
| Return | A return value. |
| Multi | Several modules. |
| SourceError | Source errors, and execution that continues after a failed initializer. |
| Arrays | Dynamic arrays: values kept on resize, and copying. |
| File | Explicit file ownership. The bytes written are compared with bytes the script expects by itself. |
| Values | Records are copied independently. A `ByRef` alias of the original storage survives a resize in source. `Long` overflow and array bounds handlers leave the target of an assignment unchanged. Recovery succeeds afterwards. |
| IntegerOperations | Checked integer operations. It uses the source of the `integer-operations` gate. |
| UnicodeScalars | Unicode scalar encoding and decoding. It uses the source of the Unicode gate. That gate also compares every encoded byte with an independent reference. |
| CallNew | Threads started from source with `CallNew`. It uses the sources in `runtime/tests/callnew` without copying their algorithms: aliases of the creator's return value, ordered snapshots, grouped temporaries, delivery of a new failure, nested workers and the limit on live workers. |

For every family, both compilers must:

- emit the LLVM IR twice with identical bytes;
- build and run the program at O0 and O2;
- produce a program that returns 42, or zero for the IntegerOperations,
  UnicodeScalars and CallNew families.

Negative controls:

- In Return, the source is changed. The LLVM IR must change and the program
  must return 43.
- In CallNew, the expected value in the source is changed. The LLVM IR must
  change and the program must end with exit code 1. When the source is
  restored, the hash of the IR must be the original one again and the program
  must succeed.

### Success and failure

A successful command must exit with 0, write nothing to the error stream, and
print exactly the expected text. The seed prints its `PROJECT` and `MODULE`
lines and then its last line. The UBE compiler prints only its last line.

A controlled failure must exit with 1 and print a diagnostic. The bytes of an
output that existed before must be unchanged. No `.ube-*` stage folder may
remain beside it. The failure cases are:

- malformed source, in both modes, with the exact location
  `Malformed.bas:4:17`;
- a missing project file and a missing source;
- a copy of the UBE executable without its `llvm` files;
- an output path that is the source, the project file, or a hard link to the
  source;
- a native backend that is missing, exits with a code other than zero, writes
  no output, or never ends.

The backends for the last case are small fake tools that the script compiles
by itself. For three of them, the error stream must also contain an exact
text. It shows that the intended failure path was reached:

| Backend | Seed | UBE compiler |
|---|---|---|
| Missing | no extra text is required | no extra text is required |
| Exits with 29 | `failed with exit 29` | `0/102/29` |
| Writes no output | `not a bounded AMD64 PE32+ executable` | `0/3/0` |
| Never ends | `exceeded 30 second timeout` | `0/100/0` |

For the backend that never ends, the script also requires that the compiler
really waited: at least 29,000 ms for the seed and at least 59,000 ms for the
UBE compiler. A failure earlier, in the setup of the tool, cannot pass these
checks. After every backend failure, a build with the real Clang must
succeed and the program must return 42.

### Options

| Option | Effect |
|---|---|
| `-SeedOnly` | Runs the programs against the seed only. The output says that this is not a check of the UBE compiler. |
| `-CompilerOnly` | Runs the same complete set against the UBE compiler only, for example a later self-build. The seed result is taken from an earlier recorded run. It cannot be combined with `-SeedOnly`. It does not reduce the assertions for the UBE compiler. |
| `-ValuesOnly` | Runs only the Values family and the usage check. The other checks are not run and are not claimed. |
| `-CompilerSources <manifest>` | Also asks the UBE compiler to build the compiler source package that the manifest names, once, with a longer time limit. One successful build does not show that the two self-builds are equal; `rebuild-check.ps1` does that. |

All generated sources, LLVM IR, executables, logs and output stay in the
temporary folder that the script prints.

## Rebuild comparison (`rebuild-check.ps1`)

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <actual-UBE-compiler.exe>
```

The script calls `bootstrap/tools/build-compiler.ps1` twice, into new folders.
The initial compiler builds the first output. The first output builds the
second.

- `-Optimization` is 2 by default. `-Optimization 0` selects O0 for both
  builds.
- `-Clang` names the native backend.
- The initial compiler must already have its support files.
- `-FirstGenerationDirectory <package>` and
  `-SecondGenerationDirectory <package>` supply a build that was made before.
  Such a package must still have its successful build logs, its list of source
  hashes, its manifest, its executable and its support files. The report says
  that the build was reused; the comparison run does not claim that it saw
  that build happen. When a folder is not given, the script builds that output
  with the one before it.

The script checks:

- every source against its list of hashes and against the bytes in the
  repository;
- both manifests, both lists of hashes and all three support files, byte for
  byte;
- that both outputs emit the same first compiler source package, with LLVM IR
  that is identical byte for byte. Each full emission has a limit of 600
  seconds, and its success output is checked exactly;
- the native executables, first as they are. If they differ, only differences
  inside the four-byte `TimeDateStamp` field of the PE COFF header are
  allowed. The report gives the offset of the field, the offsets that differ
  and the original bytes. Copies with only those four bytes set to zero are
  kept and compared byte for byte. Any other difference fails: in size, in the
  header layout, or in any other byte. Paths, code, imports, debug data and
  checksums are not normalized.

The evidence folder keeps the LLVM IR, the output streams, the normalized
copies if any, and `report.txt`. The report names the hash of the initial
executable and the hashes of both results.

## Source packaging (`package-check.ps1`)

`compiler/Compiler.UBE` lists the compiler's sources in order.
`bootstrap/tools/self-host-sources.ps1` resolves the paths in it, which are
relative to the compiler folder and include explicit paths into the standard
library, and makes the self-contained package that the build and rebuild
scripts use. The build scripts build this package, not the compiler project
in the repository itself.

`package-check.ps1` checks the identities of the sources, that bytes and
hashes are the same in the package, and that a malformed manifest is refused.

## Recorded results

On 2026-11-20 two new self-builds passed in
`ube compiler rebuild 2a484f43-e11e-4490-8436-686fe60cb92a`.
Both emitted 18,788,096 identical LLVM bytes, SHA256
`0BA9B502C6860E4A0EBCEC47782D59F772EEADAE3688F1DDEE92E8D1DAF963C3`.
Native images differed only at byte 128 within the four-byte COFF timestamp.
The observed build processes took 19,633 ms and 20,167 ms. These were
acceptance runs, not separate measurements of speed. The initial UBE
executable was built from current sources with fresh VB6 seed
`ube native intrinsics f844bb77-293e-4c69-af9f-cdb03f67bbb6/build/UBE-Bootstrap.exe`.

The full common CLI gate then passed 1,004 assertions against that fresh seed
and the second self-build: `ube compiler conformance
d5054852-f940-4786-aa2d-c6f43fd1834e`. This includes both optimization levels,
deterministic output, all nine source families and backend timeout/failure
preservation followed by recovery.

Later runs are recorded in
[`compiler/FLOATING-POINT.md`](../../../compiler/FLOATING-POINT.md).

### First rebuild comparison

Passed on 2026-11-13 using the two separately built packages:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe "C:\Users\Ubehage\AppData\Local\Temp\ube compiler bounded native build\UBE.exe" -FirstGenerationDirectory "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build one" -SecondGenerationDirectory "C:\Users\Ubehage\AppData\Local\Temp\ube compiler self build two"
```

All source/asset comparisons passed. Both emitted 11,349,661 identical LLVM bytes,
SHA256 `4B50601911EDD1CEEE88C5E6E89966F822C66F8C50209F569A3CEE511CE84ACF`.
Native executables differed only at byte offset 128, within the COFF timestamp
field 128–131: first `49-77-F6-6A`, second `BA-77-F6-6A`. The retained copies with
those four timestamp bytes zeroed were byte-identical. No other byte differed.
Both normalized files have SHA256
`A86BCD238FEBA41C7F6249CFAF9084C9C7C1E11F45976B6E5978E3762FABFBD1`.
The raw native hashes and reuse qualification are in
`C:\Users\Ubehage\AppData\Local\Temp\ube compiler rebuild 88b30588-00d5-4f3c-b649-ffdd273efda0\report.txt`.
