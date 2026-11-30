# If condition error regression

Run `rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1
-CompilerExe <compiler-or-seed.exe>` from the repository root.

The fixture checks recorded Err and normal False-branch selection for failed
block/single-line If, ElseIf chains, nested If, missing Else and integer division.
It checks remaining operands are abandoned, earlier calls remain observable,
stale Err does not prevent a successful True branch, On Error Resume Next uses
the same rule, enabled handlers receive control and active handlers do not
reenter. Pre/post Until failures must still leave their loops.

The unchanged source must return exactly 0 at O0 and O2. A changed-result control
must return exactly 1 at both levels. Compilation requires a success marker and
empty stderr; execution requires the exact status and empty stdout/stderr.
Every run retains compiler/source hashes, process logs and report.json in Temp.
Explicit Resume syntax is not supported and is not tested here.

The pre-fix compiler failed at O0 with exit 13, evidence
`ube if errors 9ba5203e-c1dd-475c-8c65-f8ac16d8526e`. The corrected seed passed
all four native runs in `ube if errors 0af4eba2-f50c-4685-a0ff-df3ac325ff6f`.
The final second self-built compiler passed all four in
`ube if errors ec38d045-df0f-4d57-97c6-914a5180bbfe`.
Compiler identities and broader checks are recorded in `../../Progress.md`.

## Records moved from compiler/Progress.md on 2026-11-30

These sections were moved here unchanged when `Progress.md` was reduced to the
active task.

### If condition error correction — 2026-11-28

The owner authorized this focused correction independently of the broader paused
architecture work below. NativeControl and the bootstrap SourceEmitter now route
default If/ElseIf condition failure to the normal False destination. Existing
error recording, handler dispatch and temporary retirement remain in use; loop
failure destinations are unchanged. Explicit Resume syntax remains unimplemented.

The new `tests/if-errors/check.ps1` reproduced the old behavior with exact exit
13 on the prior compiler (expected 0), evidence `%TEMP%/ube if errors
9ba5203e-c1dd-475c-8c65-f8ac16d8526e`. Corrected compiler and fresh seed both pass
O0/O2 exact exit 0 and changed-result exit 1. The updated source-scanning gate
passes 90 groups, including unchanged loop behavior and exact negative exit 23.
This focused correction is complete. Repeated self-build comparisons and all
1004 shared CLI conformance assertions passed. The broader architecture work
below remains paused; no commit or push was requested or performed.

Conformance command:
`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/check.ps1
-CompilerExe <initial corrected compiler> -BootstrapExe <fresh seed>`.
Evidence: `%TEMP%/ube compiler conformance 3a844d0e-16bd-4fef-bb40-b79543722084`.
The suite checks deterministic emission, exact native results, diagnostics,
preserved output on backend failures/timeouts and recovery through both paths.

`rtk proxy powershell -NoProfile -File bootstrap/tests/self-hosting/rebuild-check.ps1
-InitialCompilerExe <initial corrected compiler>` passed source/asset parity,
byte-identical successive LLVM and timestamp-normalized native image equality.
Evidence: `%TEMP%/ube compiler rebuild 8fb6c199-d6fa-4776-8548-d65d6b28678a`.
LLVM SHA256: `75FE785C37CFCB04A9D9167E59EC84E722CC011B0EFF197EED0A16557FB5A8FE`.
Final compiler: that directory's `generation-2/UBE.exe`, SHA256
`E99F0B8E678195B41E7D066FCF1E1AB47D151B73AA60FBA0D98D61A6C8153322`.
The same focused gate on this final compiler passed all four exact O0/O2 native
runs; evidence `%TEMP%/ube if errors ec38d045-df0f-4d57-97c6-914a5180bbfe`.

Documentation validation via
`rtk proxy powershell -NoProfile -File docs/assets/tools/validate-docs.ps1`
passed 278 public HTML files, 4807 references and 191 word pages. Browser
rendering remains unverified because the browser access host is unavailable.

Initial corrected compiler: `%TEMP%/ube if corrected compiler 20261128/UBE.exe`,
SHA256 `8CE9C0D2B777CA53C0174413EAFC587B571C9C3826B195162DF9E9CB51120AE4`.
Fresh seed: `%TEMP%/ube source scanning d8d1e912-6d9d-4a7a-be0d-604aef9e92c4/build/UBE-Bootstrap.exe`.
The seed build required execution outside the sandbox after VB6 reported
registry access failure; the approved rerun built successfully and passed its gate.

Focused commands:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <corrected compiler>
rtk proxy powershell -NoProfile -File compiler/tests/if-errors/check.ps1 -CompilerExe <fresh seed>
rtk proxy powershell -NoProfile -File bootstrap/tests/source-scanning/check.ps1
```

Focused evidence: `%TEMP%/ube if errors 6bacf727-c4cc-43f4-921f-a10a9cb0f3dd`
(compiler), `%TEMP%/ube if errors 0af4eba2-f50c-4685-a0ff-df3ac325ff6f` (seed).
The source-scanning evidence is the fresh seed's parent directory.
Earlier history below describing whole-If skipping is superseded by this correction.

