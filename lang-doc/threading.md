# UBE 1.0 threading and memory model

> **Replaced on 2026-11-30.** The language is defined by [UBE-language.md](UBE-language.md).
> This file was written earlier and was found unreliable in the
> [specification audit](../project-docs/Specification-Audit.md). Multithreading is stated in `UBE-language.md` section 3.2. This file is mostly runtime design; treat it as implementation notes for the runtime that exists.
> It is kept until what is still useful in it has been moved elsewhere.

**Status:** normative UBE 1.0 contract

This contract supplements the source forms and lifecycle rules in
`language-definition.md`. Thread support is linked into programs that use it;
there is no external scheduler or VM.

Language-facing failures use `error-handling.md`: the call fails and gives no
value, the error is recorded in the thread-local Err, and the statement is
skipped by default or an enabled caller handler takes over. A wait answers with a
`Boolean`. A time-out or a stop request is not an error: the wait returns a usable `False`. The owner-approved exception for implicit
Static-initialization waiting is specified below. The stored Err record never
determines whether a call failed.

## Ordinary shared access

CallNew follows explicit Call target and argument syntax for Subs and Functions.
It yields a thread identifier and discards a target Function's own result.
Ordinary ByVal copies and ByRef aliases are prepared in source order before the
worker becomes observable. Referenced storage and argument temporaries remain
valid for the worker's use; the thread boundary does not change parameter modes.

All normally visible program state remains accessible from every UBE thread.
Scalar and managed-reference reads/writes are non-tearing and observe a
complete value written by some thread. The implementation cannot invent an
out-of-thin-air value, access freed storage, introduce LLVM undefined behavior,
or corrupt collector metadata because user synchronization is absent.

Unsynchronized competing accesses are nevertheless a logical data race. Their
relative order and final result are unspecified. Custom values and arrays may
expose a mixture of complete field/element writes unless protected; no mixture
may contain an invalid managed reference. Programs requiring an invariant use
`SyncLock`, atomics, or message passing.

## Happens-before ordering

The following establish visibility in addition to each thread's source order:

- evaluation of `CallNew` arguments happens before the worker begins;
- a worker's actions happen before `ThreadWait` observes its completion,
  whether the wait returns `True` or fails because that worker failed;
- successful Static initialization happens before another thread observes that
  storage as initialized; an attempt's recorded failure is likewise published
  before its participants receive that outcome;
- outermost `SyncLock` release happens before the next successful acquisition
  of the same object monitor;
- all approved atomic operations participate in one sequentially consistent
  order;
- `ThreadEvent.Set` happens before a waiter released by that signal;
- `Semaphore.Release` happens before the acquisition consuming that permit;
- enqueue happens before the matching FIFO dequeue exposes a message; and
- synchronous event dispatch completes before `RaiseEvent` returns.

Compiler/backend transformations must preserve these relationships and the
observable ordering of errors, callbacks, hooks, volatile foreign transitions,
and synchronization.

## Coordination library

Because UBE 1.0 constructors are parameterless, configured synchronization
objects use factories:

```ube
Function CreateThreadEvent(Optional ByVal ManualReset As Boolean = False, _
                           Optional ByVal InitiallySignaled As Boolean = False) _
                           As ThreadEvent
Function CreateSemaphore(ByVal InitialCount As LongLong, _
                         ByVal MaximumCount As LongLong) As Semaphore
```

`ThreadEvent.Wait(timeout)` follows the common wait convention: it returns the
`Boolean` `True` when the event was signaled and `False` on time-out or
cancellation. Auto-reset
events release at most one waiter per signal and consume the signaled state;
manual-reset events release all current/future waiters until `Reset`. `Set` and
`Reset` are idempotent and return the `Boolean` `True` on success; an invalid or unloaded
object makes the call fail and records `Err`.

`Semaphore.Wait(timeout)` consumes one permit and returns `True`; on time-out or
cancellation it returns `False`. `Release(Optional Count = 1)`
adds permits and returns `True`; nonpositive release, overflow beyond maximum, or an
invalid object makes the call fail and records `Err`. Waiter selection is fair FIFO subject to
cancellation and host scheduling.

`MessageQueue.Enqueue(ByVal Value As Variant)` copies a value into the FIFO;
object payloads retain their shared reference. `Dequeue(ByRef Value As Variant,
timeout)` returns `True` and writes `Value` only on success. Timeout/cancellation
returns `False` and leaves the destination unchanged. Queue unload wakes waiters; their
calls fail and record `Err`, also leaving the destination unchanged.

## Cancellation and errors

`ThreadRequestStop` is a sticky cooperative flag. It wakes all approved UBE
waits for that thread. Setting the flag does not itself set or clear `Err`; the
worker detects it with `ThreadStopRequested()` and returns normally. For the
ordinary waits, cancellation returns `False` without changing Err.
A genuine wait failure makes the call fail and sets that thread's `Err`; timeout
does neither. Implicit Static-initialization waiting uses the explicit exception below.

`On Error` state and active handlers are per thread and per procedure under the
core specification. Ordinary same-thread failed calls are handled on their
caller's thread. When the entry procedure itself fails, that worker ends through
its ordinary completion and compiler-owned cleanup paths. It does not remotely
execute a creator's handler, change another thread's Err, or terminate the
process. Explicit user resources still require explicit cleanup before raising.

