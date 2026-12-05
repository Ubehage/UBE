# Managed memory

The language rule is in [`language-spec.md`](language-spec.md), section 7:
strings, arrays and objects are freed automatically, an object's
`Class_Terminate` runs as soon as nothing refers to the object, and objects
that only refer to each other are cleaned up too.

This document holds the rules the runtime follows to do that. How the runtime
is built is described in `../runtime/managed-memory.md`. The tests are
`runtime/tests/managed-text`, `runtime/tests/object-monitors` and
`compiler/tests/class-members`.

Words used here:

- *Managed value*: a value whose memory the runtime frees for the program.
- *Collector*: the part of the runtime that finds managed values that nothing
  can reach any more, and frees them.
- *Root*: a place where the collector starts looking. A managed value is kept
  while it can be reached from a root.

## Not built yet

- **Freeing an object as soon as nothing refers to it.** Today an object that
  nothing refers to is freed the next time the collector runs.
- **`Class_Terminate`.** The compiler refuses a class that has it.

Both are one item in `../compiler/Roadmap.md` ("VB6 object lifetime"). The
rest of this document is built, unless a line says otherwise.

## Managed values

Managed values are strings, arrays that hold managed values, objects, and
managed values held in a `Variant`.

- The compiler writes down exactly where each managed value has references to
  other managed values. The collector uses only that. It never treats a number
  as a reference because the number looks like one.
- A program never sees the memory address of a managed value. Inside the
  runtime a managed value has a number. Zero means "no value". A number is
  never used again while the program runs.
- Numbers, handles of the operating system and memory the program got from the
  operating system are not managed and are not roots.
- The collector and its support are part of the program. There is no separate
  runtime to install. A program that needs no managed memory does not carry
  the collector.

## Roots

- Global variables and module variables.
- `Static` variables of procedures in standard modules. Not built yet: the
  compiler does not have `Static`.
- On every thread: the local variables, parameters, function results and
  temporary values that are in use and hold managed values.
- The arguments kept for a thread started with `CallNew`.
- An object whose `SyncLock` a thread holds or waits for.

A reference from one managed value to another is not a root. So values that
only refer to each other are freed when no root reaches them.

## What the program must close itself

Files, sockets, handles of the operating system, database connections and
other things the program opened are not managed. The program must close them
itself, also when an error happens and when a thread is asked to stop. When
the program ends, the operating system closes what is left. A program should
not rely on that.

## When the collector runs

- The collector runs by itself when memory is needed, and when the program
  ends.
- `CollectGarbage()` asks for a complete run and waits for it. It returns a
  `Boolean`: `True` when memory was freed, `False` when nothing was freed.
- While the collector looks for values, every other thread is stopped at a
  *safe point*. A safe point is a place where the thread has told the runtime
  where all its roots are.
- The compiler puts safe points where memory is asked for, at calls, and where
  a loop goes round. A thread that waits in the runtime or in the operating
  system has told its roots before it waits, and counts as stopped.
- A thread that is inside a procedure of an external library (`Declare`) must
  count as stopped too, and the managed values passed to that procedure must
  be kept. Not checked: no test runs the collector during such a call.
- A thread never stops at a safe point while it holds a lock of the runtime.
- The collector finds values with a work list, not with calls inside calls. A
  long chain or a ring of values cannot use up the stack.
- A different way of collecting may replace this one only if a program cannot
  see the difference.

## Storing a reference

- Every time a reference to a managed value is stored in a global variable, a
  field, an array element or another place outside the current procedure, the
  store goes through one runtime operation made for it (the *write barrier*).
- Copying a whole array or `Type` value that holds references uses the
  matching operation for a range of values.
- A new value stays private until it is complete. A value that is only half
  built is never visible to the program or to another thread.
- The compiler checks the facts it uses for these operations and refuses to
  build code where they do not agree.

## When memory runs out

- When memory cannot be had, the runtime runs the collector and tries once
  more.
- If that fails too, the operation fails with error 7 ("Out of memory"). The
  statement follows the ordinary rules (`language-spec.md`, section 3.4): no
  value is given, and the variable being assigned keeps its old value.
- A value that was only partly built is thrown away, and what it held is
  released.
- A collector run that was started only to find memory does not change `Err`
  when the second try works.
- If the collector cannot get the work memory it needs, it frees nothing in
  that run. It clears its marks and leaves all values as they were, so a later
  run can try again. `CollectGarbage()` then records the error.
- If the operating system refuses to take back a piece of memory, the runtime
  keeps the piece for a later try and records error 57.
- Recording an error needs no new memory.

If the runtime cannot get even the memory it needs to stay correct or to
report an error, the program cannot continue safely. See
[`error-handling.md`](error-handling.md), "When the program cannot continue
safely".

The runtime's own procedures whose names begin with `Try` return a `Boolean`
that says whether they worked. That `Boolean` is an ordinary value. It does
not make the calling statement fail. They are listed in
`../runtime/managed-memory.md`.
