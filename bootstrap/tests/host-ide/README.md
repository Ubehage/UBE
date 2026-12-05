# Ending the bootstrap inside the VB6 IDE

When the bootstrap runs as a built executable it ends by calling the Windows
function `ExitProcess` with its exit code. Inside the VB6 IDE that call would
close the IDE itself. So the bootstrap ends the process only when it is not
running in the IDE. This gate checks both cases.

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/host-ide/check.ps1
```

VB6 needs access to the registry entries of its installation. The gate starts
only temporary projects that it makes itself. It does not use a project that
is already open.

## What the gate does

- It copies the real `BootstrapMain` code and renames its entry procedure, so
  that a test caller can call it.
- It replaces only the reading of the command line and the writing of output.
  With these it selects each path: success, wrong usage, project failure,
  output failure and unexpected error.
- Each compiled EXE must end with the exact expected exit code (0, 2 or 1) and
  must not return to the caller.
- Each run inside the IDE must return to the caller with `IS_IN_IDE=True`.
  `/runexit` then closes that IDE normally.
- A negative control ends the process without the IDE check. It must stop the
  caller from writing its return marker. This is the behaviour before the fix.
- Every wait for a process is limited to 30 seconds. Evidence stays in a
  temporary folder.

The gate does not test how the IDE passes command-line arguments, and it does
not test console output.

## Recorded results

Passed on 2026-11-10 with VB6 6.00.9782. The scripts were run with
`rtk proxy powershell -NoProfile -File <script>`. The evidence folders are
under `C:\Users\Ubehage\AppData\Local\Temp`.

- `host-ide/check.ps1`: 10 cases plus the old-behavior negative control;
  `ube host ide f7f56992-a0a8-4e17-99d4-5832c67aad99`.
- `host-error-recovery/check.ps1`: four recovery cases including the missing-Resume
  negative control; `ube host error recovery 69eff74a-0d48-4283-9511-a2097e0e7868`.
  This script was removed later, on 2026-11-30; see
  [RECORDS.md](../../RECORDS.md).

The run of `project-loading/check.ps1` against the same sources is recorded in
the [project-loading gate](../project-loading/README.md).
