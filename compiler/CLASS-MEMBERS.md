# Class fields, methods and `Me`

This is the record of ordinary fields, `Sub` and `Function` methods and `Me`
in a class module. The work was finished on 2026-11-27. `Property`
procedures were added on 2026-12-01 and have their own record,
`tests/property/README.md`.

What the gates of this feature check, case by case, is in
[tests/class-members/README.md](tests/class-members/README.md). Classes in
UBE are VB6 class modules
([`../lang-doc/language-spec.md`](../lang-doc/language-spec.md), sections 2
and 6).

**Not built yet:**

- `Class_Initialize` and `Class_Terminate`. The compiler refuses them.
  `../lang-doc/language-spec.md` section 6 says UBE has both.
- Events, and interfaces with `Implements`.
- An array as a field (0/8/11).
- A method of an instance as the target of `CallNew`.
- A field passed `ByRef`, directly or through other procedures, to work that
  runs on another thread (reason 8/55).

*O0* and *O2* are the unoptimized and the optimized build. The *seed* is the
VB6-built bootstrap compiler.

## What the compiler does

### Members and `Me`

- A `Sub` or `Function` of a class gets the instance it was called on. The
  instance is fixed when the program is built.
- A field or method written without an object, and `Me`, mean that instance.
- `Me` cannot be assigned. Passed directly to a `ByRef` parameter that could
  change it, it is refused. `(Me)` in parentheses follows the rule for a
  temporary.
- `Me` is refused outside the code of an instance and in a declaration.
- `Private` members are visible in their class only. `Friend` members are
  visible in their package only.
- Members of a class are never found by the lookup of global names of
  standard modules.
- A member of an instance cannot be reached through the name of the class
  without an object.

### Fields

- A field may be a number, a `String`, a `Variant`, a reference to a class
  or to `Object`, or a record of fixed size.
- Each new object gets its own storage with neutral values.
- Assigning a reference keeps the identity of the object.
- Reading and writing a field, and fields of a nested record, use the
  existing checked loads, stores, conversions and write barriers.
- A field passed `ByRef` in an ordinary call keeps its owner alive for the
  whole call.
- A field declared with a value (`Public Value As Long = 1`) is refused;
  that form is not VB6 (`tests/non-vb6-forms/README.md`).

### Storage

- `AggregateLayout` keeps `InstanceCells` and `InstanceReferences` for the
  storage of an object. This is separate from the layout of a class
  reference, which is one cell.
- The offsets of fields follow the order of declaration. A record of fixed
  size keeps its own layout and the exact offsets of its managed references.
- `NativeManagedLayout` emits a separate layout of the object's storage that
  is not changed afterwards.
- The existing runtime operations `object.create` and `object.address`
  (which checks the class) allocate and reach that storage. The interface of
  the runtime did not change.
- Fields are not part of module storage, of the frames of ordinary locals,
  or of the start-up code of a module.

### Calls

- A method has a hidden argument for the instance. It is a root in the frame
  of the call.
- An object written before the dot is evaluated once and kept before the
  arguments are evaluated. It stays the receiver also when an argument
  replaces the variable that named it and a collection runs.
- The check of the receiver's address refuses `Nothing` before anything else
  of the call is done.
- How a failure is delivered, how a failed statement is skipped and how a
  handler of the caller is entered did not change
  (`../lang-doc/language-spec.md`, section 3.4).

## Decisions

- **One object model.** The work builds on the managed class identities and
  the collector that existed. It adds no inheritance, no second object
  model and no members shared by all instances.
- **No feature falls back to module behaviour.** A member form that is not
  built is refused with a located message. It is never treated as a module
  variable.
- **The time limit for a native tool is 60 seconds** (it was 30). Reason: a
  build of the compiler's own LLVM, alone on the machine, took 37002 ms. The
  limit itself, the clean-up of the child process, the bound of the log, the
  protection of the earlier output and the messages remain. The seed keeps
  its own limit. Evidence of the measurement:
  `%TEMP%/ube class backend timing a514b181-2194-4d30-ac1e-7ad5553fefb7`
  (LLVM emitted in 8062 ms, import library in 45 ms, O2 compile and link in
  37002 ms, exit 0 under a host limit of 120 seconds).
- **No stack probe.** A helper was taken out of `LookupName`, whose O0 frame
  of 4144 bytes needed `__chkstk`. No check was switched off.

### The compiler used to start the final builds

The compiler that existed could not build the new sources within its limit
of 30 seconds. So one compiler was made by hand, once, and the ordinary
gates were then run on what it built.

- Package: `%TEMP%/ube class warm compiler 6c98695a-c1f7-4eae-9bb5-af3e7e7e0382`,
  made with `bootstrap/tools/self-host-sources.ps1 -Kind Exe -Optimization 2`.
  It keeps `sources.sha256`, the matching LLVM assets, the packaged managed
  support, and `initial-compiler.json` with the hash of the 5c66 compiler
  that emitted it.
- Parity checks passed before packaging: 256588 runtime bytes, 335
  templates/49431 bytes (sum3964524), 45 imports and 15 ordered
  managed-support sources.
- `--emit-llvm` took 7931 ms; `llvm-dlltool -m i386:x86-64` took 46 ms.
  Clang was called directly with
  `--target=x86_64-pc-windows-msvc -fuse-ld=lld -nostdlib -O2`, the emitted
  LLVM, the generated Kernel32 import archive and
  `-Wl,/entry:main,/subsystem:console,/stack:8388608`, and finished in
  32216 ms. No stack check was switched off.
- The executable passes the checks of an AMD64 PE32+ header. Its SHA256 is
  `B64CA9398D5060A32652494520703B8BB693A3797D1003F6E3177848F771B000`.
