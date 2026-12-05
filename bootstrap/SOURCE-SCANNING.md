# Source scanning

This document describes the scanner of the UBE-written compiler,
`compiler/src/SourceScanner.bas`, and its helper `Utf8.TrySequenceWidth` in
`std-lib/src/portable/Utf8.bas`. A scanner turns source text into tokens. The
document is kept in `bootstrap/` because the seed builds and tests these
modules in the gate `tests/source-scanning/`.

The diagnostic numbers below are part of the compiler's output. The source
file refers to this document for them. Do not renumber them.

The VB6 bootstrap has its own scanner, `bootstrap/src/SourceLexer.bas`. Its
limits are listed at the end.

## Input and positions

- The scanner reads a zero-based `Byte` array that holds UTF-8 text. It does
  not open files, does not change the bytes and keeps no global state.
- A token does not hold text. It holds the position of its bytes, so the
  caller must keep the byte array for as long as it uses the tokens.
- Byte offsets start at 0 in the array and count an optional byte-order mark
  (BOM) at the start.
- Lines, columns and UTF-16 offsets start at 1 after the BOM. A character that
  needs four UTF-8 bytes counts as two UTF-16 units.
- A line continuation (` _` at the end of a line) produces no newline token.
  The tokens after it keep their real line and column.
- The end token keeps the real position of the end of the text. When the last
  token before it is not a newline, a newline token of length 0 is added.

All bytes are checked first, also inside comments and strings: invalid UTF-8
(including surrogates and over-long forms), control characters other than tab
and line ends, the character 127, and a carriage return without a line feed
are rejected.

## What `TryScan` accepts

- Names of ASCII letters, digits and `_`, at most 128 characters.
- Names in square brackets with printable ASCII characters, 1 to 128 decoded
  characters; `]]` stands for one `]`.
- Numbers: decimal, `&H`, `&O` and `&` followed by octal digits; a fraction and
  an exponent on decimal numbers; the suffixes `%`, `&` and `&&` on whole
  numbers; the suffixes `!`, `#` and `@` on decimal numbers. A letter or digit
  directly after a number is an error, so the suffixes `F`, `R` and `D` are
  rejected.
- Strings in double quotes; `""` stands for one quote. UTF-8 text is allowed in
  strings and comments.
- The symbols `( ) + - * / \ ^ & = < > . , : ; % ! @ # $` and the pairs `<=`,
  `>=`, `<>` and `:=`.
- Comments that start with `'`, and `Rem` comments at the start of a
  statement.
- `#` is accepted after a name or after a comma. Anywhere else it is rejected,
  which rejects date literals and lines that start with `#`.
- `Asm` at the start of a statement is rejected.
- Characters outside ASCII are rejected outside strings and comments.

The scanner does not decide which words are keywords. The parser does that.

## Interface

```vb
SourceScanner.TryScan(ByRef Source() As Byte, ByRef Tokens() As SourceToken, _
    ByRef Count As Long, ByRef Diagnostic As ScanDiagnostic) As Boolean
```

`SourceToken` has the `Long` fields `Kind`, `ByteStart`, `ByteLength`, `Line`,
`Column`, `Utf16Start` and `Utf16Length`.

| Kind | Token |
|---:|---|
| 1 | Word |
| 2 | Name in square brackets |
| 3 | Number |
| 4 | String |
| 5 | Symbol |
| 6 | Newline |
| 7 | End of text |

Result:

- **Success.** `Tokens` is replaced by a new array with exactly the tokens,
  `Count` is their number and `Diagnostic.Code` is 0. A successful scan does
  not change `Err`.
- **Failure.** The function returns `False`, `Count` is 0, `Tokens` is not
  changed and `Diagnostic` holds the first problem. Text the scanner does not
  accept is reported this way and not through `Err`. When storage cannot be
  allocated, `Err` also keeps error 7.
- `Count` and `Diagnostic` must not be stored inside `Tokens`. Otherwise the
  old tokens cannot be kept on failure.

The module has four more public entry points, used for conditional
compilation and for expressions inside other text:

| Procedure | Purpose |
|---|---|
| `TryBeginSource` | checks the text once and gives the starting position |
| `TryReadLogicalLine` | finds the next logical line, or a whole `Asm` block, without scanning tokens |
| `TryScanRange` | scans a byte range and reports positions of the whole text |
| `TryScanSelected` | scans chosen logical lines and replaces all other text with blank lines |

## Diagnostics

`ScanDiagnostic` has the `Long` fields `Code`, `Reason`, `ByteOffset`,
`Utf16Offset`, `Line` and `Column`.

| Code | Meaning | Reason values |
|---:|---|---|
| 1 | The source is not valid text | 1 invalid UTF-8; 2 control character; 3 carriage return without line feed |
| 2 | A token is malformed | 1 quoted token not closed; 2 number; 3 line continuation; 4 character; 5 `Asm` block not closed; 6 invalid range or selection |
| 3 | An unsupported form | 1 inline assembly; 2 unsupported name, character or literal |
| 4 | A limit was exceeded | 1 source bytes; 2 token length; 3 token count; 4 name length |
| 5 | Token storage failed | 1 allocating, growing or publishing the token array |
| 6 | An internal operation failed | 1 a run-time error inside the scanner; `Err` keeps its number |
| 104 | The request was cancelled | 0 |

## Limits

| Limit | Value |
|---|---:|
| Length of one token | 4,096 UTF-16 units |
| Length of a name | 128 characters |
| Source bytes and token count | below 2,147,483,647 |

There is no smaller fixed limit on the size of the source or on the number of
tokens. Token storage grows as needed, and a failed allocation is reported
with code 5.

## The UTF-8 helper

```vb
Utf8.TrySequenceWidth(ByRef Bytes() As Byte, ByVal Offset As Long, _
    ByVal Length As Long, ByRef ByteWidth As Long, ByRef Utf16Width As Long) As Boolean
```

It checks one UTF-8 character at `Offset` inside the first `Length` bytes of a
zero-based array and gives its width in bytes and in UTF-16 units. It
allocates nothing. On `False` both widths are 0. The two width arguments must
be two different variables, and the bytes must not change during the call.

## Gates

The gate folder is `tests/source-scanning/`. What each script checks, how to
run it and the recorded results are in
[`tests/source-scanning/README.md`](tests/source-scanning/README.md). File
storage for large sources is tested in `tests/source-storage/`.

## Limits of the VB6 lexer

`bootstrap/src/SourceLexer.bas` scans source text for the bootstrap, with
fixed limits:

| Limit | Value |
|---|---:|
| Characters in one source file | 1,048,576 |
| Tokens in one source file | 65,536 |
| Characters in one token | 4,096 |
| Characters in a name | 128 |

It reports `E_LEXICAL`, `E_UNSUPPORTED`, `E_LIMIT` or `E_INTERNAL` with the
file, line and column. The parser's limits are in
[MODULE-PARSING.md](MODULE-PARSING.md).
