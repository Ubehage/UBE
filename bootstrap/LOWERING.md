# Native lowering in the bootstrap

Lowering turns the checked project into LLVM IR text and then into a Windows
x64 executable. Two VB6 modules do it:

- `src/SourceEmitter.bas` writes the IR.
- `src/NativeBackend.bas` runs the LLVM tools and publishes the output file.

The language rules are in `../lang-doc/language-spec.md`; the rules for errors
are its section 3.4. The source forms the bootstrap accepts are listed in
`../lang-doc/bootstrap-profile.md`. The gate for this part is
[`tests/native-compilation`](tests/native-compilation/README.md).

Related contracts: [AGGREGATES.md](AGGREGATES.md) (records and arrays),
[DYNAMIC-STORAGE.md](DYNAMIC-STORAGE.md) (arrays that grow),
[COUNTED-BUFFERS.md](COUNTED-BUFFERS.md) (`Array.Length`, `Memory.CopyBytes`)
and [FILE-IO.md](FILE-IO.md) (files).

## Commands

| Command | Does |
|---|---|
| `--emit-llvm <project.UBE> <output.ll>` | Writes the IR. The same input always gives the same IR. |
| `--build <project.UBE> <output.exe> [--clang <path>]` | Writes the IR, then runs Clang and LLD to make the executable. |

`--clang` names the Clang executable. Without it the bootstrap uses
`C:\Program Files\LLVM\bin\clang.exe`. Neither command downloads anything.
`--build` needs a project of kind `Exe`. A `Library` project can only be
emitted as IR. The commands `--check`, `--parse`, `--dump-ast`, `--analyze` and
`--dump-bound` do not lower anything.

## Values

- Every scalar value is held in one 64-bit cell (`i64`).
- `Byte` is zero-extended. `Integer`, `Long` and `LongLong` are sign-extended.
  `Boolean` is 0 or -1.
- The range of each type is enforced when a value is converted or calculated,
  not by the size of the cell.
- `Integer`, `Long` and `LongLong` arithmetic is checked in 16, 32 and 64 bits.
  Two `Byte` values are calculated as `Integer`. (This is the bootstrap's
  rule. The language rule, which the UBE-written compiler follows, is section
  3.11 of `../lang-doc/language-spec.md`.)
- A narrowing conversion narrows the value, extends it again and compares it
  with the original. Only an equal value is stored.

This layout is private to the bootstrap. It is not a layout for calling
foreign code.

Error numbers the emitted code sets:

| Number | When |
|---|---|
| 6 | An arithmetic result or a narrowing conversion does not fit its type. This includes the smallest value of a type divided by -1. |
| 11 | Division or `Mod` by zero. |
| 28 | The call depth limit is reached (see Limits). |

The smallest value of a type `Mod` -1 succeeds. Error numbers for arrays and
files are in the related contracts.

## Calls

Every procedure has the private form `{ i1, i64 }`. The first field says
whether this call succeeded. The second field is the result, and it is usable
only when the first field is true.

- The first argument is a pointer to the execution context. After it comes one
  value cell for each `ByVal` scalar argument and one pointer for each `ByRef`
  argument.
- A `ByVal` record or array is passed as a pointer to a copy that the caller
  makes.
- A `ByRef`, record or array parameter whose storage escapes gets one more
  pointer directly after it: the pointer to the owner of that storage.
  Storage escapes when it must outlive its procedure; see
  [tests/native-escapes/README.md](tests/native-escapes/README.md).
- Arguments are evaluated once, in the order they are written.
- A variable passed `ByRef` passes its own storage. An expression in
  parentheses passed `ByRef` passes a converted temporary cell.
- When an argument fails, the remaining arguments are not evaluated and the
  procedure is not called. What was done before the failure stays done.
- The emitter selects procedures and intrinsics by the identities the binder
  gave them, never by their names.

Each statement writes one IR comment with its module, line, column and node
number. The emitter writes no LLVM debug metadata, also when the project file
asks for `Line` or `Full` debug information.

## Execution context

The context is a block of memory the caller owns. It holds the current error
number, the call depth, the initialization state of each module, the module
variables and the list and totals of allocated blocks.

- An executable has one root context, owned by its entry code.
- A library test supplies its own contexts.
- `ube.context.size`, `ube.context.init` and `ube.context.dispose` exist for
  the test harnesses. `Public` procedures are not exported for foreign callers.

Reads and writes of several cells at once are emitted as volatile. This stops
the optimizer from replacing them with calls to C runtime copy and fill
functions, which are not linked. It says nothing about threads or about
`volatile` in the source language.

## Error flow

Every operation that can fail branches on its own result. The error number in
the context is information about the last error. It is never used as the test
of success.

