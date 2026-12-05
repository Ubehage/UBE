# Declaration binding gates

These gates test `ProjectSyntax` and `DeclarationBinder` of the UBE-written
compiler, built by the seed. The interface, the record fields and the
diagnostic codes are in
[`../../DECLARATION-BINDING.md`](../../DECLARATION-BINDING.md).

## Running them

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/declaration-binding/check.ps1 -BootstrapExe <executable>
```

`allocation-check.ps1` and `handler-scope-check.ps1` take the same
`-BootstrapExe` argument. `<executable>` is a seed built by VB6; `check.ps1`
and `allocation-check.ps1` build one themselves when it is left out.

| Script | Tests | Evidence folder under `%TEMP%` |
|---|---|---|
| `check.ps1` | declaration binding on real projects | `ube declaration binding <guid>` |
| `allocation-check.ps1` | failed allocations inside the binder | `ube binder allocation <guid>` |
| `handler-scope-check.ps1` | that each running procedure has its own `On Error` state | `ube handler scopes <guid>` |

## `check.ps1`

The seed builds the real scanner, parser, project storage and declaration
binder together with the portable part of UBECore. The test projects are then
read from files when the test program runs. Their procedure bodies are data
for the binder; the seed does not compile them.

The gate checks:

- the number of each declaration, the order of parameters and fields, regions,
  visibility and its defaults, scalar and record signatures, array rank and
  the selected entry;
- errors for duplicates, unknown names and wrong types;
- that the old output is kept after a failure, that two runs give the same
  result and that two projects do not affect each other;
- `Type` declarations that refer to themselves, which are resolved as links
  only;
- real compiler and library modules as a large input;
- diagnostics with the position inside the right module, also for an error in
  the second module of a project;
- a body with a call to an unknown name, which must still pass, because this
  step does not check bodies.

Size and damage cases:

- Two generated modules with exactly 16,384 symbols are accepted, and so are
  16,386 symbols.
- A project of exactly 131,072 nodes is accepted, and so is one more node.
- Damaged token spans, module ranges, package names and node links that form
  a loop give a controlled diagnostic, and the symbols bound before are kept.
- A new project bound after the failures publishes exactly its own two
  declarations.

The O0 and O2 programs are built from the same emitted library. As a control,
a `Friend` declaration in a real file is changed to `Public`; the unchanged
visibility assertion must then fail. The production modules compiled alone, at
both levels, must not refer to the stack-page helper of the test driver. The
evidence folder keeps the numbered assertions, the emitted IR, the programs
and the logs of the child processes.

## Recorded results

`check.ps1`: the 2026-11-13 cumulative-node regression passed32 cases and20,685 assertions
at O0/O2, including90,012 nodes across three real modules, exactly131,072 nodes,
binding at that capacity, refusal of one extra module node, unchanged committed
count, and rebinding after refusal. The existing changed-visibility control
failed at exact assertion814. Command: `check.ps1 -BootstrapExe <host>` using
`C:\Users\Ubehage\AppData\Local\Temp\ube source parsing 03d40ecc-0bae-45e3-b426-228d589ea920\build\UBE-Bootstrap.exe`.
Evidence: `C:\Users\Ubehage\AppData\Local\Temp\ube declaration binding e29d5412-dd43-4540-a9ea-8e0b93e74161`.

The gate has changed since that run: the node and symbol limits were removed,
and the script now expects the extra node to be accepted. No newer run is
recorded here.

- `allocation-check.ps1`: 34 O0/O2 checks cover all eight binder allocation
  sites (both attempts), all 16 prior symbol fields, successful retry, sticky
  Err, depth refusal through 256 and zero live allocations after disposal.
  Evidence: `ube binder allocation fc834448-1d00-4331-b0e9-84647d98ab22`.
- `append-check.ps1`: 56 O0/O2 checks cover all nine append allocation sites,
  depth refusal, ten metadata corruptions, and an injected failure after new
  byte/token tail writes. Committed module prefixes and counts remain intact;
  all owners are released. Evidence:
  `ube project append c3b617ff-dc8b-45c7-9541-528cc7ffc2f5`.
  This script and its probe `AppendProbe.bas` were removed from the repository
  after the run.
- `handler-scope-check.ps1`: O0/O2 success and changed-depth negative control
  verify independent caller/callee and recursive handler states, return without
  reset, local GoTo 0 and separate persistent Err. Evidence:
  `ube handler scopes fc10a9cf-046d-4eca-81e4-fdc45c6ff82f`.
