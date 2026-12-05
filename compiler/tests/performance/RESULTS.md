# Windows x64 generated-program checkpoint, 2026-11-28

Recorded runs of the gates described in [DESIGN.md](DESIGN.md).

## The five programs

Compiler: `%TEMP%/ube compiler rebuild b6d42d2d-883c-4198-b223-776c5aa59025/generation-2/UBE.exe`.
SHA-256: `C5ED6B2976C03D6D0EEC754E480E7C5E7F488125DEEB6EAD13A142E02E38088F`.
Host: Windows 10.0.26300.0 x64, AMD64 Family 23 Model 113 Stepping 0,
32 logical processors, PowerShell 5.1.26100.10068.

Commands, with the compiler above substituted for `<compiler>`:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/performance/check.ps1 -CompilerExe <compiler>
rtk proxy powershell -NoProfile -File compiler/tests/performance/check.ps1 -CompilerExe <compiler> -Mode Measure -PreparedDirectory "$env:TEMP/ube generated performance 1cb67759-8216-4848-8643-a5278b9c6d0f" -Batch 1 -Repetitions 5
```

Results:

- All ten O0/O2 builds passed the exact checksum, zero-work and invalid-input
  checks.
- The measurement run passed another 40 correctness/input invocations, ten
  warmups, 50 timed workloads and 50 paired zero-work baselines.

The raw CSV, the report, the logs and the identities of the measurement run
are in `%TEMP%/ube generated performance dcc11b4d-e58d-466b-94d8-315d9db0d360/`.
The prepared sources, project files and exact native binaries are in the
preparation folder named in the command. Temporary folders may be deleted
later; the harness and fixtures in this folder are what reproduces the run.

The other agents working on the machine confirmed that their builds and tests
had stopped before the timing. The machine was not otherwise isolated.

Five measured repetitions, one batch, alternating seeds three/seven:

| Case | O0 workload ms median (range) | O2 workload ms median (range) | O0 image bytes | O2 image bytes |
|---|---:|---:|---:|---:|
| scalar/calls | 47 (46–63) | 16 (16–16) | 150016 | 168960 |
| array/record | 359 (359–360) | 110 (109–125) | 159232 | 178176 |
| managed String/object | 1250 (1234–1437) | 1453 (1250–1656) | 536064 | 911872 |
| allocation/collection | 187 (172–203) | 156 (156–172) | 536576 | 912896 |
| synchronized workers | 31 (15–32) | 16 (16–32) | 539648 | 917504 |

Notes on these numbers:

- The monotonic clock advances in coarse steps on this host. The 16 ms
  results of the scalar and worker cases cannot support fine timing ratios.
- The pooled zero-work process baseline had a median of 34.66 ms at O0
  (32.47–38.46) and 34.43 ms at O2 (31.91–45.44). This includes the host
  starting and waiting for the process, argument and output handling, and
  shutdown; it is not the loader cost alone. The baselines per case are in
  the raw CSV.
- The peak working-set counters of the operating system were not available
  after exit and are recorded as null.
- O2 did not improve the managed String/object case in this sample, and it
  made the image larger in all five cases.
- These timings were taken before the allocation-pressure correction below.
  No controlled timing has been made after it.
- There is no speed comparison with VB6 and no pass/fail speed limit.

### An interrupted longer run

A separate warm-up with batch three took 47532 ms for 6000 managed iterations
at O0. The run was stopped on purpose before its repetitions were complete,
so it is not a timing comparison. Its partial logs are in
`%TEMP%/ube generated performance fc7c513d-d1b5-481e-9407-1edb9659300c/`.
The managed workload did not scale in proportion to its size. The next
section records what was found.

## Allocation pressure

### Finding

Allocations that could no longer be reached piled up; the roots did not grow.
With 128, 256 and 512 replacement iterations the program kept 260, 516 and
1028 allocations, with nine roots each time. An explicit collection reduced
every case to four allocations. The runtime kept identities in a linear list
and collected automatically only when an allocation failed.

This is the reason for the scheduling policy described in DESIGN.md. It does
not show that every measured millisecond was spent on looking up identities.

### Runs after the correction

The corrected compiler at `%TEMP%/ube checked publication corrected compiler/UBE.exe`,
SHA-256 `D00694FF12F90ECD2B75928B93827A131F13EF3FD44F14C386F8F18E3797F43D`,
passed:

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/performance/pressure-check.ps1 -CompilerExe <corrected-compiler>
rtk proxy powershell -NoProfile -File runtime/tests/managed-text/fault-check.ps1 -ProgramIR <pressure-IR>
rtk proxy powershell -NoProfile -File runtime/tests/managed-text/fault-check.ps1 -ProgramIR <pressure-IR> -Graph
rtk proxy powershell -NoProfile -File runtime/tests/managed-text/fault-check.ps1 -ProgramIR <pressure-IR> -Rendezvous
rtk proxy powershell -NoProfile -File runtime/tests/managed-text/fault-check.ps1 -ProgramIR <pressure-IR> -Growth
rtk proxy powershell -NoProfile -File runtime/tests/threads/check.ps1
```

`<pressure-IR>` was `o0/Pressure.ll` from an earlier passing pressure run of
the same kind, `ube allocation pressure 6bdc15d3-0abc-41de-aa41-a982c7f7a004`.

| Gate | Result | Evidence |
|---|---|---|
| `pressure-check.ps1` | Twelve O0/O2 cases passed. They check bounded allocations, exact surviving values and roots, `Err` kept, concurrent allocating workers and the explicit-collection controls. | `%TEMP%/ube allocation pressure 87b48578-301d-42d6-9801-e6c7b4c2a88d/` |
| `pressure-check.ps1` on the compiler from before the correction | Refused by the same allocation bound: 1028 allocations after 512 iterations | `ube allocation pressure 3c1db34e-910c-4689-8c69-716cc98410c4` |
| `fault-check.ps1`, four runs | O0/O2 positive and negative controls passed for allocation retry/workspace abort and recovery | `ube managed faults a0a0772c-3cc0-4e9b-a160-7b6770b1d7dc` |
| | The same for the 5000-record graph | `16e68884-8020-4462-b01b-3fb825a81bd9` |
| | The same for joined collection and thread error isolation | `a86c5bc5-2077-4f49-94e2-51df805de232` |
| | The same for metadata growth failure/recovery | `f0b239ee-6fcc-406c-8d39-8341632c7f97` |
| `runtime/tests/threads/check.ps1` | The complete native lifecycle gate passed, after its out-of-date EntryStart/Entry test composition was corrected | `ube native threads f8c14a95-beb5-4e85-9c76-7c6790cc709b` |

These runs establish correct results and a bound on garbage that is kept.
They do not measure time.
