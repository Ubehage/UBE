# Module parsing

This document describes the parser of the UBE-written compiler,
`compiler/src/SourceParser.bas`, and its token helpers in
`compiler/src/SyntaxTokens.bas`. The parser turns the tokens of one module
into a tree of syntax nodes. The document is kept in `bootstrap/` because the
seed builds these modules. The limits of the VB6 bootstrap's own parser are
listed at the end.

The language the parser reads is defined in
[`../lang-doc/language-spec.md`](../lang-doc/language-spec.md). The source file
is the authority for the node kinds and diagnostic reasons; this document
gives the interface and the layout of a node.

## Interface

```vb
SourceParser.TryParseModule(ByRef Source() As Byte, _
    ByRef Tokens() As SourceScanner.SourceToken, ByVal TokenCount As Long, _
    ByRef Nodes() As SyntaxNode, ByRef NodeCount As Long, _
    ByRef RootNode As Long, ByRef Diagnostic As ParseDiagnostic) As Boolean
```

- `Source` is the zero-based byte array that was scanned. `Tokens` is the
  matching token array from the scanner
  ([SOURCE-SCANNING.md](SOURCE-SCANNING.md)). Neither is changed.
- The caller owns the source bytes, the tokens and the nodes, and must keep
  the three together for as long as the nodes are used. Each module needs its
  own set. The parser keeps no global state.
- The inputs and the output variables must be different variables.

Result:

- **Success.** `Nodes` is replaced by a new array, `NodeCount` is its count,
  `RootNode` is 1 and `Diagnostic.Code` is 0. A successful parse does not
  change `Err`.
- **Failure.** The function returns `False`. `NodeCount` and `RootNode` are 0
  and `Nodes` is not changed. A caller that wants to keep using the old tree
  after a failed parse must save the old count and root itself.
- A run-time error inside the parser is reported through `Diagnostic`. The
  parser does not continue after it.

## Syntax nodes

A node has a one-based number and is stored at index number minus 1. The link
value 0 means "no node". Token indexes are zero-based; -1 means "no token".

`SyntaxNode` fields: `Kind`, `Value`, `Modifier`, `IsIntrinsic`, `NameToken`,
`TypeFirstToken`, `TypeLastToken`, `FirstToken`, `LastToken`, `Parent`,
`FirstChild`, `LastChild`, `NextSibling`, `ByteStart`, `ByteLength`,
`Utf16Start`, `Utf16Length`, `Line` and `Column`. `IsIntrinsic` is `Boolean`;
all others are `Long`. A node holds no text: it refers to tokens. Positions
follow the scanner's rules for bytes, lines and UTF-16 units.

| Kind | Code | Kind | Code |
|---|---:|---|---:|
| Module | 1 | Option | 2 |
| Variable | 3 | Constant | 4 |
| Type | 5 | Field | 6 |
| Sub | 7 | Function | 8 |
| Parameter | 9 | Primitive attribute | 10 |
| Body | 11 | Array shape | 12 |
| Name | 13 | Member | 14 |
| Call | 15 | Number | 16 |
| Boolean | 17 | Unary | 18 |
| Binary | 19 | Group | 20 |
| Assignment | 21 | If | 22 |
| Then branch | 23 | Else branch | 24 |
| Do | 25 | Exit | 26 |
| GoTo | 27 | Label | 28 |
| On Error | 29 | Thread start (`CallNew`) | 30 |
| String | 31 | While | 32 |
| For | 33 | Class | 34 |
| New object | 35 | Nothing | 36 |
| SyncLock | 37 | Enum | 38 |
| Omitted argument | 39 | ReDim | 40 |
| Erase | 41 | Library (`Declare`) | 42 |
| GoSub | 43 | Return | 44 |
| On ... GoTo / GoSub | 45 | LBound / UBound | 46 |
| Empty / Null | 47 | | |

Meaning of `Value` and `Modifier` for the first kinds:

| Node | `Value` |
|---|---|
| Unary, Binary, Boolean | the token code of the operator or word |
| Exit | the code of the keyword after `Exit` |
| Call | 0 expression, 1 statement, 2 statement written with `Call` |
| If | 1 block, 2 single line |
| Do | 0 no condition, 1 `While` before the body, 2 `Until` before, 3 `While` after, 4 `Until` after |
| Array shape | 1 fixed bounds, 2 dynamic |
| On Error | 0 `GoTo 0`, 1 `Resume Next`, 2 a label |