The worker's completion keeps whether the worker succeeded or failed separately
from the captured error number. Normal return with stale Err is successful
completion. A failed completion remains failed even if its captured number is zero.
`ThreadWait` returns `True` after successful completion. If it observes failed
completion, that call instead records the captured error number in the waiting
thread's Err and fails, with no return value. The waiting
thread then follows its own ordinary statement/handler rules. Each waiter,
including a repeated wait on the same completed ID, receives the same completion
outcome; every such wait fails as a new error. A successful wait preserves caller Err.

For ThreadWait and the other waits, timeout and cooperative
cancellation are successful `False` results and preserve Err; they do not represent
observed completion. Their cancellation never jumps into a handler. Returning
after cancellation releases locals and monitors on the
ordinary compiler-generated cleanup edges. Detailed failure delivery for UI
dispatch, events and raw callbacks remains a separate boundary decision.

### Implicit Static-initialization waiting

Owner decisions, 2026-11-28: each receiver owns the Static locals of its instance
members; all threads using that same receiver share them. Standard-module Static
locals belong to that module's program instance. Failed initialization is retryable
on a later independent use. Participants in one attempt observe that attempt's
outcome, even if a later attempt has already succeeded. Outcome records remain
owned until their participants have consumed or cancelled them; no unfinished
value is published and no waiter silently retries its failed use. The detailed
state and source continuation rules are in language-spec.md's Static contract.

A stop request for a thread blocked on another thread's unfinished Static
initializer promptly ends that thread's wait: the access fails with a new
"initialization wait cancelled" error in its thread-local Err. This is a deliberate exception to the
`False` cancellation result of ordinary waits: an implicit access has
no successful cancelled value it can supply. Its ordinary failed-statement or
enabled-handler continuation applies. Other waiters and the initializing thread
continue; neither thread is forcibly terminated. The cancelled wait releases its
participation/retention, but does not revoke ownership of the running attempt.

Cancellation and completion race through one ordered wait transition; only the
winner is delivered. An already-set stop flag prevents admission to a blocking
initialization wait and fails with the same cancellation error. A completed
Ready access is not a blocking wait and is not converted into failure merely
because the stop flag is set. Reentry by an attempt's owning thread fails with
a controlled "initialization reentry" error rather than deadlocking on itself.

Stable numeric Err assignments for these distinct failure categories must be
closed before the feature is admitted. The contracts above do not establish
runtime support or acceptance evidence.

## Callbacks, locks, and unload

Assignment to a `WithEvents` field changes its subscriptions as one ordered
operation. Event dispatch observes the subscription set present when that
dispatch begins. Removing a connection before its handler's turn skips that
handler; adding one during dispatch affects the next dispatch. Concurrent
assignment, dispatch, and unload must remain memory-safe and must not call
through a stale object identity.

Linked support never holds an internal collector, handle-table, dispatcher, or
queue lock while invoking arbitrary user code. Explicit user `SyncLock`
ownership remains visible and is not silently dropped around callbacks.
Recursive synchronous events are allowed as specified.

A raw native callback admitted through an `AddressOf` entry thunk registers an
otherwise unknown native thread for the duration of the call, establishes its
thread-local `Err`, publishes a GC transition record, and rejects admission
after orderly shutdown has closed callbacks. It cannot unwind an error through
foreign frames. User code remains responsible for unregistering the external
callback before its UBE code or foreign recipient is unloaded.

Accepted form/control unload prevents new calls and callbacks, releases native
UI resources, and lets active procedures on all threads drain. Final
termination waits for active calls and monitor users without blocking the
initiating thread on another UBE thread. Transparent UI dispatch detects a
direct dispatch-wait cycle and reports controlled failure; general user lock
cycles are not required to be detected.

## Limits and cleanup

Thread creation is bounded by available address space, host facilities, and a
documented configurable program limit. On failure the creating call fails,
records `Err` and leaves no partial thread. Each thread has guarded stack growth or an equivalent
checked maximum. A call that can safely be refused for stack exhaustion
records Err 28 and fails without entering the callee. If safe reporting
is impossible, the controlled fatal path applies; execution must not cross a
guard page uncontrolled. Neither case introduces automatic application-resource
cleanup or native exception unwinding.

Identifiers increase monotonically as nonnegative `LongLong` values and are
not reused during the process. If the positive ID space is exhausted, further
creation fails permanently and records `Err`. Completed threads release native
handles, stacks, roots, wait registrations, and transient errors while keeping
only bounded completion metadata needed by the public API, including the
completion outcome and captured error number for later waits. Metadata required
by an issued ID must not be discarded or reused for a different thread. Its
capacity must be reserved before creation; exhaustion produces controlled
creation failure rather than changing the meaning of an existing ID.

## Orderly shutdown

Normal process shutdown begins only after the agreed live-thread and active-
event-source counts reach zero. Shutdown then rejects `CallNew`, new callbacks,
and new exported calls; drains already admitted linked-support work; runs module
termination in reverse order; releases roots; performs final collection; and
returns the process code. Module termination cannot start new threads or event
sources. Attempts fail and record `Err`. The shutdown coordinator must still
attempt remaining safe cleanup; detailed termination-hook failure reporting is
tracked in the error-handling review and is not inferred from a stale Err.

Forced host termination, power loss, or library removal that bypasses the
generated orderly shutdown entry cannot guarantee user cleanup.
