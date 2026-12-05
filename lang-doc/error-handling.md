# UBE failure and continuation contract

> **Replaced on 2026-11-30.** The language is defined by [UBE-language.md](UBE-language.md).
> This file was written earlier and was found unreliable in the
> [specification audit](../project-docs/Specification-Audit.md). The error model is now stated in `UBE-language.md` section 3.4 in the owner's words. This file agrees with it in outline; its details are not authoritative.
> It is kept until what is still useful in it has been moved elsewhere.

**Status:** owner-approved core behavior, 2026-11-10, with the If correction of
2026-11-28. If/ElseIf default continuation is qualified at O0/O2 through both
compiler paths; explicit Resume syntax remains outside the implemented subset.

This contract supersedes earlier descriptions of recoverable language failure
as a usable neutral result inside an expression. Unresolved boundary details
remain tracked in `../project-docs/Error-Handling.md`; they must not be inferred
from VB6 host behavior.

## Failure is separate from the value

A procedure call either completes successfully with its declared result, or it
fails. A failed call gives no value at all: there is no fail code, fail constant
or other special result, and the caller does not receive zero, False, an empty
string or Nothing in its place. Subs can fail too. Compiler-generated control
flow must check whether the call failed before it uses a result.

Err records the error information for the current thread. A successful call
does not clear it and does not become a failed call because an older error
remains. A new error replaces the complete record. Err.Clear and valid Resume
statements clear it; procedure return and changing handler mode do not.

## Explicit raise terminates the raising procedure

Err.Raise records the error, immediately exits the procedure containing that
call, and returns nothing to its caller; the caller's statement that made the
call fails. Code following Err.Raise in that procedure does not execute. It does not enter that procedure's own handler instead of
returning; handling the failed call belongs to the caller.

For example, using a parameter name that is not a reserved word:

```vb
Function Foo(ByVal Value As Long) As Long
    Err.Raise 5
    Foo = Value    ' Never runs.
End Function
```

An earlier assignment to the Function result does not turn this failure into a
successful return. Err.Raise remains a legal operation in a reusable procedure;
its presence alone does not make every declaration of an error path invalid.

## The caller handles the failed statement

The default is the continuation behavior of On Error Resume Next. When a call
fails, the caller abandons the rest of the statement containing the failed call
and continues with the next statement. Remaining operands and calls in that
statement are not evaluated; an assignment whose value has not been obtained
does not commit. The caller itself does not fail merely because one of
its statements failed. To report failure to its own caller, it raises an error.

An enabled On Error GoTo handler in the caller receives control instead of
default continuation. Explicit On Error Resume Next selects the default
statement-skipping behavior. On Error GoTo 0 disables the label handler and
restores default continuation. These operations do not clear Err.

For a call whose failure depends on runtime input:

```vb
Count = 25
Count = ReadCount(InputText) + 10
Report Count
```

If ReadCount fails and no label handler is enabled, Count remains 25, the
addition is not performed, and the Report call executes. No neutral zero is substituted
to make Count become 10. The new error remains available through Err.

Recoverable language-operation failures, including checked conversion and
arithmetic failures, likewise abandon the containing statement according to
its error mode. Neutral initialization of storage is still permitted; it is
not a successful failure-result value. A failed declaration initializer leaves
the already established variable at its neutral initial value.

Side effects completed before failure remain completed. Statement skipping is
not a transaction and does not imply rollback of earlier calls or ByRef writes.
Each operation retains any specific preservation guarantee in its own contract,
such as preserving an existing array when replacement allocation fails.

## Failure in an If or Do condition

These rules follow `UBE-language.md` section 3.4. A runtime error while
evaluating an `If`/`ElseIf` condition records the error in Err, and that
condition counts as False under default continuation. Remaining operands in
that condition are not evaluated.
Execution proceeds to the next ElseIf, or to Else if no condition is True;
without another branch it continues after End If. This applies to block and
single-line If. The failed call inside the condition still gives no value; it
is the condition as a whole that counts as False. Completed effects remain
completed.

A loop whose `While` or `Until` condition fails ends. This applies to the
pre-test and post-test forms of `Do`/`Loop`. Default execution continues after
Loop.

