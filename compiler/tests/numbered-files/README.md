# Reading files by number

`Open … For Input As #n`, `Close`, `Line Input #`, and the functions `EOF`,
`LOF` and `FreeFile`. Added on 2026-12-02 as the second step of "the
numbered-file statements" in `compiler/Roadmap.md`. Writing with `Output`,
`Append` and `Print #` is the second part of this document, `Write #` and
`Input #` the third, and `Binary` and `Random` files the fourth. How the
five steps were planned is in `compiler/VB6-STATEMENTS.md`.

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
- **`Access`, `Lock`, `Shared` and `Len =`** on a file open for `Input` are
  refused as an unexpected word (8/2/1) or a missing line end, and a mode
  that does not exist with 8/3/55.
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
| A mode that does not exist (`For Reading`) | 8/3/55 |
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

- **A number that is not whole** was written with a full stop and up to 17
  digits when this step was built. Since the same day it is written as VB6
  writes it, with the system's decimal sign and at most 15 digits; the record
  is `compiler/tests/number-text/README.md`.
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
| A mode that does not exist (`For Reading`) | 8/3/55 |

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

- **Large and small numbers in `Write #`** were written out in full when this
  step was built (`100000000000000000000`). Since the same day they are
  written as VB6 writes them (`1E+20`); the record is
  `compiler/tests/number-text/README.md`.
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

# Binary and Random files

`Open … For Binary`, `Open … For Random`, `Get`, `Put`, `Seek` and `Loc`.
Added on 2026-12-02 as the fifth and last step of "the numbered-file
statements".

```vb
Dim Count As Long
Open "data.bin" For Binary As #1
Put #1, , Count
Get #1, 1, Count
Close #1
```

## What it does

Checked against Visual Basic 6.00.9782 with one more probe program; every
row is what VB6 did, except where "Different from VB6" below says otherwise.

| Source | Result |
|---|---|
| `Open path For Binary As #n` | Opens the file for reading and writing at any byte. It is made when it is not there and never emptied |
| `… For Binary Access Read As #n` | The same, but `Put` is error 75 |
| `… For Binary Access Write As #n` | The same, but `Get` is error 75 |
| `Open path For Random As #n Len = length` | Opens a file of records of `length` bytes; 128 when `Len =` is left out |
| `Put #n, place, value` | Writes the bytes of the value at `place` |
| `Put #n, , value` | Writes them where the file stands |
| `Get #n, place, variable`, `Get #n, , variable` | Reads as many bytes as the variable takes |
| `Seek #n, place` | Moves the file to `place` |
| `Seek(n)` | Where the next read or write is |
| `Loc(n)` | Where the last read or write was |

A place is counted from 1. In a `Binary` file it is a byte, in a `Random`
file a record.

The bytes of a value:

| Kind | Bytes |
|---|---|
| `Byte` | 1 |
| `Integer` | 2, the lowest byte first |
| `Long` | 4, the lowest byte first |
| `Single`, `Double` | 4 and 8, as the processor holds them |
| `Boolean` | 2: 255 and 255 for `True`, 0 and 0 for `False`. Any byte that is not zero reads as `True` |
| `String` in a `Binary` file | The text and nothing else. `Get` reads as many bytes as the text in the variable has |
| `String` in a `Random` file | Two bytes that hold the length, then the text |

- **Past the end.** `Put` at a place past the end makes the file longer; the
  bytes between are zero. `Get` of bytes the file does not have gives zero
  for them, and the file then stands past them all. `EOF` is `True` when the
  file stands past its end, so it turns `True` after a `Get` that could not
  read everything it asked for, not at the last byte.
- **Records.** After a `Get` or `Put` in a `Random` file, the file stands at
  the next record whatever the value took. A value longer than a record is
  error 59; a text may be two bytes shorter than a record. The file is not
  filled up to the end of the last record.
- **`Loc`** of a `Binary` file is the last byte read or written, of a
  `Random` file the last record. For a file open for `Output` it is the
  position in blocks of 128 bytes, and for `Input` that plus one.
- **`Seek(n)`** of a file open for `Input` or `Output` is the next byte,
  counted from 1, and `Seek #n` moves such a file too.
- `Line Input #` and `Input #` read a `Binary` file; `Print #` and `Write #`
  are error 54.
- One file can be open on two numbers for `Binary`.

| While the program runs | Error |
|---|---|
| A place below 1 in `Get`, `Put` or `Seek` | 63 |
| A value that does not fit in a record | 59 |
| `Put` with `Access Read`, `Get` with `Access Write` | 75 |
| `Get` or `Put` on a file open for `Input`, `Output` or `Append` | 54 |
| `Print #` or `Write #` on a `Binary` or `Random` file | 54 |
| `Get`, `Put`, `Seek`, `Seek(n)` or `Loc(n)` on a number that is not open | 52 |
| `Len = 0` | 5 |
| `Len =` above 32767 | 6 |
| `Open … For Output` of a file that is open for `Binary` | 55 |

## Different from VB6

- **Arrays and `Type` values** cannot be read or written with `Get` and
  `Put` yet: an array is refused (0/10/12). Reading a whole file into a
  `Byte` array, which VB6 programs often do, waits for this. So do
  fixed-length strings, `Currency`, `Date` and a `Variant` that holds
  nothing (error 13).
- **Text is UTF-8.** `Put` writes a text as UTF-8 and `Get` reads as many
  bytes as the text in the variable has in UTF-8. Bytes that are not UTF-8
  are error 13, so a `String` cannot hold arbitrary bytes of a file as it
  can in VB6. This waits for the roadmap item "VB6 strings".
