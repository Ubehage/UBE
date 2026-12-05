# IDE execution-context gates

These gates check `IS_IN_IDE` and the way a program built for the IDE is
started. The rules and the launch contract are in
[IDE-CONTEXT.md](../../IDE-CONTEXT.md). The IDE and the debugger themselves
are not built yet; the host used here is a test fixture.

| Script | Checks |
|---|---|
| `session-check.ps1` | A real Windows host starts and supervises a program built for the IDE. Described below. |
| `loading-check.ps1` | The compiler's front end passes the IDE context on correctly. Run separately. `../../Roadmap.md` lists an open problem: this gate fails now and then. |
| `binding-check.ps1` | The same for the binder. Run separately. |

`admission-check.ps1` was removed on 2026-12-05, because it expected
`IS_IN_IDE` to be refused and the compiler now accepts it.

Injected faults in the runtime guard have their own gate,
`runtime/tests/ide-context/guard-check.ps1`. The session gate uses real
Windows jobs and processes. None of these gates replaces the compiler's
self-build, the conformance gate or the concurrency gates.

## The session gate

```powershell
rtk proxy powershell -NoProfile -File compiler/tests/ide-context/session-check.ps1 -CompilerExe <UBE.exe>
```

`-HostOnly` checks only the host fixture. `-Clang`
gives the path of `clang.exe` (default `C:\Program Files\LLVM\bin\clang.exe`).

The sources, the host files, the process output, the identity of the compiler
and `report.json` stay in a new folder `%TEMP%\ube ide session ...`.

### The host fixture

`SessionHost.cs` is compiled by Windows PowerShell with the C# compiler of the
installed .NET. Nothing from a third party is installed.

- The host starts its child in a named job in one step. The child inherits
  only the standard input and output handles and gets a private Unicode
  environment block.
- The host keeps the job handle, which cannot be inherited, until the run
  ends.
- The host publishes the process number of the ready child by renaming a
  file, so the file is never seen half written.

`SessionHost.exe` takes six arguments: target, environment mode, lifetime
mode, path for the child's standard output, path for the child's standard
error, path of the ready file.

| Argument | Values |
|---|---|
| Environment mode | `valid`, `uppercase`, `missing`, `malformed`, `stale`, `unrelated`, `wrongflags`, `collision` |
| Lifetime mode | `normal`, `paused`, `running`, `debug`, `suspend-close` |

`debug` waits for the file `<ready-file>.resume`. Every wait has a time limit.

### What it checks

The complete gate has 35 checks: three of the host alone, then 16 at each of
O0 and O2 (without and with optimization).

- It builds a standalone program and an IDE program separately.
- `IS_IN_IDE` has the right value as an ordinary value and in conditional
  compilation.
- Source initialization runs. The initializer writes exactly one byte, 42,
  to a file.
- A control with a wrong expected value and a control with a failure that
  escapes must both be noticed.
- A wrong launch must end with exactly exit 125 and the expected diagnostic,
  and must not write the byte. The wrong launches are: started directly; the
  session name missing, malformed or stale; a job that is not the session's;
  a job with the wrong flags.
- Session names in lower-case and in upper-case hexadecimal are both used.

The debug case starts the child suspended.

- Before the test signals it to go on, the child must be alive and the byte
  must be absent. The host then keeps the session while the program runs to a
  successful end.
- Closing the session before the child goes on must end the child without
  source initialization, and the host must report this with its own status.
- Killing the host while the child is paused, or while its source runs, must
  end the child within the time limit.

Ready signals and the observed end of a process establish these facts. Time
is used only as a limit. The test suspends a process; it does not use the
Windows debugger interface.

### A decision in the fixture

The generated initializer writes a file path byte by byte. These assignments
are split into helper procedures of at most 24 assignments each. Unsplit, the
initializer had a 7448-byte stack frame at O0, which needs the routine
`__chkstk`. The fixture was changed; the compiler was not, and stack checks
were not switched off. The source still writes and checks the same path and
the same byte.

## Record

The complete gate passed 35 checks with the second self-build compiler at
`%TEMP%\ube compiler rebuild 5c66c361-60ad-4cae-9670-1c1ab27e8e10\generation-2\UBE.exe`,
SHA256 `3BB5B9E82A39BBEC607F5ED07926FF3B8E30A3B54EA03CD129FAD8E52D492116`,
using the command above with that path. The evidence is in
`%TEMP%\ube ide session 619cd81c-46a9-4a8a-91a5-d36c1392bd57`. It holds the
hash of the host, the outcome of every case and the exact output of the
child.
