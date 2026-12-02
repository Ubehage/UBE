# Reading files by number

`Open … For Input As #n`, `Close`, `Line Input #`, and the functions `EOF`,
`LOF` and `FreeFile`. Added on 2026-12-02 as the second step of "the
numbered-file statements" in `compiler/Roadmap.md`. Writing with `Output`,
`Append` and `Print #` is the second part of this document, and `Write #`
and `Input #` the third. `Binary` and `Random` files are the step after
them; the plan is in `compiler/Progress.md`.

```vb
Dim Text As String
Open "notes.txt" For Input As #1
Do While Not EOF(1)
    Line Input #1, Text
Loop
Close #1
```

## What it does

Checked against Visual Basic 6.00.9782 with two probe programs; every row is
what VB6 did.

| Source | Result |
|---|---|
| `Open path For Input As #n` | Opens the file for reading on number `n`. The `#` may be left out |
| `Close #n` , `Close #a, #b`, `Close n` | Closes the numbers |
| `Close` | Closes every open number |
| `Line Input #n, variable` | Reads the next line into a `String` variable. The `#` is required |
| `EOF(n)` | `True` when nothing more can be read |
| `LOF(n)` | The length of the file in bytes |
| `FreeFile` | The lowest number from 1 that is not open |

A line:

- ends at a carriage return, with the line feed after it when there is one;
- does not end at a line feed alone, which is part of the line;
- may be empty;
- needs no end when it is the last.

A Ctrl-Z byte (26) ends the file where it stands: `EOF` is true there and
nothing after it is read. An empty file has no line.

The file number is any expression. It is converted to an `Integer`, so `#1.5`
is number 2 and 40000 is error 6. File numbers go from 1 to 512.

| While the program runs | Error |
|---|---|
| The file does not exist | 53 |
| The folder of the path does not exist | 76 |
| The path is empty or names a folder | 75 |
| The number is already open (looked at before the path) | 55 |
| `Open` on a number below 1 or above 512 (looked at before the path) | 52 |
| `Line Input`, `EOF` or `LOF` on a number that is not open, or that is no file number | 52 |
| `Line Input` when nothing is left to read | 62 |
| `Close` of a number below 0 or above 512 | 52 |

Not errors: `Close` of a number that is not open, `Close #0`, `Close` twice,
`Close` with nothing open, and the same file open on two numbers. Each number
reads from its own place. A refused `Open` leaves the number free, and a
refused `Line Input` leaves the variable and the place in the file as they
were.

As everywhere in UBE (`lang-doc/UBE-language.md`, "Silent errors"), a
statement that fails is skipped unless the procedure has `On Error GoTo`.

## Different from VB6

- **The bytes of a file are read as UTF-8.** VB6 reads them in the system
  code page. A line whose bytes are not UTF-8 is error 13, and the line can
  be asked for again. This stays until the roadmap item "VB6 strings".
- **`FreeFile(1)`**, which gives a number from 256, is refused (0/10/11): a
  library procedure cannot have an `Optional` parameter yet.
- **`FreeFile` gives up at 255** with error 67 (what VB6 does with 255
  numbers open was not probed). The numbers from 256 to 512 that
  `FreeFile(1)` would give can still be opened by writing them.
- **The modes `Binary` and `Random`** are refused with 8/3/55, and `Access`,
  `Lock`, `Shared` and `Len =` as an unexpected word (8/2/1) or a missing
  line end.
- **One file number used by two threads at once**: no number is lost and
  nothing crashes, but two threads that read lines from one number at the
  same time can get the same line or parts of lines. VB6 has no threads.

## How it is built

- **The library does the work.** `std-lib/src/portable/NumberedFiles.bas` has
  `OpenInput`, `CloseNumber`, `CloseAll`, `ReadLine`, `EOF`, `LOF` and
  `FreeFile` as ordinary UBE source. It keeps nothing between calls: which
  number names which file is kept by the runtime
  (`FilePrimitives.TryExchangeNumber`, `runtime/tests/file-numbers/README.md`),
  so every thread sees the same numbers. A line is read in blocks of 512
  bytes, and the file's position is then set to the end of the line.
