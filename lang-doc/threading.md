# Threads

The language rules for threads are in [`language-spec.md`](language-spec.md),
section 3.2: `CallNew` starts a procedure on a new thread, `SyncLock` lets one
thread at a time run a block, everything else is a library procedure, and a
missing lock must never crash the program.

This document holds the details. Nothing here is built: the earlier runtime
(`runtime/`), library and tests that built most of it were removed on
2026-12-06 and are kept under the Git tag `old-compiler-final`. The new design
of threads is `../project-docs/Target-Design.md` sections 7.10 and 8.2, built
in step S7 of section 11.3.

Words used here: the *worker* is the new thread. The *entry procedure* is the
procedure the worker was started with.

## Starting a thread: `CallNew`

```vb
Dim Worker As LongLong
Worker = CallNew ProcessItems(InputPath, 10)   ' keep the thread number
CallNew Background.Logger(LogPath)             ' or ignore it
CallNew IdleWorker
```

- `CallNew` takes a `Sub` or a `Function`. The name and the arguments are
  written as after `Call`, with the same rules for names, visibility and
  parameters. The parentheses may be left out when there are no arguments.
- `CallNew` can be a statement or part of an expression. Its value is the
  thread number. The value a `Function` returns is thrown away.
- The arguments are worked out once, from left to right, on the thread that
  runs `CallNew`, before the worker starts.
- `ByVal` and `ByRef` mean what they mean in an ordinary call. A `ByVal`
  number, string, array or `Type` value is copied. A `ByVal` object is not
  copied: both threads then refer to the same object. A `ByRef` argument
  refers to the caller's variable, so both threads use the same variable.
- The variable behind a `ByRef` argument, and every temporary value made for
  an argument, stays valid for as long as the worker uses it. This holds also
  when the procedure that ran `CallNew` has already returned.
- If the thread cannot be started, the statement fails and `Err` is recorded
  (`language-spec.md`, section 3.4). No thread and no thread number is left
  behind.

Limits of the earlier compiler only, not rules of the language. Each of these
was refused when the program was built:

- `CallNew` on a `Declare` procedure.
- `CallNew` on a method of an object.
- A field of an object passed `ByRef` to `CallNew`, also when a procedure
  passed its own `ByRef` parameter on to `CallNew` and was called with such a
  field.
- `CallNew` on a procedure that has an `Optional` parameter.
- An `Optional ByRef` parameter handed on to a thread.

The new compiler's rules for `CallNew` arguments are designed in
`../project-docs/Target-Design.md` section 7.10 (built in step S7): a `ByRef`
argument that is itself a `ByRef` parameter, an array element or a field is
refused at build time. This document is corrected to that design in S7
(Target-Design 11.4); the other cases above are decided then.

### Thread numbers

- A thread number is a `LongLong` greater than zero. Zero is never a thread
  number.
- Numbers start at 1 and go up. A number is never used again while the program
  runs, so an old number can never mean a newer thread.
- If the numbers run out, no more threads can be started. `CallNew` then fails
  every time.
- A thread number is not the thread number or handle of the operating system.
  A program must not assume they are equal.

### Limits

- At most 64 workers can be alive at the same time. `CallNew` for one more
  fails with error 7.
- The runtime sets aside what it needs to remember a thread before it starts
  the thread. If that cannot be had, `CallNew` fails. The meaning of a number
  that was already given out never changes.
- On Windows each worker gets 8 MiB of stack address space.
- The limit on active procedure calls is in
  [`error-handling.md`](error-handling.md), "Out of stack space". It holds for
  each thread on its own.

## What threads share

- A thread can use everything its code can name: globals, module variables,
  `Static` variables (not built yet), public fields and shared objects. A local variable of
  another running procedure cannot be named, so it cannot be used.
- Reading or writing one number or one object reference is never half done.
  The thread sees a whole value that some thread wrote.
- When two threads use the same variable without a lock, the order of their
  reads and writes is not defined. `Counter = Counter + 1` can lose a count.
- An array or a `Type` value that two threads write at the same time can end
  up holding some elements or fields from each thread. Every single element or
  field is still a whole value, and every reference in it is valid.
- A missing lock may give a wrong answer. It must never damage memory, use
  freed memory, or crash the program.

Each thread has its own `Err` and its own `On Error` settings.

## `SyncLock`

```vb
SyncLock Service
    Service.Counter = Service.Counter + 1
End SyncLock
```

- The value after `SyncLock` must be an object reference. A number, a string
  or a `Type` value is refused by the compiler.
- The value is worked out once, when the block is entered. Giving the variable
  another object inside the block does not change which object is locked.
- One thread at a time is inside the blocks that lock the same object. Other
  threads wait.
- The thread that holds the lock may enter another block on the same object.
  The lock is free again when that thread has left the outermost block.
- The lock is released on every way out of the block: the end of the block,
  `Exit`, `GoTo`, leaving the procedure, a failed statement that jumps to a
  handler, and `Err.Raise`.
