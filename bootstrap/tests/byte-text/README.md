# byte-text gate: numbers and words as counted bytes, and counted file output

Run `check.ps1 -BootstrapExe <UBE-Bootstrap.exe>`. The gate checks the
formatting of integers and `Boolean` values into `Byte` arrays and counted
output to a file, at O0 and O2. It finds the symbols of the compiled
procedures in the bootstrap's output and links them to test code written
separately from them.

Add `-CompilerExe <UBE.exe>` to also compile and run an ordinary UBE program
that formats `Boolean` values, through the UBE-written compiler.

At both optimization levels the gate requires:

- the exact bytes;
- that the bytes before and after the written range are unchanged;
- that an `Err` value set before a successful call is unchanged;
- rejection of invalid counts;
- unchanged output when the destination is too small;
- that a changed input makes the check fail.

`TryAppendBoolean` uses the same convention as `TryAppendInteger`: the
destination offset `Used` counts from zero, and `Used` is advanced only after
the complete word has been copied.

## Recorded result

The combined command passed with bootstrap rebuild `bafe0549` and the current
`ube managed runtime compiler` build in evidence directory
`ube byte text 21f890b0-c1d9-4da2-8cee-a407822aa306`.