- **A statement is a call.** `SourceParser.ParseFileStatement` turns each
  statement into an ordinary `CallNode`: `Open` into `OpenInput path, n`,
  each number of a `Close` into `CloseNumber n`, `Close` alone into
  `CloseAll`, and `Line Input` into `ReadLine n, variable`. The node's
  `Modifier` holds which procedure (`SourceParser.LibraryOpenInput` and its
  neighbours); the name node points at the statement's own first word.
  Converting the arguments, passing the variable by reference and reporting
  errors are what every call does.
- **The binder finds the procedure.** `ExpressionBinder.LookupName` sees the
  `Modifier` and asks `FindStatementProcedure`, which looks in the library
  module named `NumberedFiles` for the public `Sub` with the wanted name. The
  names are in `compiler/text/catalog.json`.
- **`EOF`, `LOF` and `FreeFile` need no compiler work.** A program can call a
  public procedure of UBECore by its name.
- **The `#` sign.** `SourceScanner` took a `#` only as a type character
  directly after a name. It now also takes one after a word with a space
  between and after a comma, which is where a file number stands. Anywhere
  else it is refused as before (a date literal).

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| A mode other than `Input`, `Output` and `Append` (`For Binary`) | 8/3/55 |
| No `For` (`Open "x" As #1`) | 8/2/1 |
| No `As` and number | 8/2/1 |
| No path | 8/3/11 |
| `Line Input` without `#` | 8/2/1 |
| `Line Input #1` without a variable | 8/2/1 |
| `Line Input` into something that is not a `String` variable (VB6: "Type mismatch") | 0/10/12 |
| A comma with no number after it in `Close` | 8/2/11 |
| A file statement outside a procedure | 8/3/37 |
| `FreeFile(1)` | 0/10/11 |

## Not checked

- Two threads using file numbers at the same time.
- A file larger than 2,147,483,647 bytes (it is refused with error 75).
- A failed read or close by the operating system (error 57).
- Paths with characters outside ASCII.

## Test

```powershell
powershell -NoProfile -File compiler/tests/numbered-files/check.ps1 -CompilerExe <UBE.exe>
```

It writes seven small files and builds three programs, unoptimized and
optimized, that must return 42 (each returns the number of its first failing
check otherwise). It then checks that eleven programs stop the build with the
expected reason and location and write no output file.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/numbered-files/check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 56 assertions |
| `runtime/tests/file-numbers/check.ps1 -CompilerExe <UBE.exe>` | File numbers from 1 to 512 | Passed, 4 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 131 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

A first run failed four gates: the addition to `ExpressionBinder.LookupName`
made its unoptimized frame need a stack probe (`undefined symbol: __chkstk`).
Its IDE-context branch became `BindIDEContextName`, and the run above is the
one after that change.

# Writing files by number

`Open … For Output As #n`, `Open … For Append As #n` and `Print #`. Added on
2026-12-02 as the third step of "the numbered-file statements".

```vb
Open "notes.txt" For Output As #1
Print #1, "Total"; Count, Name
Print #1, Tab(10); "end"
Close #1
```

## What it does

Checked against Visual Basic 6.00.9782 with two more probe programs; every
row is what VB6 did, except where "Different from VB6" below says otherwise.

| Source | Result |
|---|---|
| `Open path For Output As #n` | Opens the file for writing. It is made when it is not there and emptied when it is |
| `Open path For Append As #n` | Opens the file for writing after what it holds. It is made when it is not there |
| `Print #n, list` | Writes the list and then a carriage return and a line feed |
| `Print #n,` | Writes only the line end |
| A list that ends with `;` or `,` | No line end; the next `Print #` goes on in the same line |

The parts of a list:

| Part | What is written |
|---|---|
| Text | The text as it is |
| A number | The number with a space after it and, when it is not negative, a space before it: `-5 ` and ` 7 ` |
| `True`, `False` | The word, with no spaces |
| A `Variant` that holds nothing | Nothing |
| `;` between two parts, or nothing between them | Nothing: the next part follows directly |
| `,` | Spaces up to the next zone. Zones are 14 columns wide, so at least one space and at most 14 |
| `Spc(n)` | `n` spaces; none when `n` is zero or below |
| `Tab(n)` | Spaces up to column `n`, counted from 1. When the line is already at or past the column, a line end comes first. `n` below 1 counts as 1 |
| `Tab` without a column | The same as a comma |

