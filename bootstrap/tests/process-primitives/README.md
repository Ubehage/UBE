# process-primitives gate: starting, waiting for and ending a child process

Run from the repository root with a freshly built bootstrap:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File bootstrap/tests/process-primitives/check.ps1 -BootstrapExe <UBE-Bootstrap.exe>
```

The implementation is `bootstrap/src/NativeProcessRuntime.bas`. Deadlines,
cancellation, watching the size of a log and compiler diagnostics are the
work of the UBE code that calls these primitives. Watching the size of a log
finds an overflow after it happened; it is not a hard limit on what is
written to disk.

## The primitives

`TryStart`

- The application path and the directory path must be given, must not be
  empty and have at most 4096 UTF-8 bytes each.
- The command is strict UTF-8 of at most 131072 bytes and at most 32766
  UTF-16 units before its terminator. An embedded NUL is invalid.
- The attribute list uses a buffer of 4096 bytes. A larger requirement of the
  operating system is refused.
- The inputs are arrays the caller owns. The native command buffer is a
  private, writable copy.
- Only two handles are in the explicit handle list of the process: the
  private inheritable NUL input and a duplicate of the log handle. The log
  owner of the caller stays independent.
- The process token must be zero on entry. Invalid input or an allocation
  failure leaves it zero. A failure of operating-system setup can return a
  token that is not zero and owns the partial setup. That token must be
  terminated, drained and closed.
- The process is assigned to a kill-on-close job while its first thread is
  suspended, before it can run. If the assignment fails, the suspended
  process is kept so that it can be terminated explicitly.

`TryWait`

- Accepts 0 to 5000 milliseconds.
- State 0 means not finished; `ExitCode` is unchanged.
- State 1 requires both that the root process has exited and that the job is
  empty. It stores the bits of the signed 32-bit exit code.
- The job accounting can lag behind the exit of the root process, so callers
  poll under their own deadline.
- A failed wait leaves both outputs unchanged.
- A successful call leaves an older `Err` unchanged and clears the `Failure`
  output.

`TryTerminate` asks for termination and keeps ownership.

`TryClose`

- Observes on its own whether the process has finished, and refuses an owner
  that is still running.
- Closes every handle that can be released and keeps each handle whose close
  failed, for another try. Only a complete release clears the token.
- An owner whose start failed before a root process existed counts as
  finished for clean-up.

File operations reject process owners, and process operations reject file
owners.

## What the gate checks

The gate emits an ordinary UBE probe and builds the same LLVM IR at O0 and
O2. Each executable checks 124 assertions.

- Native child programs, compiled separately, check the exact UTF-16 command
  line and working directory, NUL standard input, the exit code of the root
  process and the exact combined bytes of standard output and standard error.
  No command shell interprets arguments.
- A child that starts a lasting process of its own proves that the exit of
  the root process alone is not completion: terminating the tree must empty
  the job before the release succeeds.
- Target wrappers inject failures into job creation and configuration,
  opening the input, duplicating the log, both attribute-list initialization
  calls, building the handle list, process creation, job assignment, thread
  resume, wait, reading the exit code, job accounting, both termination paths
  and each of five native close positions.
- Counters observe the real successful acquisitions and releases. They
  require zero remaining native handles and attribute lists after every
  recovery.
- An allocation observer refuses both allocation attempts, checks recovery,
  and requires zero live allocations after the context is disposed.
- Other assertions cover tokens of the wrong resource kind, overlapping wait
  outputs, an unchanged earlier `Err`, invalid bounds, a missing application,
  refusal to close a running process and clean-up after a failed start.

No run of this gate is recorded in this file.
