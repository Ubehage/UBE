# Error handling: what every part of the project must do

This file holds the project-wide obligations and test cases for error
handling. It does not define the language.

| Subject | Where it is defined |
|---|---|
| The rules for run-time errors (silent errors, `Err`, `WasError`, failed conditions) | [`../lang-doc/language-spec.md`](../lang-doc/language-spec.md) section 3.4 |
| Open points of those rules (members of `Err`, where `Resume` continues, the `Error` statement) | `../lang-doc/language-spec.md` section 8 |
| Details beyond section 3.4 | [`../lang-doc/error-handling.md`](../lang-doc/error-handling.md) |
| Errors and threads | [`../lang-doc/threading.md`](../lang-doc/threading.md) |
| Errors at a call from or to foreign code | [`../lang-doc/foreign-abi.md`](../lang-doc/foreign-abi.md) |
| Allocation failure and the collector | [`../lang-doc/managed-memory.md`](../lang-doc/managed-memory.md) |
| The first compiler gate for error flow | [`../compiler/ACCEPTANCE.md`](../compiler/ACCEPTANCE.md), section "Failure-flow gate" |

## Four outcomes of an operation

Code in the compiler, the runtime and the library must keep these four apart.

| Outcome | Meaning | What to do |
|---|---|---|
| Success | The operation gave its defined result. Zero and `False` can be ordinary results. | Leave `Err` as it was. |
| Normal "no" | A time-out, a stop request, the end of an enumeration, or a documented "no match". | Return the documented answer. Do not treat zero as an error. |
| Recoverable failure | The operation cannot do its job, but the program can safely go on. | Record a new error in `Err`. The statement fails as section 3.4 says. |
| Fatal failure | The program cannot safely go on, or cannot safely report the error. | Give a bounded diagnostic where possible, do the least cleanup that is safe, and end the affected process in a controlled way. No dialog. |

**"This operation failed" and "`Err` holds an error" are two different facts.**
`Err` keeps the last error until something clears it. Never implement "the
call failed" as `Err.Number <> 0` after the call. An earlier error can remain
after many successes. Two failures in a row can have the same number. User code
can clear `Err` while it handles a failure. Comparing numbers, or comparing
`Err` before and after, does not replace a fresh result from the operation
itself.

This holds for generated code, UBECore, wrappers around foreign calls, program
start-up, finalizers, the completion of a thread, and the compiler tools. It
does not need a new public result type or a change to how UBE calls are
written.

Some bootstrap primitives return a `Boolean` and only record the error:
`Array.TryResize`, `Array.TryCopy`, `Memory.CopyBytes` and `Error.Set`. Their
`False` is a usable result. It is not a failed call, and `Error.Set` is not
`Err.Raise`. See `../bootstrap/COUNTED-BUFFERS.md`,
`../bootstrap/DYNAMIC-STORAGE.md` and `../bootstrap/SEMANTICS.md`.

## Obligations by component

| Component | Required behaviour that can be observed |
|---|---|
| Compiler front end | Bounded diagnostics for malformed source. No crash. After a failed compilation, no executable is presented as built. |
| Build driver | Check the fresh completion status of every child process. Keep the earlier valid outputs until the replacement succeeds. Name the tool that failed and give a diagnostic the user can act on. |
| LLVM lowering | Check overflow, division, index and storage conditions before the unsafe instruction. Keep the order of evaluation and the order of errors at every optimization level. Never write through an invented address when a storage location is invalid. |
| UBECore | Document for each operation: its result, its error number, what it leaves changed, its allocation, and which thread owns what. No hidden dialog and no ending of the process for a recoverable failure. |
| Target adapters | Validate handles and spans. Turn a failure of the operating system into a defined UBE result. Read the status of the operating system before a later call overwrites it. |
| Foreign ABI | Defined rules for status and for publishing outputs. A stale or invalid handle fails safely. A wrapper uses the fresh result of the call, not an old `Err`. No language control transfer goes through foreign frames. |
| IDE | Show errors the user can act on without losing edits. Keep the compiler, the debugger and the debugged program in separate processes. A failed save keeps the earlier file and the recovery data. |
| Bootstrap | Model the UBE rules explicitly. `On Error` and integer behaviour of the VB6 host are not UBE rules. |
| Tests and release | Assert the result, `Err`, the path that execution took, and what changed. That the process survived is not enough. |

