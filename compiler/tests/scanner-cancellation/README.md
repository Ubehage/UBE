# Stopping the scanner, the parser and file reads

These gates check that the front end of the compiler stops in a controlled way
when its thread is asked to stop. The front end is the code that reads source
files, splits them into tokens (the scanner) and builds the syntax tree (the
parser).

Two terms are used below:

- A **checkpoint** is a place in a loop where the code looks at the stop signal
  of its thread.
- A **negative control** is a run in which the tested behaviour is broken on
  purpose. The gate must then fail. This shows that the gate can detect the
  fault.

## How to run

```powershell
./compiler/tests/scanner-cancellation/check.ps1 -CompilerExe <UBE.exe>
./compiler/tests/scanner-cancellation/inner-check.ps1 -CompilerExe <UBE.exe>
./compiler/tests/scanner-cancellation/inner-check.ps1 -CompilerExe <UBE.exe> -NegativeControl
./compiler/tests/scanner-cancellation/conditional-check.ps1 -CompilerExe <UBE.exe>
./compiler/tests/scanner-cancellation/conditional-check.ps1 -CompilerExe <UBE.exe> -NegativeControl
./compiler/tests/scanner-cancellation/read-check.ps1 -CompilerExe <UBE.exe>
```

Every script also takes `-Clang <path>`; the default is
`C:\Program Files\LLVM\bin\clang.exe`.

Every gate builds and runs its programs unoptimized (O0) and optimized (O2).
Each child process has a time limit. The evidence is written to a new folder
under TEMP. A gate passes when the exit status is the expected one, the output
streams are empty and the state assertions hold. The expected states are
written in the test, separately from the code under test.

## What each script checks

### `check.ps1`

- A stop request that is already present when scanning starts.
- The source location that is reported.
- No token count is published after the stop.
- Scanning works normally on a thread that was not asked to stop.
- Malformed UTF-8 is rejected.

### `inner-check.ps1`

The script copies the real scanner and parser into a separate test project. In
the copy it adds a notification just before each existing checkpoint call
inside 17 named functions: 10 in `SourceScanner.bas` and 7 in
`SourceParser.bas`. Checkpoint calls in other functions get no notification.
The notification exists only in the test. The production code gets no test hook
and no artificial stop result.

There are 17 cases. Each case sends the real stop signal of the thread on the
seventeenth visit to one chosen loop. The cases cover: quoted text, numeric
text, comments, whitespace on continued lines, assembly delimiters and bodies,
logical lines, range traversal, selection validation, token scanning, parser
token validation, skipped lines, assignment lookahead, expressions, bodies,
modules and node creation.

Each case requires:

- The stop is seen within 256 further visits.
- The report is code 104, reason 0.
- Output that was produced before the stop is kept, and so is `Err`.
- A thread that was not asked to stop is not affected.
- A diagnostic that was reported earlier stays unchanged.

With `-NegativeControl` the copied checkpoint does not look at the stop signal.
The gate must then fail with exit 102 exactly.

### `conditional-check.ps1`

The script uses the same schedule of real stop requests on the code for
conditional compilation: whitespace around directive words, the spelling of
constant declarations, traversal of selected lines, name lookup, input
validation and expression evaluation.

It requires code 104, reason 0, unchanged selection and value outputs, and that
the `Err` of each thread is kept.

With `-NegativeControl` the copied checkpoint does not look at the stop signal.
The traversal then reaches a scanner checkpoint in the end, but before that it
fails the test's limit on the amount of work. The gate must fail with exit 103
exactly.

### `read-check.ps1`

The script links the real `FileBytes` algorithm with a test file adapter that
always behaves the same way. The adapter asks for a stop after one successful
transfer of 64 KiB. The gate requires:

- The cancellable procedure leaves its destination unchanged and keeps
  ownership of the file.
- The older procedure, which cannot be cancelled, completes although the stop
  flag stays set.
- A read failure that happens at the same time is reported as an I/O failure.
  It is not relabelled as a cancellation.
- A close that fails keeps its owner and its first error. A later close
  releases the file.

This checks that the code cooperates between transfers and cleans up. It does
not check that a read blocked inside the operating system is interrupted.

## What these gates do not cover

- The bound of 256 visits counts checkpoints in the algorithm. It is not a
  limit in time. Allocator operations, primitive array copies and blocked
  operating-system operations can take longer.
- That conditional selection and expressions give the right results is checked
  by the conditional-compilation gates (`../conditional-compilation/`).
- Cancellation through binding, layout, planning and the final publication of
  a request is not covered here. It needs the compiler acceptance gates for
  those parts. These scanner and read fixtures alone do not show it.

## Record

All six commands above passed with the compiler of SHA256
`610D4C6DF1430CEB7504867CEE274CC4986373086F343A1F8081AD686E148E15`
(`ube library suffix combined compiler revised 20261128/UBE.exe` under TEMP).

| Command | Evidence folder under TEMP |
|---|---|
| `check.ps1` | `ube scanner cancellation a72e7252-4b84-4e81-bc1f-ceb8109c04c5` |
| `inner-check.ps1` | `ube inner cancellation f9b31172-0fda-4d80-854d-9c6d59286c29` |
| `inner-check.ps1 -NegativeControl` | `ube inner cancellation 1e701f99-1ff1-4428-9ac7-4058af2a328c` |
| `conditional-check.ps1` | `ube conditional cancellation df6e85ad-9295-4283-9daf-8568ba09a4be` |
| `conditional-check.ps1 -NegativeControl` | `ube conditional cancellation c30aae87-fd2e-4da9-9463-b4556152438e` |
| `read-check.ps1` | `ube read cancellation ef3db84f-c7e6-41c2-a66d-02c2cbd5a95b` |
