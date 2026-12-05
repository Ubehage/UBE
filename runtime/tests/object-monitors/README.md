# Object monitors in the runtime

An object monitor is the lock that belongs to one object. `SyncLock`
(`lang-doc/language-spec.md`, section 3.2) uses it. This gate tests the monitor
in the runtime directly, without source code.

## How to run

From the repository root:

```powershell
rtk proxy powershell -NoProfile -File runtime/tests/object-monitors/check.ps1
```

| Parameter | Meaning |
|---|---|
| `-ProgramIR <program.ll>` | LLVM text of a program that contains the real UBE collector, as the compiler emitted it. See "With `-ProgramIR`" below. |

The gate compiles the production runtime, with a real allocation of a managed
object (kind 3), unoptimized (O0) and optimized (O2). It runs the program
three times for each optimization level. Each run must exit with 42 and write
nothing to stderr. A process may take 30 seconds at most. Retries by workers
and the checks that threads have finished are bounded too. The gate keeps
stdout, stderr and the LLVM inputs in a new temporary evidence folder and
prints its path.

## What it checks

Acquiring and releasing:

- Acquiring the monitor of `Nothing` gives a controlled error.
- Creating an object that is too large is refused, and the output is not
  changed.
- The same thread can acquire a monitor again while it holds it.
- The monitor stays held after the inner release.
- Memory written before a release is visible after the next acquire.
- Each thread keeps the `Err` it had on entry, also on the path that waits for
  a busy monitor.

Collection while a monitor is held:

- In a snapshot of stopped threads, the object is a root for the owner and for
  the waiting worker.
- The collector can bring the threads to a stop while they compete for the
  monitor.

Release at the end of a block:

- A target that was not acquired does not lower the depth of an existing
  monitor.
- A failed release keeps both cleanup slots and its error.
- A successful release clears the slots and does not change `Err`.

Asking for the class of an object while the program runs:

- The exact class identifier is required.
- `Nothing` and zero are handled with success.
- A real managed value of the wrong kind is refused in a controlled way, and
  the failed call leaves zero in its result.
- `Err` is kept on success.

Negative control: in a temporary copy of the runtime, the decrement of the
depth is replaced by setting the depth to zero. The same test program must
then return assertion failure 1. This shows that the test detects a release
that comes too early when a monitor was acquired twice.

`Sleep(1)` is used only to give other threads time to run. The test does not
depend on it for correctness or as a measure of time. A worker reports its
progress through atomic flags and the result of the native thread wait.

## Without `-ProgramIR`

The automatic collector callback does no collection, on purpose. This mode
checks the real begin, snapshot, root-enumeration and end steps, the stopping
of threads, and the precise publication of roots.

## With `-ProgramIR`

This mode runs a complete collection. The test replaces only the native
runtime of the given program with the current one in the repository. It enters
through project initialization, which installs the ordinary UBE collector.

The test adds a managed text field, with a precise description, to the object.
It asserts:

- The object and the text both survive a collection while the monitor is held
  and a worker waits.
- After the worker has finished and the last root of the object is removed, a
  complete collection removes both.
- The native callback that cleans up the payload runs exactly once. The
  callback allocates nothing. It stands for the cleanup that the compiler
  generates for an object. It is not `Class_Terminate`.

## What this gate does not cover

Tests of classes and `SyncLock` in source code are still needed for: how the
compiler evaluates the target, the flags that record an acquired monitor, every
way out of the block, locks of surrounding blocks that stay held, and the root
metadata that the compiler generates.

This gate does not show support for `Class_Initialize` and `Class_Terminate`,
for forms and controls, or for `Unload`.