Files and other outside resources that user code opened must be closed by user
code. A procedure does this before it calls `Err.Raise`, because no code of
that procedure runs afterwards. Memory, and the temporaries that the compiler
owns, are released by the compiler's own rules.

## The `Err` record: requirements for the implementation

The members of `Err` follow VB6 unless the owner says otherwise
(`../lang-doc/language-spec.md` section 8). These requirements were proposed for
the implementation and are not yet checked by a gate:

- Error codes are stable numbers. A description never controls program logic.
- The source position and the identity of the operation stay available without
  full debug information and without unbounded string allocation.
- The first report of an error can record at least a code using thread state
  that was allocated beforehand.
- A new record never keeps an unrelated old description or source.
- Formatting an error must not replace the error that is being described.
- A compiler diagnostic and the `Err` of a generated program are different
  things. An error in the compiler's input is a build diagnostic. It is never a
  successful compilation with a hidden `Err` value.

Error numbers are VB6's. The numbers UBECore uses are named in
`../std-lib/src/portable/ErrorNumbers.bas`. Among them are 5 for an invalid
argument, 7 when allocation still fails after a collection and one retry, and
9 for an invalid array span. Error 28 is not named in that file. It comes from
the compiler's limit on the depth of calls; see
`../lang-doc/error-handling.md`, section "Out of stack space". Do not invent a
number for a new case without a decision.

## Acceptance cases

A test of error handling must cover these cases. The run-time cases use input
that is only known when the program runs, so that the compiler cannot work the
result out beforehand. Each case runs with optimization off and on, and through
both the executable and the library entry path where that applies.

| Case | What to assert |
|---|---|
| A constant that is known to be bad | A compile diagnostic. Nothing is left to run time. |
| A bad conversion at run time | The call fails: the exact new `Err`; the statement is skipped or the handler is entered; no usable result and no unfinished assignment. |
| A successful zero or `False` | The correct value; no new failure; the earlier `Err` is kept. |
| Two identical failures | Two separate events in the control flow, although `Err.Number` is the same. |
| A successful call while `Err` holds an old error | No handler runs; start-up does not fail; no error status goes to foreign code. |
| A failure in the middle of a right-hand side | The exact trace of evaluation, the value of the destination, and which calls were not made. |
| A failure in an argument | The exact trace in source order, and that the called procedure does not run. |
| An invalid receiver or index | No invalid access, and nothing unrelated is changed. |
| Every handler mode | The exact branch target, the statements that ran, and whether `Err` is kept or cleared. |
| Nested calls, and a failure inside a running handler | The caller's statement is skipped, or its enabled handler is entered; the handler is not entered again when a statement fails inside it. |
| Retry | Side effects that are repeated are visible. Nothing is undone. |
| A failed resize or copy | The destination is unchanged where that is promised. No partial allocation leaks. |
| Allocation failure and stack exhaustion | Bounded reporting; the number of collection retries; whether the called procedure was entered; cleanup. |
| A stop request or a time-out | The normal answer. `Err` is unchanged unless a separate failure happened. |
| Worker threads and calls sent to the UI thread | Each thread keeps its own `Err`; the error reaches the right caller. |
| A callback from foreign code | A stable status; outputs untouched on failure where that is promised; no unwinding through foreign frames. |
| Start-up and finalization | The right work is admitted, and cleanup runs in the right order, whatever old error `Err` holds. |
| A failure of the compiler or the IDE | The diagnostic, the process exit, the preserved output or document, and the recovery data. |

These are cases to test. They are not results. The expected values for a case
are fixed when the rule it tests is decided.

## Not decided

- What happens to an error at these boundaries: an event handler, a raw native
  callback, a call sent to the UI thread, and the start-up and finalization of
  a module.
- Whether a `Try`-style library procedure gives `False` as a normal "no" or as
  a failed call. Each such procedure must document this. The name `Try`
  decides nothing.