An enabled label handler still receives control. `Resume Next` selects the
continuation after the complete construct; `Resume` retries the failed
condition. Retrying a failed post-test condition does not repeat the body first.
When a handler is already running, a failed If/ElseIf condition uses the False
branching rule and a failed loop condition skips the loop, without reentering
the handler or replacing its saved resume location.

A failed ordinary statement within a loop body still skips only that statement.
The following header rule extends this behavior to the loop dependencies and
structured locking. Select Case remains a separate decision.

## Other loop and lock headers

On 2026-11-27 the owner delegated the remaining implementation choices for the
Exit Loop dependencies, requiring preservation of established definitions.
The selected rule follows the existing Do behavior and `UBE-language.md`
section 3.4: a failure while evaluating a While condition ends that loop, and
a failure while evaluating a For initial value/bound/step, a For Each
enumeration source, or a SyncLock target/acquisition skips that construct as a
whole under default continuation. Remaining header operands and the body
are not evaluated. Completed effects remain completed; no value is
substituted for the failed one. An enabled handler receives control under the existing handler
rules. A lock that was not acquired must not be released.

This is the semantic contract for implementation and tests, not evidence that
these constructs have been implemented or qualified. Select Case and detailed
Resume targets beyond the already approved If/Do cases remain open.

## Failure while a handler is running

Owner decision: a call that fails while an error handler is already
executing must not recursively enter that handler. Abandon the failed statement
and continue with the next statement inside the handler, without automatic
propagation out of the procedure or an error dialog. Silence does not suppress
Err: the new error replaces the earlier record under the ordinary rules.

This concerns a failure received from an operation or called procedure. An
explicit Err.Raise executed by the handler itself retains the separately
approved immediate-exit behavior. The saved resume location must not be
overwritten merely by a failed call skipped during handler execution.

## Cleanup before raising belongs to the procedure

Before Err.Raise, the procedure must explicitly release user-owned resources
that it needs to release: files, sockets, native handles, manually acquired
locks, registrations and similar resources. Neither Err.Raise nor the caller
automatically runs that procedure's application cleanup. Cleanup statements
placed after Err.Raise are unreachable and cannot fulfill this responsibility.

This does not remove compiler-owned lifetime obligations. Exiting a procedure
must still retire its stack frame, managed roots and temporaries safely, and
honor existing structured SyncLock exit rules. Releasing a managed reference
does not imply closing a user-owned file or native resource. No new automatic
resource tracking, Finally mechanism or user cleanup callback is introduced.

An error during explicit cleanup is subject to the same error rules. Whether
and how the procedure preserves an earlier error while attempting cleanup is
its responsibility; it must not depend on a stale Err value as a fresh status.

## Compile-time and fatal failures

Provably invalid operations receive compile-time diagnostics rather than being
deferred to runtime. Runtime examples must use genuinely runtime-dependent
input. Exact interprocedural diagnostic analysis limits remain to be specified;
this rule does not require solving arbitrary program behavior at compile time.

Recoverable failures never automatically display a dialog or terminate a
process merely because a handler is absent. When safe continuation or safe
error reporting is impossible, the existing controlled fatal-failure contract
applies; continuing with corrupt state is forbidden.

## Scope of this decision

This settles Err.Raise, how a call fails, default statement continuation,
caller label handling, assignment preservation and cleanup responsibility.
Full Err member signatures, explicit Error statement equivalence,
explicit Resume targets other than If and Do,
Try-style record-only APIs and remaining cross-thread/foreign lifecycle boundaries still
require the detailed decisions listed in the project review. They must not
silently weaken the approved behavior above.

Worker-entry completion was approved separately on 2026-11-13: when the entry
procedure itself fails, the worker ends through ordinary cleanup. A ThreadWait
that observes that completion fails in the waiter's own thread and
records the captured error number there. Normal return with stale Err remains
successful. Repeated waits and multiple waiters receive the same outcome, each
with a fresh failure when applicable; timeout/cancellation remains a successful
`False`. See `threading.md`. Event/UI, foreign callback and module-lifecycle
failure delivery remain separate open boundaries.

No grammar change is required: Err.Raise uses the existing member-call syntax.
A failed call adds no keyword, constant or other source token to the language.