- `SyncLock Nothing` fails with error 91. A block whose opening line fails is
  skipped as a whole (`language-spec.md`, section 3.4). A lock that was not
  taken is not released.
- If releasing the lock fails, the procedure is left and the caller's
  statement fails. The procedure's own handler does not run, and the release
  is not tried again.
- An object is not freed while a thread holds its lock or waits for it.
- Two threads that each wait for a lock the other holds wait forever. The
  runtime does not detect this.
- `SyncLock` has nothing to do with the file statement `Lock`.

## Library procedures

They are in the module `ThreadPrimitives`. A program calls them as
`ThreadPrimitives.Wait(...)` and so on.

| Procedure | What it does |
|---|---|
| `Function CurrentId() As LongLong` | Returns the thread number of the calling thread. |
| `Function IsAlive(ByVal Id As LongLong) As Boolean` | `True` while the thread runs. `False` when it has ended. |
| `Function Wait(ByVal Id As LongLong, ByVal Timeout As LongLong) As Boolean` | Waits for the thread to end. See "Waiting". |
| `Function RequestStop(ByVal Id As LongLong) As Boolean` | Asks the thread to stop. `True` when the thread is running, also when it was asked before. `False` when it has already ended. |
| `Function StopRequested() As Boolean` | `True` when the calling thread has been asked to stop. |
| `Sub Yield()` | Lets another thread run. A program must not depend on which thread runs next. |

Errors:

| Case | Error |
|---|---|
| A thread number that was never given out, in `IsAlive`, `Wait` or `RequestStop` | 5 |
| `Wait` on the calling thread itself | 5 |
| A `Timeout` below -1 | 5 |
| The operating system fails during `Wait` | 57 |
| `CurrentId` cannot get the memory it needs | 7 |

In each of these cases the call fails. It does not return `False`.

### Waiting

- `Timeout` is in milliseconds. `-1` waits without a time limit. `0` checks
  and returns at once.
- `Wait` returns `True` when the worker ended without failing.
- `Wait` returns `False` when the time ran out, or when the waiting thread
  itself was asked to stop. This is not an error and `Err` is not changed. The
  waiting thread tells the two apart with `StopRequested`.
- If the worker failed, `Wait` fails. See "When a worker fails".
- Several threads may wait for the same worker. A worker that has already
  ended gives its answer at once, and gives the same answer every time.
- The runtime keeps the answer of every ended thread until the program ends.
  The thread's stack and local values are released when it ends. Its handle
  of the operating system is closed later: after a `Wait` has seen the end
  and no other waiting thread still uses the handle, or when the program
  ends.

### Stopping

- A thread is never stopped by force. There is no statement that ends another
  thread.
- `RequestStop` only sets a mark on the thread. The mark stays set. Setting it
  does not change `Err` in any thread.
- The worker reads the mark with `StopRequested` and returns in the ordinary
  way. Its local variables and locks are released as on every return.
- A worker ends when its entry procedure returns, also through `Exit Sub` or
  `Exit Function`.

## When a worker fails

A worker *fails* when its entry procedure itself fails, that is, when it
leaves through `Err.Raise`. A statement that fails inside the entry procedure
does not make the worker fail (`language-spec.md`, section 3.4, rule 5).

- The worker ends in the ordinary way. What the compiler manages is released.
  What the program opened must be closed before `Err.Raise`, as in every
  procedure (see [`error-handling.md`](error-handling.md)).
- Nothing happens in any other thread. No handler of another thread runs,
  no other `Err` is changed, and the program does not end.
- The runtime remembers two things about the ended worker: whether it failed,
  and the error number it failed with. They are kept apart:
  - A worker that returns normally has not failed, even if its `Err` still
    holds an old error.
  - A worker that failed has failed, even if the error number is zero.
- A `Wait` on a failed worker fails in the waiting thread. The worker's error
  number is put in the waiting thread's `Err`. The waiting thread's statement
  then follows the ordinary rules.
- Every `Wait` on that worker fails this way, each time as a new error. This
  includes a second `Wait` by the same thread and waits by other threads.
- A `Wait` that returns `True` or `False` does not change `Err`.

## What a thread is sure to see

Besides the order of statements inside one thread:

- Everything `CallNew` did to work out the arguments is done before the worker
  starts.
- Everything a worker did is visible to a thread whose `Wait` on it has
  returned or failed.
- Everything done inside a `SyncLock` block is visible to the next thread that
  enters a block on the same object.

The compiler must keep these orders when it optimizes.

## When the program ends

- A program does not end while a worker is alive. When `Main` returns, the
  program waits for every worker, also for workers whose number was ignored.
- The result of `Main` is fixed before that waiting starts.
- Then no new thread can be started. The runtime releases the global
  variables, frees all memory it manages, and returns the result to the
  operating system.
- If the operating system ends the program by force, or the power fails, no
  clean-up is promised.

A loaded form also keeps a program alive, as in Visual Basic 6. Forms are not
built yet.

## Rules for the runtime

- The runtime holds none of its own locks while it runs program code or waits
  in the operating system.
- A handle of the operating system is closed only when no thread still waits
  on it.