| Event | What the emitted code does |
|---|---|
| A statement fails | The statement is abandoned. An assignment stores only after the value has been evaluated and converted. |
| `Err.Raise` | Stores the number and leaves the procedure at once with a failed result. The caller's statement fails. The handler of the raising procedure is not entered. |
| `Err.Clear` | Sets the number to 0. The handler state does not change. |
| A procedure returns normally | The error number is not changed. |
| `On Error ...` | Sets the handler state. The error number is not changed. |

After a failed statement:

1. If an `On Error GoTo` label is enabled and its handler is not already
   running, execution jumps to the label.
2. Otherwise execution continues with the next statement.

A handler that is running is not entered again. A failure inside it is not
passed to the caller; execution continues with the next statement. The
bootstrap has no `Resume` statement.

The handler state is four cells in the entry frame of each procedure: the
handler target, the active flag, the failure site and the saved resume site.
They are set up on every call. So recursive calls have separate handler
state, a called procedure cannot see or change its caller's handler, and
returning discards the state without `On Error GoTo 0`. The error number is
kept in the context, apart from these cells.

Failed conditions and loop headers:

| Construct | When its condition or header fails |
|---|---|
| `If` / `ElseIf` | The condition counts as False: the `Else` part runs, or the statement after `End If`. |
| `Do` / `Loop` and `While` / `Wend`, test before or after, `While` or `Until` | The loop ends. |
| `For` | The loop is skipped or ends. |

An enabled handler receives these failures first, as for any statement. A loop
sets its own failure site again on every pass. A failure in a statement of the
body skips only that statement. `Exit Do` leaves the nearest enclosing `Do`
loop and `Exit For` the nearest `For` loop.

## Storage and start-up

- The storage of a procedure starts neutral (zero). A declaration whose
  initializer fails stays neutral.
- Module variables are initialized in the order they are declared. Modules are
  initialized in project-file order, and a module is initialized before
  another module calls it or reads its variables.
- An initializer that could lead to a cycle between modules is rejected with
  `E_UNSUPPORTED`. Unfinished storage is never visible.
- A failure in a module initializer is handled at the end of that declaration,
  like any failed statement. Module and project initialization therefore
  always report success.
- Procedures named `Module_Initialize` or `Module_Terminate` are rejected with
  `E_UNSUPPORTED`. So is `Err.Raise` written directly in the root `Main`.
- The `Long` result of `Function Main` becomes the process exit code.
  `Sub Main` gives 0. A non-zero error number at the end does not make the
  process fail. The entry code returns 1 when `Main` itself fails or when
  clean-up fails. That 1 is a host status, not a UBE result.

## Limits

Each of these gives a diagnostic at build time, with two exceptions. The call
depth is a run-time error. The native stack is not a check: it is the stack
size that the build gives to the linker (`/stack:8388608`).

| Limit | Value |
|---|---|
| Active source calls | 256. The check is at the start of the called procedure, before its body. It gives error 28. |
| Cells in one procedure frame | 128, including the four handler cells |
| Parameters of one procedure | 64 |
| Module storage cells in one context | 65,536 |
| IR text | 33,554,432 characters and 1,048,576 lines |
| Work steps in emission scans | 10,000,000 |
| Work steps in the search for initializer dependencies | 10,000,000 |
| Native stack of the executable | 8 MiB |

The call depth is a controlled recursion limit. It does not recover from the
operating system running out of stack. If the generated code needs the
backend's stack-probe helper, which is not linked, the build fails with a
diagnostic.

## Building the executable

`NativeBackend.bas` writes the IR into a new staging folder next to the
destination and works only there.

1. If the IR uses `VirtualAlloc`, the installed `llvm-dlltool` makes a small
   import archive for `KERNEL32`. No Windows SDK import library and no C
   runtime is used. The archive must be 8 to 65,536 bytes.
2. Clang compiles and links with `--target=x86_64-pc-windows-msvc
   -fuse-ld=lld -nostdlib`, the optimization level of the project file, entry
   `main`, the console subsystem and an 8 MiB stack.
3. The result must be an AMD64 PE32+ executable, not a DLL, of at most 64 MiB.
4. Only then is the destination replaced. A failed build leaves an earlier
   output file unchanged.

Safeguards:

| Item | Rule |
|---|---|
| Tool run time | 30 seconds for each tool, then the tool is stopped. The wait for it to stop is limited too. |
| Tool diagnostics | At most 64 KiB (65,536 bytes) |
| Process tree | Each tool runs hidden inside a Windows Job Object, so its child processes end with it. |
| Exit status | A non-zero exit status fails the build. |
| Output path | An output that is the project file or one of its sources is rejected. A hard link to one of them is rejected too. |

The generated executable does not link the VB6 runtime.