A `Spc` or `Tab` at the end of a list does not hold back the line end; only
`;` and `,` do.

The column is kept for each file number from one statement to the next. A
carriage return inside a text starts the count again; a line feed is not
counted. Opening a number starts it at zero.

`EOF` of a number open for writing is `True`. `LOF` is the length written so
far.

| While the program runs | Error |
|---|---|
| `Print #` on a number open for `Input`, also when nothing is printed | 54 |
| `Line Input #` on a number open for `Output` or `Append` | 54 |
| `Print #` on a number that is not open, or that is no file number | 52 |
| `Open` for `Output` or `Append` of a file that is open on another number | 55 |
| `Open` for `Input` of a file that is open for `Output` or `Append` | 55 |
| The folder of the path does not exist | 76 |
| The path is empty or names a folder | 75 |

A refused `Open … For Output` does not empty the file.

## Different from VB6

- **A number that is not whole** is written as the language converts it to
  text today: `2.5` and `0.25`. VB6 writes it with the system's decimal sign
  and without a leading zero (`2,5` and `,25` on the probe machine). Large
  and small numbers also differ (`1E+20`). This stays until "VB6 values".
- **Text is written as UTF-8.** VB6 writes the system code page. A character
  outside ASCII is one column, as in VB6, but several bytes.
- **A file that another program has open** in a way that does not allow the
  `Open` is error 55, as when this program has it open. VB6 gives 70 then.
  The runtime cannot tell the two apart.
- **The file number is worked out once for each part of the list**, not once
  for the statement. A number that is a function call calls the function
  several times. A variable or a constant, which is what programs write,
  behaves as in VB6.
- **`Null`, a date and a `Currency` value** in a list are not checked: the
  compiler does not have them as values yet.
- **`Width #`** does not exist, so a line is never broken by its width. VB6
  does not break lines of a file either unless `Width #` was used.
- **`Print` without `#`** (to a form or the `Debug` window) is refused.
- **A file is opened so that nothing else can open it** while it is open for
  writing. VB6 lets another program read it.

## How it is built

- **Each part of the list is a call.** `SourceParser.ParsePrint` turns
  `Print #n, a; b, c` into `PrintValue n, a`, `PrintValue n, b`,
  `PrintZone n`, `PrintValue n, c`, `PrintLineEnd n`: procedures of
  `NumberedFiles`. `Spc(x)` is `PrintSpaces n, x`, `Tab(x)` is
  `PrintColumn n, x`, and a list that prints nothing (`Print #n, ;`) is
  `PrintNothing n`, so that the number is still looked at. The tokens of the
  number are parsed again for each call.
- **A value is passed as a `Variant`.** `PrintValue` takes
  `ByVal Value As Variant`, so the ordinary conversion of an argument does
  the work, and the kind of the value (`VariantPrimitives.GetTag`) tells a
  number from text.
- **`Output`, `Append`, `Spc` and `Tab` are not reserved words.** The parser
  compares the spelling where the grammar expects them
  (`CompilerText.FileWordOutput` and its neighbours), so a program may still
  use them as names.
- **Opening.** `OpenInput`, `OpenOutput` and `OpenAppend` share `OpenOn`.
  Writing uses the primitive `FilePrimitives.TryOpenForWriting`; `Append`
  then moves to the end with `TryMove`.
- **The mode needs no table.** The runtime already knows whether a file
  token is for reading or for writing and refuses the other use with
  `FileFailures.InvalidToken`, which the library turns into error 54.
- **The column** is the state cell of the number
  (`FilePrimitives.TryExchangeNumberState`). The two primitives are
  described in `runtime/tests/file-numbers/README.md`.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `Print #1` without a comma (VB6: "Syntax error") | 8/2/1 |
| `Print` without `#` | 8/2/1 |
| `Print #, "x"` | 8/2/11 |
| `Spc(` or `Tab(` without a value | 8/2/11 |
| `Spc` or `Tab` without its closing parenthesis | 8/2/1 |
| An array in the list | 0/10/12 |
| `Print #` outside a procedure | 8/3/37 |
| A mode other than `Input`, `Output` and `Append` (`For Binary`) | 8/3/55 |

## Not checked

- Two threads printing to one number at the same time. Nothing crashes and
  every byte is written, but the parts of two lists can mix and the column
  can be wrong.