- **A `Variant` variable** in `Get` is read as the kind of value it holds.
- **`Open … For Input` of a file that is open for `Binary`** succeeds; VB6
  gives error 55.
- **`Access Read` and `Access Write` of a `Random` file**, `Lock` clauses and
  `Shared` are refused (8/3/55 or an unexpected word), and so is `Len =` on
  a file that is not `Random`. `Access` on `Input`, `Output` and `Append` is
  refused too.
- **`Seek` needs its `#`** as a statement; VB6 also accepts `Seek 1, 5`.
- **`Len = -1`** is error 5; VB6 accepts it.
- **`Seek(n)` and `Loc(n)` of a file open for `Append`** count from the start
  of the file. VB6 gives 1 and 0 just after the file is opened, whatever it
  holds.
- **`Get` on a file open for `Input`** is error 54 here; this was not in a
  probe.
- **An infinity and a value that is not a number** in `Get` and `Put` are not
  checked. A `Single` and a `Double` go to and from the file as their bits
  (`FloatPrimitives.TryToBits` and `TryFromBits`).
- **The place and the file number are worked out again** where the statement
  is turned into its parts, as for the other statements, and for `Get` the
  variable is worked out twice.

## How it is built

- **A file open both ways** is new in the runtime: `TryOpenForWriting` with
  `Keep` 2 opens for reading and writing, shared with others who do the
  same. The runtime keeps it as resource kind 6, which reads, writes,
  flushes, moves, measures and closes as a file
  (`bootstrap/src/NativeFileRuntime.bas`).
- **What a number is open for** is kept in the number's state cell, above
  the column: the cell is the purpose times 16,777,216 plus the column, or
  for a `Random` file plus the length of a record. `Print #` and `Write #`
  now ask for `Output` or `Append` there, and `Get` and `Put` for `Binary`
  or `Random`.
- **`Put` is a call and `Get` an assignment**, like `Print #` and `Input #`:
  `Put #n, p, v` is `PutAt n, p, v` (`PutNext n, v` without a place), and
  `Get #n, p, X` is `X = GetAt(n, p, X)` (`GetNext`). The library takes the
  value as a `Variant` and reads its kind (`SourceParser.ParseGetPut`).
- **`Seek(n)`** is parsed where an expression starts
  (`SourceParser.ParseSeekFunction`) into a call of `SeekPosition`, because
  `Seek` is a reserved word and cannot be the name of a library function.
  `Loc` is an ordinary function of the library.
- **`EOF`** of a `Binary` or `Random` file compares the position with the
  length; nothing is remembered.
- **Long writes** are sent to the runtime in parts of 32,768 bytes
  (`NumberedFiles.SendBytes`), which `Print #` of a long text needed too.

## Reported as (operation/code/reason)

| Source | Reported as |
|---|---|
| `Access Read` or `Access Write` on a `Random` file, `Access` without a word | 8/3/55 |
| `Len =` on a file that is not `Random` | 8/2/3 |
| `Get #1` or `Seek #1` without a comma | 8/2/1 |
| `Get #1, 2` or `Put #1, 2`: no variable or value | 8/2/1 |
| `Get #1, , 5`: not a variable | 8/3/4 |
| `Get` outside a procedure | 8/3/37 |

## Not checked

- `Line Input #` and `Input #` on a `Binary` file, beyond that they are
  allowed.
- A file larger than 2,147,483,647 bytes.
- Two threads using `Get` and `Put` on one number at the same time: no byte
  is lost, but each statement is a move and a read or write, so two threads
  can read or write at each other's place.
- Another program writing the file while it is open here.

## Test

```powershell
powershell -NoProfile -File compiler/tests/numbered-files/binary-check.ps1 -CompilerExe <UBE.exe>
```

It builds two programs, unoptimized and optimized. One writes every kind of
value to a `Binary` file and reads it back at given places, over the end and
past it; the other does the same with records. The gate compares the two
files they leave with the bytes VB6 wrote. Then nine programs must stop the
build with the expected reason and location and write no output file.

## Record

Verified on 2026-12-02 with a compiler built from the VB6 seed:

| Command | What it checked | Result |
|---|---|---|
| `bootstrap/tools/build-from-vb6.ps1 -Destination <folder> -Verify` | The seed builds the compiler, and the compiler rebuilds itself to the same executable twice | Passed |
| `compiler/tests/numbered-files/binary-check.ps1 -CompilerExe <UBE.exe>` | This change | Passed, 50 assertions |
| `fields-check.ps1`, `writing-check.ps1` and `check.ps1` in the same folder | The text-file statements still work | Passed, 52, 68 and 56 assertions |
| `compiler/tests/emission-cancellation/check.ps1 -CompilerExe <UBE.exe>` | The compiler's own source still builds unoptimized | Passed |
| `bootstrap/tests/self-hosting/check.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed>` | The compiler against the seed | Passed, 1012 assertions |
| `bootstrap/tools/run-gates.ps1 -CompilerExe <UBE.exe> -BootstrapExe <seed> -Output <folder>` | Every gate, among them `bootstrap/tests/file-io/check.ps1` for the changed kind checks | 134 passed, 26 skipped, 3 failed |

The three failures are the ones that failed before this work
(`bootstrap/tests/concurrent-compilation/check.ps1`,
`compiler/tests/debug-capability/check.ps1`,
`runtime/tests/managed-text/support-install-check.ps1`).
