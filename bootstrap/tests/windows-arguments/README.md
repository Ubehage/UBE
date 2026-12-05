# windows-arguments gate: quoting and reading Windows command-line arguments

Run the gate with a bootstrap and the installed LLVM:

```powershell
rtk proxy powershell -NoProfile -File bootstrap/tests/windows-arguments/check.ps1 -BootstrapExe <bootstrap-executable>
```

The gate compiles the `WindowsArguments` module of the standard library with
the buffer, file and UTF-8 modules it needs. O0 and O2 run the same
assertions. No shell interprets the argument text under test. Every child
process has a 60-second deadline, and the native output must have an AMD64 PE
header. Source snapshots, generated LLVM IR, executables, diagnostics and the
observed byte files stay in the folder the script prints.

## Appending an argument

`TryAppendQuotedArgument(Source, Start, Count, Destination, Used) As Boolean`
appends one argument, always in quotes, to zero-based counted `Byte` storage.

- The caller supplies any separator between arguments.
- `Start` and `Count` select the source bytes. `Used` is the offset in the
  destination, and it is advanced only after success.
- NUL is invalid.
- The quoted argument has at most 131,072 bytes and must fit the capacity the
  destination already has.
- A negative count gives `Err` 5. A slice out of range, or too little
  capacity, gives `Err` 9.
- Source and destination may be the same array: the source is kept in
  temporary storage before the quoted bytes are stored.
- A failure leaves the destination and `Used` unchanged. Success leaves an
  earlier `Err` unchanged.

Checks:

- Fifteen exact-byte vectors, written separately from the code under test,
  cover empty text, ordinary text, space and tab, quotes, runs of backslashes
  before quotes, backslashes at the end, UTF-8, a source slice that does not
  start at zero and overlapping source and destination. The UBE probe compares
  each byte before it writes its result. PowerShell compares the bytes again,
  joins them into a command line and passes it to the Windows function
  `CommandLineToArgvW`. The resulting arguments must equal the originals.
- Ten refusal cases check the result, `Err`, `Used` and every destination
  cell that existed before. They include invalid slices, NUL, too little
  capacity, and a failed scratch allocation with its failed retry. An append
  after that succeeds, and disposing the native context leaves zero observed
  live allocations.
- Changing the source bytes at run time while keeping the expectation must
  give exactly exit code 99.

## Reading a raw command line

`TryReadArgument(CommandLine, Requested, Destination, Found) As Boolean` reads
one argument, counted from zero, from a raw command line that is not empty.

- The input must be valid UTF-8, contain no NUL and have at most 131,072
  bytes.
- A negative index or invalid input gives `Err` 5.
- The executable name at index zero follows the separate rule Windows has for
  the first argument.
- When the argument is found, `Destination` is replaced as a whole and `Found`
  is set.
- An index that does not exist succeeds with `Found` = `False` and leaves
  `Destination` unchanged.
- A failure leaves both `Found` and `Destination` unchanged. Success leaves
  an earlier `Err` unchanged.
- `CommandLine` and `Destination` may be the same array. A named test case
  exercises this with a quoted argument that contains a space.

Checks:

- Windows itself supplies the expected results for every text of zero to
  five characters from `a`, space, backslash and quote, placed after `app `.
  Every argument that exists and the first one that does not are checked.
- Further cases cover leading white space, tabs, an empty executable name,
  quoted executable names, an executable name with an unmatched quote, quotes
  inside an unquoted executable name and UTF-8 text.
- The native UBE probe compares the exact UTF-8 output, `Found` and the
  unchanged earlier `Err`.
- Invalid cases: empty input, a negative index, NUL, malformed UTF-8 and
  131,073 input bytes.
- The allocation observer makes each of the three observed allocations fail,
  together with its retry. The outputs must be unchanged and `Err` must be 7.
  A second try succeeds, and disposal leaves zero live blocks.
- A changed raw executable name must fail against the unchanged expectations
  with exactly exit code 100.

No run of this gate is recorded in this file.