- A failed write by the operating system, such as a full disk (error 57).
- `Print #n, ;` against VB6: it writes nothing here and was not in a probe.
- What VB6 does with more than 14 characters of text followed by several
  commas was checked for one comma only.

## Test

```powershell
powershell -NoProfile -File compiler/tests/numbered-files/writing-check.ps1 -CompilerExe <UBE.exe>
```

It builds two programs, unoptimized and optimized. The first prints 58 lists
to a file, and the gate compares the bytes with the bytes VB6 wrote. The
second opens files for `Output` and `Append`, checks the errors above, and
the gate compares the six files it leaves. Then eight programs must stop the
build with the expected reason and location and write no output file.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/numbered-files/writing-check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 68 assertions |
| `compiler/tests/numbered-files/check.ps1 -CompilerExe <UBE.exe>` | Reading still works | Passed, 56 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them `bootstrap/tests/file-io/check.ps1` for the changed open routine | 132 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).

A first run failed `compiler/tests/scanner-cancellation/inner-check.ps1` and
`conditional-check.ps1`: with the texts added for this step, the generated
lookup `CompilerText.PackedWord` had an unoptimized frame that needs a stack
probe (`undefined symbol: __chkstk`). `bootstrap/tools/compiler-text.ps1` now
writes the lookup as parts of 64 texts, and the run above is the one after
that change.

# Write # and Input #

Added on 2026-12-02 as the fourth step of "the numbered-file statements".

```vb
Open "people.txt" For Output As #1
Write #1, "Hansen, Kari", 34, True
Close #1

Open "people.txt" For Input As #1
Input #1, Name, Age, Member
Close #1
```

## What Write # does

Checked against Visual Basic 6.00.9782 with one more probe program; every
row is what VB6 did, except where "Different from VB6" below says otherwise.

| Value | What is written |
|---|---|
| Text | The text between quotation marks; a quotation mark inside it is written twice |
| A number | The number with a full stop and no zero before it: `2.5`, `.25`, `-.5`. No spaces |
| `True`, `False` | `#TRUE#`, `#FALSE#` |
| A `Variant` that holds nothing | Nothing |

- A comma is written between two values, whether the source has `;`, `,` or
  only a space between them.
- A line end follows the last value. `Write #n,` writes only the line end.
- A list that ends with `;` or `,` gets the comma and no line end, so the
  next `Write #` goes on in the same line.
- A `,` with no value before it is an empty value: `Write #1, , "x"` writes
  `,"x"`. A second `;` writes nothing.
- `Spc(n)` and `Tab(n)` write spaces as in `Print #`, with no comma after
  them.

## What Input # does

`Input #n, a, b, c` reads one field for each variable. How a field is read
depends on the variable:

| Variable | The field |
|---|---|
| `String` | Starts after spaces. When it starts with a quotation mark, it is what stands up to the next quotation mark, line ends included. Otherwise it ends at a comma or a carriage return, and spaces at its end are left out. A tab and a line feed alone are part of the text |
| A number | Starts after spaces and tabs, and ends at a comma, a space, a tab or a line end |
| `Boolean` | Divided as a number |

After a field, spaces are passed (after a number, tabs too), and then one
comma or one line end. So two values with only spaces between them are two
numbers but one text.

| Field | In a number variable | In a `Boolean` | In a `String` |
|---|---|---|---|
| `12`, ` 34 ` | 12, 34 | Error 6 | `12`, `34` |
| `1.5`, `1e2`, `&H10` | 1.5, 100, 16 | Error 6 | The text |
| `12abc` | 12: what the field starts with | Error 6 | `12abc` |
| `abc`, `True`, `"34"` | 0 | `False` | `abc`, `True`, `34` |
| `#TRUE#`, `#FALSE#` | 0 | `True`, `False` | `#TRUE#`, `#FALSE#` |
| Empty (two commas, or an empty line) | 0 | `False` | An empty text |

- A number is rounded to the variable as an assignment rounds it (3.5 is 4
  and 4.5 is 4). One that does not fit is error 6: the variable keeps its
  value and the field is passed.
- A quotation mark inside a quoted text ends it: `"a""b"` is two fields, `a`
  and `b`. So a text that `Write #` wrote with a quotation mark in it is not
  read back as it was. VB6 does the same.