- The package keeps the exact arguments, exit codes, times and output of
  each step.

This compiler is not itself verified. The gates below verify the compilers
that were built from it in the ordinary way.

## Verification

Final compiler: `%TEMP%/ube compiler rebuild 97b47838-ae5e-43b6-94dd-45ef39c127d2/generation-2/UBE.exe`,
SHA256 `5510298EAFD95492DD619683B3B562A07408F5764894EDCE0D86D10646B3DA98`.
All commands below start with `rtk proxy powershell -NoProfile -File`.
The seed is the e0874b0b package named in [IDE-CONTEXT.md](IDE-CONTEXT.md).

| Gate | Command and result | Evidence directory under %TEMP% |
|---|---|---|
| Repeated ordinary build | `bootstrap/tests/self-hosting/rebuild-check.ps1 -InitialCompilerExe <6c98695a warm compiler>`; PASS, 41188/40612 ms, identical sources/assets and LLVM, native differences only in COFF timestamp | ube compiler rebuild 97b47838-ae5e-43b6-94dd-45ef39c127d2 |
| Common conformance | `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <final compiler> -BootstrapExe <e0874b0b seed> -CompilerOnly`; PASS 518 assertions, including real 60-second backend timeout and unchanged prior output | ube compiler conformance b73b763b-38b4-45e0-b519-2c858f581232 |
| Class source, GC and allocation | `compiler/tests/class-members/check.ps1 -CompilerExe <final compiler>`; PASS 28 checks: six execution, four collector, four allocation/retention-control and fourteen located diagnostics | ube class members 2896db41-3e1b-4936-a723-d067879c06b5 |
| Failed field assignment | Same command with `-Suite Execution` after adding failed-RHS destination preservation; PASS six O0/O2 runs | ube class members fef0316a-d721-4bc7-a6a4-8be993413c27 |
| Concurrent classes | `bootstrap/tests/concurrent-compilation/check.ps1 -BootstrapExe <e0874b0b seed> -ClassOnly`; PASS six independent/simultaneous/swapped class cases | ube concurrent compilation dd38aac0-e36d-4c1d-b70a-9958dd972e1e |
| Full concurrency | Same command without `-ClassOnly`; PASS all existing worker, quota, publication, cleanup, backend, context and class cases; timeout/recovery at 61119 ms | ube concurrent compilation 1de79e39-72f7-4f57-9b4f-6e56b6a67138 |
| Layout regression | `bootstrap/tests/semantic-storage/check.ps1 -BootstrapExe <e0874b0b seed>`; PASS 78 cases/26357 assertions at O0/O2, changed-role rejection at assertion 432 and production no-stack-probe checks | ube semantic storage 925b8737-5d97-4fe7-8a5d-96aa0c743f5f |
| Backend deadline | `bootstrap/tests/native-backend-ube/check.ps1 -BootstrapExe <e0874b0b seed>`; PASS 13 probes at O0/O2, logical 40-second success, 60-second timeout, retained cleanup/retry and restored-30-second negative control | ube native backend e1b3de98-5484-4f3b-bf7f-630c762d8d1b |
| Class admission | `compiler/tests/object-monitors/admission-check.ps1 -CompilerExe <final compiler>`; PASS 13 cases, including fields/methods admitted and exact hook rejection | ube class admission fe571e0c-b373-41aa-9ab4-618e3b73c24d |
| Empty-class references | `compiler/tests/object-monitors/reference-check.ps1 -CompilerExe <final compiler>`; PASS six O0/O2 runs | ube object references 41cf9b36-ea4b-4073-90e8-b9f6e5584233 |
| Locks | `compiler/tests/object-monitors/lock-check.ps1 -CompilerExe <final compiler>`; PASS six runs | ube object references 2297e4fd-8efa-45dd-9839-f0c1ec99bd77 |
| Exact cleanup | `compiler/tests/object-monitors/cleanup-check.ps1 -ProgramIR <2297e4fd/locks-O0-positive.ll>`; PASS four O0/O2 oracle/control runs | ube source monitor oracle 84723486-b7ff-4cae-986c-8e898a8ad2dd |

Successive LLVM SHA256:
`143356806E42645A588DB10005A3A44D7D8945275A2F23D50C9D6A2DB57530A4`.

Further results:

- `compiler/tests/class-members/binding-check.ps1 -CompilerExe <5c66 compiler>`
  builds the compiler's real front end and checks the facts the binder
  records about receivers, visibility and refusals. It passes 20 cases with
  six O0/O2 positive/control runs in
  `ube instance binding 34ea17fd-9e12-4df8-b0f7-cafdb025221e`.
- Package validation passes 350 assertions in
  `ube self-host sources 1c6f056f-ddc7-4ea4-87c5-406df2c79f94`.
- The class gate includes a failed right-hand side that must leave the field
  as it was, and a real allocation failure through the retries of a
  construction. Without a handler and with one, the old object is kept,
  `Err` is 7, no half-made object is left behind, and a later construction
  succeeds. The negative controls exit with 4, as they must.
- The Counter example of the manual passes all four extracted O0/O2
  expected/changed runs on the final compiler
  (`ube class example 8720ba37-58a0-4690-9f18-034fe8807b7c`).
  Documentation validation passes 278 pages/4806 references/191 word pages and
  13 navigation logic groups. Not verified: how the pages look in a browser,
  navigation by clicking in local files, and the clipboard.

Changes since these runs:

- The class gate has 27 checks today. The fourteenth diagnostic case
  required a `Property` in a class to be refused and was taken out when
  `Property` procedures were added.
- `bootstrap/tests/native-backend-ube` was removed later
  (`../bootstrap/RECORDS.md`).
- The seed's own part of the conformance gate was not run again for this
  work; no change to the seed's language was made.