`Modifier` holds the keyword code of the visibility or of the passing mode.
The values of the later kinds are described at their constants in the source
file.

Children are stored in the order they are evaluated:

- Call: the called name, then the arguments.
- Assignment: the destination, then the value.
- Loop with a condition: the condition, then the body, also when the condition
  is written after the body.
- `ElseIf`: an If node that is the child of the Else branch before it.
- Array shape: its bound nodes come before an initial value. A lower bound
  that is not written is a made-up Number node with `NameToken` -1, `Value` 0
  and no tokens.
- A node without tokens has `LastToken` = `FirstToken` - 1.
- Primitive attribute: `NameToken` is the role string;
  `TypeFirstToken`/`TypeLastToken` name the declaration it is written for.
- Module: `NameToken` is the quoted module name.

Names and type references are kept as written. The parser does not resolve
them.

## Token helpers

`SyntaxTokens` gives each ASCII word and symbol a code, recognises the number
forms and compares names without regard to ASCII letter case. A name in
square brackets is always a name, also when its content spells a keyword.
`DecodedIdentifierCode` is used only where a name must be compared. A quoted
module name must be an ASCII name within the length limit. Token text is not
copied to a `String` and not kept in a shared table.

## Diagnostics

`ParseDiagnostic` fields: `Code`, `Reason`, `TokenIndex`, `ByteOffset`,
`Utf16Offset`, `Line` and `Column`.

| Code | Meaning |
|---:|---|
| 2 | syntax error |
| 3 | unsupported syntax |
| 4 | a limit was exceeded |
| 5 | node storage failed, or a run-time error inside the parser |
| 104 | the request was cancelled |

`Reason` names the rule that rejected the text; the reasons are listed in the
source file. The first rejection is reported, at the token where it was found.
A storage failure reports the current token index and start-of-file
coordinates, so that no token is read through storage that may be invalid. An
empty source is a syntax error: the module header is missing.

## Limits

| Limit | Value |
|---|---:|
| Nesting depth of syntax | 48 |
| Length of one token | 4,096 UTF-16 units |
| Length of a name | 128 characters |

There is no fixed limit on source size, tokens or nodes. Storage grows with
checked `Long` counts, and when an allocation fails the earlier tree is kept.
This does not promise unlimited input or unlimited native stack. Storage for
the run-time heap and for procedure frames is described in
[Single/Double support](../compiler/FLOATING-POINT.md).

## Limits of the VB6 parser

`bootstrap/src/SourceParser.bas` parses for the bootstrap. Its limits are its
own and differ from the ones above:

| Limit | Value |
|---|---:|
| Nodes in one module | 65,536 |
| Tokens in one module | 65,536 |
| Tokens in the whole project | 524,288 |
| Nesting depth of syntax | 64 |
| Characters in one token | 4,096 |

The node storage of the whole project has no fixed limit; it doubles as
needed. The gate for this parser is
[`tests/source-parsing/`](tests/source-parsing/README.md).

## Verification

The gate that tested the UBE-written parser was
`tests/module-parsing/check.ps1`. The folder `tests/module-parsing/` was
removed from the repository after the run below, and no newer run of an
equivalent gate is recorded here.

- `tests/module-parsing/check.ps1` passed 19 cases at O0/O2 with 4,420
  numbered assertions. Its input included the real sources of SourceScanner,
  SyntaxTokens, SourceParser, Utf8, BufferPrimitives and FileBytes. It checked
  that every node is reached, links, spans, precedence, argument order,
  malformed input and that the old tree is kept after a failure. A changed
  input (addition replaced by subtraction) failed exactly at operator
  assertion 429. Evidence is
  `ube module parsing c1842f4e-0926-4ae8-acba-73da249ad277`.
- The separate token gate covered 929 tokens, 138 reserved words, six
  contextual words and 13 decoded comparisons at O0/O2, with negative control
  2.
- The production modules compiled alone did not need the stack-probe helper.

The parser has changed since that run. Today it is used by every gate that
builds the compiler, and directly by gates such as
`tests/declaration-binding/check.ps1` and `tests/semantic-storage/check.ps1`.