- A file that ends with a line end or a comma has no field after it. Ctrl-Z
  ends the file, as for `Line Input #`.

| While the program runs | Error |
|---|---|
| `Input #` when nothing is left to read | 62 |
| `Input #` on a number open for `Output` or `Append` | 54 |
| `Write #` on a number open for `Input` | 54 |
| Either on a number that is not open | 52 |

A refused `Input #` with error 62 leaves the file and the variable as they
were.

## Different from VB6

- **Large and small numbers in `Write #`** are written as the language
  converts them to text today (`100000000000000000000` where VB6 writes
  `1E+20`). This stays until "VB6 values".
- **A `Variant` variable in `Input #`** is read as the kind of value it holds
  when the statement runs: as text when it holds nothing or text, as a number
  when it holds a number. VB6 looks at the field instead and gives the
  variable a number, a text, a date, `Null` or nothing.
- **Dates, `Currency`, `Null` and `#ERROR n#`** are not written or read as
  such: the compiler does not have them as values yet. `#NULL#` and a date
  between `#` signs are read into a `String` as they stand.
- **A number with more than 15 digits** can differ from VB6 in its last
  digit: the digits are added up in a `Double` and scaled once.
- **`&H` numbers are not negative.** `&HFFFF` is 65535; VB6's `Val` gives -1.
- **The variable is worked out twice**: `Input #1, A(Next())` calls `Next`
  twice. The file number is worked out once for each variable.
- **Text is UTF-8**, as for the other statements.

## How it is built

- **`Write #` is `Print #` with other procedures.** `SourceParser.ParsePrint`
  parses both. For `Write #` a value is a call of `WriteValue`, and after a
  value that is not the last comes a call of `WriteComma`.
- **`Input #n, X` is the assignment `X = InputValue(n, X)`**
  (`SourceParser.ParseInput`). `InputValue` takes the variable as
  `ByVal … As Variant`, so the kind of value tells it how to read the field,
  and it returns a `Variant`: text, a `Double` or a `Boolean`. The assignment
  then converts, rounds and checks the range as every assignment does. That
  is why a number that does not fit leaves the variable alone but has passed
  the field.
- **Reading a field** (`NumberedFiles.ReadField`) reads blocks from where the
  file stands and then sets the file's position after the field and its
  delimiter, as `Line Input #` does.
- **The number of a field** (`FieldNumber`) is worked out in the library: a
  sign, digits and a full stop, an exponent after `E` or `D`, or `&H` and
  `&O` digits.
- **The binder** finds `InputValue` as it finds the others; the lookup now
  also accepts a `Function`.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `Write #1` or `Input #1` without a comma | 8/2/1 |
| `Write` or `Input` without `#` | 8/2/1 |
| `Input #1, "x"`: not a variable | 8/3/4 |
| `Input #1, A` where `A` is an array | 0/10/12 |
| A comma with no variable after it | 8/2/4 |
| `Input #` outside a procedure | 8/3/37 |

## Not checked

- `Write #1, a, , b` (an empty value in the middle) against VB6. It writes
  two commas here.
- `Spc` or `Tab` as the last part of a `Write #` list against VB6.
- A leading tab before a text field, and a line feed alone after a number,
  against VB6. Here the tab is part of the text and the line feed ends the
  number.
- A file of spaces only.
- Two threads reading fields from one number at the same time.

## Test

```powershell
powershell -NoProfile -File compiler/tests/numbered-files/fields-check.ps1 -CompilerExe <UBE.exe>
```

It builds four programs, unoptimized and optimized. One writes 21 lists with
`Write #`, and the gate compares the bytes with the bytes VB6 wrote. Three
read files the gate wrote, with the fields VB6 read from the same bytes, and
read back what `Write #` wrote. Then eight programs must stop the build with
the expected reason and location and write no output file.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/numbered-files/fields-check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 52 assertions |
| `compiler/tests/numbered-files/writing-check.ps1` and `check.ps1` | `Print #` and reading still work | Passed, 68 and 56 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate | 132 passed, 26 skipped, 4 failed |

Three of the four failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`). The fourth,
`compiler/tests/ide-context/loading-check.ps1`, fails now and then; run alone
twice against the same compiler it passed both times.
