# Run-time errors: details

The rules for run-time errors are in
[`language-spec.md`](language-spec.md), section 3.4, "Silent errors". That
section says what a failed statement does, what `Err.Raise` does, how a failed
condition is treated, and what `WasError` is. Section 8 of the same document
says that leaving a procedure does not clear `Err`.

This document holds only the details that section 3.4 does not state. Where
both are silent, UBE does what Visual Basic 6 does.

## Whether a call failed does not depend on `Err`

A call that works does not clear `Err`. A call does not count as failed
because an older error is still in `Err`. Whether a call failed is decided by
the call itself, never by what `Err` holds.

## Not built yet

The compiler does not yet have `WasError` or `Resume`, and an `On Error`
statement does not yet clear `Err`. Everything else in this document is built
and tested, unless a section says otherwise.

## Error handlers belong to one call of a procedure

A *handler* is the code at the label named by `On Error GoTo label`.

- Each call of a procedure has its own `On Error` setting. This includes each
  call of a procedure that calls itself.
- Every call starts with no handler. A failed statement then continues with
  the next statement.
- A called procedure does not use the handler of its caller, and it cannot
  change the caller's `On Error` setting.
- When the call ends, its `On Error` setting ends with it.
- `On Error Resume Next` and `On Error GoTo 0` both switch the handler off.
- The `On Error` setting belongs to the call. `Err` belongs to the thread and
  stays after the call ends.

A handler also receives a failed condition and a failed opening line of a
block (section 3.4, "A failed condition"). The jump to the label happens
instead of counting the condition as False or skipping the block.

## `Err.Raise` goes to the nearest active handler

`language-spec.md` section 3.4 rule 4 (the owner, 2026-12-05):

- If the raising procedure has an `On Error GoTo` handler switched on and not
  running, that handler receives the error, as in VB6.
- If an `On Error Resume Next` written in the procedure is in effect, the
  error is recorded and the next statement runs, as in VB6. The silent default
  does not count.
- Otherwise the procedure is left at once. The failure belongs to the caller:
  the caller's statement fails, and the caller's handler runs if it has one.

The `Error` statement behaves the same. Not built yet: the compiler today
always leaves the procedure, also when it has a handler switched on.

When the procedure is left, a value given to the function name before
`Err.Raise` is not returned.

```vb
Function Half(ByVal Value As Long) As Long
    Half = Value \ 2
    If Value < 0 Then Err.Raise 5   ' The caller gets no value.
End Function
```

## A failure while a handler is running

When a statement fails while a handler is already running:

- The handler is not entered again.
- The failed statement is abandoned, and the handler continues with its next
  statement. A failed condition counts as False, and a block whose opening
  line fails is skipped, as section 3.4 says.
- The failure is not passed on to the caller, and no message is shown.
- The new error replaces the old one in `Err`.

`Err.Raise` inside a running handler leaves the procedure at once: a running
handler is not active. This is how a handler passes an error on after
cleaning up.

Not built yet: when `Resume` exists, a failure inside the handler must not
change the place where `Resume` continues.

## Clean up before `Err.Raise`

When `Err.Raise` leaves the procedure (no active handler), statements after it
do not run.

- Before such an `Err.Raise`, the procedure must itself release what it opened
  and still holds: files, sockets, operating-system handles, registrations and
  the like. Neither `Err.Raise` nor the caller does this for it.
- What the compiler manages is still released when the procedure is left:
  local variables, temporary values, and every `SyncLock` block the procedure
  is inside. See [`managed-memory.md`](managed-memory.md) and
  [`threading.md`](threading.md).
- Freeing a variable that refers to an object does not close a file or handle
  that the program opened.
- UBE has no `Finally` block and no automatic clean-up procedure.
- An error during clean-up follows the ordinary rules, and it replaces the
  earlier error in `Err`. A procedure that wants to raise the earlier error
  must save its number before it cleans up.

## Errors found when the program is built

As in VB6, an operation on values known when the program is built is refused
at build time only in a `Const` declaration, an `Optional` default or an `Enum`
value: a value that does not fit its type, a division by zero, `0 ^ -1`. In any
other statement the program is built, and the operation fails when it runs,
with VB6's error number, under the rules of `language-spec.md` section 3.4.
VB6's behaviour is measured in `../compiler/vb6-measurements/EXPRESSIONS.md`.

Not built yet: the compiler today also refuses such statements at build time
(0/11/10, 0/11/25; `compiler/Roadmap.md`).

## Out of stack space

As in VB6, only the size of the stack limits how deep calls may go. When a
call would not fit on the stack, it is not made: it fails with error 28 ("Out
of stack space"), the called procedure does not run, and the caller's statement
follows the ordinary rules. The program goes on. The same holds for `GoSub`.

Not built yet: the compiler today allows at most 256 active calls per thread
and 126 `GoSub` levels, and gives error 28 beyond that, whatever the stack
holds. The plan to detect the real end of the stack is in
`../compiler/vb6-measurements/RUNTIME-ERRORS-FILES.md`.

## When the program cannot continue safely

A run-time error never shows a message and never stops the program
(section 3.4, rule 1). A missing handler does not change this.

A different case is a failure after which the program cannot safely continue
and cannot safely report an error. An example is that the memory needed to
report an error cannot be obtained. The rule for this case:

- The program must not continue with damaged data.
- The program ends in a controlled way. It writes a short diagnostic if it
  can, shows no window, and does only the clean-up that is safe.

Not built yet: no code for this case was found in the runtime source, and no
test checks it.

## Threads

`Err` and the `On Error` setting of one thread are not seen by any other
thread. What happens when the procedure that a thread started with fails is in
[`threading.md`](threading.md), "When a worker fails".

## How the compiler does it

The compiler does not use native exceptions or stack unwinding. Every
operation that can fail gives back a hidden mark that says whether it worked.
The generated code tests the mark and branches. The mark is not a value a
program can see (section 3.4).

The tests are `compiler/tests/if-errors`, `compiler/tests/loop-control` and
`compiler/tests/object-monitors`. The source cases in
`bootstrap/tests/failure-flow` are run by `bootstrap/tests/native-compilation`.
