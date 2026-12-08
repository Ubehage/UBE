# Gate "pass dumps" (Target-Design 9.3), VB6 build: the seed's /dump:* output of small
# sources equals the expected text. It starts with /dump:tokens, which shows P1 (how each
# file's bytes became text) and P3 (its tokens, 6.3): the decoding rule (UTF-8 with and
# without a mark, a code page the project declares, the system's code page); every token
# form; the rules measured in VB6 that the scanner keeps: a comment ending in " _" goes
# on (S2), letters outside ASCII in names (S7), D as an exponent letter (S11), operator
# words without spaces (E8), # as a date only when the text to the next # reads as one;
# Rem after Then and after a colon; [names] and the ! operator; an Asm block and a
# program's own Asm without End Asm (6.3). Each later dump adds its cases here.
#
# The expected text is written here with each non-ASCII character as [char], because
# Windows PowerShell reads this file in the ANSI code page.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'pass-dumps'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$system = [Text.Encoding]::Default.CodePage

# Writes a project Case.UBE listing the files in a new folder for the case, writes each file
# (a name and its bytes), runs /dump:<Dump> and compares the output with the expected lines.
# With -Diagnostics the run must end with exit code 1 and report exactly those diagnostics
# ("UBEnnnn(line,column)", in order); without it, with exit code 0.
function Test-Dump([string]$Name, [hashtable]$Files, [string[]]$Expected, [string]$CodePage = '', [string]$Dump = 'tokens', [string[]]$Diagnostics = @()) {
    $caseFolder = Join-Path $root "work\$Name"
    $null = New-Item -ItemType Directory -Path $caseFolder -Force
    $lines = @('UBE-Project 1', "Name = `"Case`"", 'Kind = "Exe"', 'Startup = "Main"')
    if ($CodePage) { $lines += "CodePage = `"$CodePage`"" }
    foreach ($file in ($Files.Keys | Sort-Object)) {
        $lines += "Source = `"$file`""
        [IO.File]::WriteAllBytes((Join-Path $caseFolder $file), [byte[]]$Files[$file])
    }
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.UBE'), (($lines -join "`r`n") + "`r`n"), $utf8)
    $run = Invoke-Program -Path $exe -Arguments @((Join-Path $caseFolder 'Case.UBE'), "/dump:$Dump") -WorkingDirectory $caseFolder
    $got = @(($run.Output -replace "`r`n", "`n").TrimEnd("`n").Split("`n"))
    $found = @([regex]::Matches($run.Error, '\((\d+),(\d+)\): error UBE(\d+): ') | ForEach-Object { "UBE$($_.Groups[3].Value)($($_.Groups[1].Value),$($_.Groups[2].Value))" })
    $exitCode = 0
    if ($Diagnostics.Count -gt 0) { $exitCode = 1 }
    $ok = (-not $run.TimedOut) -and $run.ExitCode -eq $exitCode -and (($found -join ' ') -eq ($Diagnostics -join ' ')) -and (($got -join "`n") -eq ($Expected -join "`n"))
    $detail = ''
    if (-not $ok) {
        for ($index = 0; $index -lt [Math]::Max($got.Count, $Expected.Count); $index++) {
            $a = if ($index -lt $Expected.Count) { $Expected[$index] } else { '(none)' }
            $b = if ($index -lt $got.Count) { $got[$index] } else { '(none)' }
            if ($a -ne $b) { $detail = "first difference at line $($index + 1): expected '$a', got '$b'`n"; break }
        }
        $detail += Format-Run $run
    }
    Test-Check $ok "/dump:$Dump $Name" $detail
}
# Text as UTF-8 bytes, lines joined by CR LF.
function Get-Utf8([string[]]$Lines) { return $utf8.GetBytes((($Lines -join "`r`n") + "`r`n")) }

Test-Dump 'basic' @{ 'A.bas' = (Get-Utf8 @('Attribute VB_Name = "A"', 'Sub Main()', '    x = (a)Mod(2)', 'End Sub')) } @(
    '== A.bas (UTF-8)',
    '1:1 Word(Attribute) Attribute', '1:11 Word VB_Name', '1:19 Symbol =', '1:21 String "A"', '1:24 LineEnd \r\n',
    '2:1 Word(Sub) Sub', '2:5 Word Main', '2:9 Symbol (', '2:10 Symbol )', '2:11 LineEnd \r\n',
    '3:5 Word x', '3:7 Symbol =', '3:9 Symbol (', '3:10 Word a', '3:11 Symbol )', '3:12 Word(Mod) Mod', '3:15 Symbol (', '3:16 Number 2', '3:17 Symbol )', '3:18 LineEnd \r\n',
    '4:1 Word(End) End', '4:5 Word(Sub) Sub', '4:8 LineEnd \r\n')

Test-Dump 'comments' @{ 'C.bas' = (Get-Utf8 @("x = 1 ' a _", 'x = 2', 'y = 1 + _', '    2', 'Rem note', 'If c Then Rem r', 'a = 1: Rem b')) } @(
    '== C.bas (UTF-8)',
    '1:1 Word x', '1:3 Symbol =', '1:5 Number 1', "1:7 Comment ' a _\r\nx = 2", '2:6 LineEnd \r\n',
    '3:1 Word y', '3:3 Symbol =', '3:5 Number 1', '3:7 Symbol +', '3:9 Continuation _\r\n', '4:5 Number 2', '4:6 LineEnd \r\n',
    '5:1 Comment Rem note', '5:9 LineEnd \r\n',
    '6:1 Word(If) If', '6:4 Word c', '6:6 Word(Then) Then', '6:11 Comment Rem r', '6:16 LineEnd \r\n',
    '7:1 Word a', '7:3 Symbol =', '7:5 Number 1', '7:6 Colon :', '7:8 Comment Rem b', '7:13 LineEnd \r\n')

$cafe = 'caf' + [char]0xE9 + '%'
Test-Dump 'literals' @{ 'L.bas' = (Get-Utf8 @("a$ = &HFF& + 1D5 + 2.5e-1! + .5# + 7&& + $cafe", 'Put #1, , #1/1/2000#', 'v = r!Name + [Error]', 'F x:=1, y <> 2', 'k = "say ""hi"""')) } @(
    '== L.bas (UTF-8)',
    '1:1 Word a$', '1:4 Symbol =', '1:6 Number &HFF&', '1:12 Symbol +', '1:14 Number 1D5', '1:18 Symbol +', '1:20 Number 2.5e-1!', '1:28 Symbol +',
    '1:30 Number .5#', '1:34 Symbol +', '1:36 Number 7&&', '1:40 Symbol +', "1:42 Word $cafe", '1:47 LineEnd \r\n',
    '2:1 Word(Put) Put', '2:5 Symbol #', '2:6 Number 1', '2:7 Symbol ,', '2:9 Symbol ,', '2:11 Date #1/1/2000#', '2:21 LineEnd \r\n',
    '3:1 Word v', '3:3 Symbol =', '3:5 Word r', '3:6 Symbol !', '3:7 Word(Name) Name', '3:12 Symbol +', '3:14 Word [Error]', '3:21 LineEnd \r\n',
    '4:1 Word F', '4:3 Word x', '4:4 Symbol :=', '4:6 Number 1', '4:7 Symbol ,', '4:9 Word y', '4:11 Symbol <>', '4:14 Number 2', '4:15 LineEnd \r\n',
    '5:1 Word k', '5:3 Symbol =', '5:5 String "say ""hi"""', '5:17 LineEnd \r\n')

Test-Dump 'asm' @{ 'M.bas' = (Get-Utf8 @('Sub F()', '    Asm', '        mov eax, 1', '    End Asm', 'End Sub', 'Sub G()', '    Asm', 'End Sub')) } @(
    '== M.bas (UTF-8)',
    '1:1 Word(Sub) Sub', '1:5 Word F', '1:6 Symbol (', '1:7 Symbol )', '1:8 LineEnd \r\n',
    '2:5 Word(Asm) Asm', '2:8 LineEnd \r\n', '3:1 AsmText         mov eax, 1\r\n',
    '4:5 Word(End) End', '4:9 Word(Asm) Asm', '4:12 LineEnd \r\n',
    '5:1 Word(End) End', '5:5 Word(Sub) Sub', '5:8 LineEnd \r\n',
    '6:1 Word(Sub) Sub', '6:5 Word G', '6:6 Symbol (', '6:7 Symbol )', '6:8 LineEnd \r\n',
    '7:5 Word(Asm) Asm', '7:8 LineEnd \r\n',
    '8:1 Word(End) End', '8:5 Word(Sub) Sub', '8:8 LineEnd \r\n')

# P1: a mark, the system's code page for bytes that are not UTF-8, a declared code page, LF
# lines. In code page 1252 E6 is a; in 1253 E1 is alpha.
$marked = [byte[]](@(0xEF, 0xBB, 0xBF) + (Get-Utf8 @('Dim b')))
$ansi = [byte[]]@(0x44, 0x69, 0x6D, 0x20, 0xE6, 0x0A)
$systemLetter = [Text.Encoding]::GetEncoding($system).GetString([byte[]]@(0xE6))
Test-Dump 'encodings' @{ 'E1.bas' = $marked; 'E2.bas' = $ansi } @(
    '== E1.bas (UTF-8 with a mark)', '1:1 Word(Dim) Dim', '1:5 Word b', '1:6 LineEnd \r\n',
    "== E2.bas (code page $system (system))", '1:1 Word(Dim) Dim', "1:5 Word $systemLetter", '1:6 LineEnd \n')
Test-Dump 'declared' @{ 'G.bas' = [byte[]]@(0x44, 0x69, 0x6D, 0x20, 0xE1, 0x0D, 0x0A) } @(
    '== G.bas (code page 1253 (declared))', '1:1 Word(Dim) Dim', ('1:5 Word ' + [char]0x3B1), '1:6 LineEnd \r\n') -CodePage '1253'

# /dump:syntax (P4): expressions (E7, E12, Not), calls with and without brackets, named,
# left-out and ByVal arguments, a Print list; one-line and block If, Select Case, For with
# "Next j, i", Do, With; a class file's head and every module-level declaration; the file
# statements, On Error, Resume, ReDim of a member of an index, Erase, RaiseEvent, LSet.
$syntaxXbas = @'
Sub Main()
    x = 2 ^ -1 ^ 2
    y = 1 = 1 = 1
    z = a + Not b = c And d
    Foo (1), 2
    Bar.Baz x:=1, , ByVal y
    Debug.Print a; b,
End Sub
'@
$syntaxBbas = @'
Sub S()
    If a Then b = 1 Else c
    If a Then
        x
    ElseIf b Then
    Else
    End If
    Select Case v
    Case 1, 2 To 3, Is > 4
    Case Else
    End Select
    For i = 1 To 2: For j = 1 To 3
    Next j, i
    Do While a
    Loop
    With o
        .p = !q
    End With
10  GoTo 10
End Sub
'@
$syntaxDcls = @'
VERSION 1.0 CLASS
BEGIN
  MultiUse = -1  'True
END
Attribute VB_Name = "C"
Option Explicit
Private Type T
    If As Long
    a(1 To 2) As String * 5
End Type
Public Enum E
    One = 1
    Two
End Enum
Private Declare Function F Lib "k" Alias "G" (ByVal p As Long, Optional q As Variant = 1) As Long
Public Event Changed(ByVal n As Long)
DefInt A-C, X
Implements IFoo
Dim WithEvents w As Form1, v(3) As Long
Public Const K As Long = 1, L = 2
Sub T()
    On Error GoTo 0
    On Error Resume Next
    Resume Next
    Open p For Binary Access Read Write Lock Write As #1 Len = 4
    Print #1, "a"; Tab(2); Spc(3)
    Get #1, , r
    Line Input #1, s
    Close #1, #2
    Name a As b
    ReDim Preserve r.q(0).w(1 To 3)
    Erase m, n
    RaiseEvent Changed(1)
    LSet r = q
End Sub
'@
$syntaxExpected = @'
== B.bas
Module 1:1
  Procedure(Sub) 1:1
    Name 1:5 S
    Parameters 1:6 ()
    none
    Block 1:8
      If(OneLine) 2:5
        Name 2:8 a
        Block 2:15
          Assignment 2:15
            Name 2:15 b
            Literal 2:19 1
        Else 2:21
          Block 2:26
            Call 2:26
              Name 2:26 c
      If 3:5
        Name 3:8 a
        Block 3:14
          Call 4:9
            Name 4:9 x
        ElseIf 5:5
          Name 5:12 b
          Block 5:18 \r\n
        Else 6:5
          Block 6:9 \r\n
      Select 8:5
        Name 8:17 v
        Case 9:5
          CaseTest 9:10
            Literal 9:10 1
          CaseTest(Range) 9:13
            Literal 9:13 2
            Literal 9:18 3
          CaseTest(Is >) 9:21
            Literal 9:26 4
          Block 9:27 \r\n
        Case(Else) 10:5
          Block 10:14 \r\n
      For(SharedNext) 12:5
        Name 12:9 i
        Literal 12:13 1
        Literal 12:18 2
        none
        Block 12:19
          For 12:21
            Name 12:25 j
            Literal 12:29 1
            Literal 12:34 3
            none
            Block 12:35 \r\n
            Next 13:5
              Name 13:10 j
              Name 13:13 i
        none
      Do(While first) 14:5
        Name 14:14 a
        Block 14:15 \r\n
        none
      With 16:5
        Name 16:10 o
        Block 16:11
          Assignment 17:9
            Member(With) 17:9
              none
              Name 17:10 p
            Member(! With) 17:14
              none
              Name 17:15 q
      Label 19:1 10
      GoTo 19:5
        Label 19:10 10
== D.cls
Module 1:1
  Header 1:1 VERSION 1.0 CLASS\r\nBEGIN\r\n  MultiUse = -1  'True\r\nEND
  Attribute 5:1
    TypeName 5:11 VB_Name
    Literal 5:21 "C"
  Option(Explicit) 6:1
    none
  Type(Private) 7:1
    Name 7:14 T
    Variable 8:5
      Name 8:5 If
      none
      AsType 8:8
        TypeName 8:11 Long
        none
        none
    Variable 9:5
      Name 9:5 a
      Bounds 9:6
        Bound 9:7
          Literal 9:7 1
          Literal 9:12 2
      AsType 9:15
        TypeName 9:18 String
        Literal 9:27 5
        none
  Enum(Public) 11:1
    Name 11:13 E
    EnumMember 12:5
      Name 12:5 One
      Literal 12:11 1
    EnumMember 13:5
      Name 13:5 Two
      none
  Declare(Function Private) 15:1
    Name 15:26 F
    Literal 15:32 "k"
    Literal 15:42 "G"
    Parameters 15:46
      Parameter(ByVal) 15:47
        Name 15:53 p
        AsType 15:55
          TypeName 15:58 Long
          none
          none
        none
      Parameter(Optional) 15:64
        Name 15:73 q
        AsType 15:75
          TypeName 15:78 Variant
          none
          none
        Literal 15:88 1
    AsType 15:91
      TypeName 15:94 Long
      none
      none
  Event 16:1
    Name 16:14 Changed
    Parameters 16:21
      Parameter(ByVal) 16:22
        Name 16:28 n
        AsType 16:30
          TypeName 16:33 Long
          none
          none
        none
  DefType(DefInt) 17:1
    LetterRange 17:8 A-C
    LetterRange 17:13 X
  Implements 18:1
    TypeName 18:12 IFoo
  Variables(Dim WithEvents) 19:1
    Variable 19:16
      Name 19:16 w
      none
      AsType 19:18
        TypeName 19:21 Form1
        none
        none
    Variable 19:28
      Name 19:28 v
      Bounds 19:29
        Bound 19:30
          none
          Literal 19:30 3
      AsType 19:33
        TypeName 19:36 Long
        none
        none
  Const(Public) 20:1
    ConstItem 20:14
      Name 20:14 K
      AsType 20:16
        TypeName 20:19 Long
        none
        none
      Literal 20:26 1
    ConstItem 20:29
      Name 20:29 L
      none
      Literal 20:33 2
  Procedure(Sub) 21:1
    Name 21:5 T
    Parameters 21:6 ()
    none
    Block 21:8
      OnError(GoTo) 22:5
        Label 22:19 0
      OnError(Resume Next) 23:5
        none
      Resume(Next) 24:5
        none
      Open 25:5
        Name 25:10 p
        TypeName 25:16 Binary
        TypeName 25:30 Read Write
        TypeName 25:41 Lock Write
        Literal 25:56 1
        Literal 25:64 4
      PrintFile(Print) 26:5
        Literal 26:12 1
        OutputList 26:15
          OutputItem(;) 26:15
            Literal 26:15 "a"
          OutputItem(;) 26:20
            Tab 26:20
              Literal 26:24 2
          OutputItem 26:28
            Spc 26:28
              Literal 26:32 3
      GetPut(Get) 27:5
        Literal 27:10 1
        none
        Name 27:15 r
      LineInput 28:5
        Literal 28:17 1
        Name 28:20 s
      Close 29:5
        Literal 29:12 1
        Literal 29:16 2
      Rename 30:5
        Name 30:10 a
        Name 30:15 b
      ReDim(Preserve) 31:5
        ReDimItem 31:20
          Member 31:20
            Index 31:20
              Member 31:20
                Name 31:20 r
                Name 31:22 q
              Argument 31:24
                none
                Literal 31:24 0
            Name 31:27 w
          Bounds 31:28
            Bound 31:29
              Literal 31:29 1
              Literal 31:34 3
          none
      Erase 32:5
        Name 32:11 m
        Name 32:14 n
      RaiseEvent 33:5
        Name 33:16 Changed
        Argument 33:24
          none
          Literal 33:24 1
      Assignment(LSet) 34:5
        Name 34:10 r
        Name 34:14 q
== X.bas
Module 1:1
  Procedure(Sub) 1:1
    Name 1:5 Main
    Parameters 1:9 ()
    none
    Block 1:11
      Assignment 2:5
        Name 2:5 x
        Binary(^) 2:9
          Literal 2:9 2
          Unary(-) 2:13
            Binary(^) 2:14
              Literal 2:14 1
              Literal 2:18 2
      Assignment 3:5
        Name 3:5 y
        Binary(=) 3:9
          Binary(=) 3:9
            Literal 3:9 1
            Literal 3:13 1
          Literal 3:17 1
      Assignment 4:5
        Name 4:5 z
        Binary(And) 4:9
          Binary(+) 4:9
            Name 4:9 a
            Unary(Not) 4:13
              Binary(=) 4:17
                Name 4:17 b
                Name 4:21 c
          Name 4:27 d
      Call 5:5
        Name 5:5 Foo
        Argument 5:9
          none
          Parenthesis 5:9
            Literal 5:10 1
        Argument 5:14
          none
          Literal 5:14 2
      Call 6:5
        Member 6:5
          Name 6:5 Bar
          Name 6:9 Baz
        Argument(Named) 6:13
          Name 6:13 x
          Literal 6:16 1
        MissingArgument 6:19
        Argument(ByVal) 6:21
          none
          Name 6:27 y
      Call(Print) 7:5
        Member 7:5
          Name 7:5 Debug
          Name 7:11 Print
        OutputList 7:17
          OutputItem(;) 7:17
            Name 7:17 a
          OutputItem(,) 7:20
            Name 7:20 b
'@
Test-Dump 'syntax' @{ 'B.bas' = (Get-Utf8 ($syntaxBbas -split "`r?`n")); 'D.cls' = (Get-Utf8 ($syntaxDcls -split "`r?`n")); 'X.bas' = (Get-Utf8 ($syntaxXbas -split "`r?`n")) } ($syntaxExpected -split "`r?`n") -Dump 'syntax'

# /dump:syntax, the UBE additions (4c): an Asm block and a program's own Asm, SyncLock as a
# block and a program's own SyncLock, CallNew as a statement and a value, Exit Loop; an Asm
# Function with an Attribute line; an Intrinsic Function; a Native Type with options, a
# field, a function, Operator + and &=, Convert and Literal; As List Of Long.
$additions = @'
Sub P()
    Asm
        mov rax, 1
    End Asm
    Asm x
    SyncLock o
        n = n + 1
    End SyncLock
    SyncLock
    CallNew Work(1)
    t = CallNew Work(2)
    Do
        Exit Loop
    Loop
End Sub
Public Asm Function Add(ByVal a As LongLong, ByVal b As LongLong) As LongLong
    Attribute Add.UBE_Unwind = "none"
    lea rax, [rcx+rdx]
    ret
End Function
Intrinsic Function Peek(ByVal p As LongPtr) As Long
    Attribute Peek.UBE_Intrinsic = "load"
End Function
Public Native Type Fixed16
    Option Bits 16
    Option Element
    Private Raw As Integer
    Public Function Value() As Long
        Value = Raw
    End Function
    Operator + Plus(ByVal a As Fixed16, ByVal b As Fixed16) As Fixed16
        Exit Operator
    End Operator
    Operator &= Join(ByVal b As Fixed16) As Fixed16
    End Operator
    Convert ToLong(ByVal v As Fixed16) As Long
        Exit Convert
    End Convert
    Literal
        Zero As Fixed16 = 0
    End Literal
End Type
Dim l As List Of Long
'@
$additionsExpected = @'
== U.bas
Module 1:1
  Procedure(Sub) 1:1
    Name 1:5 P
    Parameters 1:6 ()
    none
    Block 1:8
      AsmBlock 2:5
        AsmText 3:1         mov rax, 1\r\n
      Call 5:5
        Name 5:5 Asm
        Argument 5:9
          none
          Name 5:9 x
      SyncLock 6:5
        Name 6:14 o
        Block 6:15
          Assignment 7:9
            Name 7:9 n
            Binary(+) 7:13
              Name 7:13 n
              Literal 7:17 1
      Call 9:5
        Name 9:5 SyncLock
      CallNew 10:5
        Index 10:13
          Name 10:13 Work
          Argument 10:18
            none
            Literal 10:18 1
      Assignment 11:5
        Name 11:5 t
        CallNew 11:9
          Index 11:17
            Name 11:17 Work
            Argument 11:22
              none
              Literal 11:22 2
      Do 12:5
        none
        Block 12:7
          Exit(Loop) 13:9 Exit Loop
        none
  Procedure(Function Public Asm) 16:1
    Name 16:21 Add
    Parameters 16:24
      Parameter(ByVal) 16:25
        Name 16:31 a
        AsType 16:33
          TypeName 16:36 LongLong
          none
          none
        none
      Parameter(ByVal) 16:46
        Name 16:52 b
        AsType 16:54
          TypeName 16:57 LongLong
          none
          none
        none
    AsType 16:67
      TypeName 16:70 LongLong
      none
      none
    Block 16:78
      Attribute 17:5
        TypeName 17:15 Add.UBE_Unwind
        Literal 17:32 "none"
      AsmText 18:1     lea rax, [rcx+rdx]\r\n    ret\r\n
  Procedure(Function Intrinsic) 21:1
    Name 21:20 Peek
    Parameters 21:24
      Parameter(ByVal) 21:25
        Name 21:31 p
        AsType 21:33
          TypeName 21:36 LongPtr
          none
          none
        none
    AsType 21:45
      TypeName 21:48 Long
      none
      none
    Block 21:52
      Attribute 22:5
        TypeName 22:15 Peek.UBE_Intrinsic
        Literal 22:36 "load"
  NativeType(Public) 24:1
    Name 24:20 Fixed16
    NativeOption(Bits) 25:5
      Literal 25:17 16
    NativeOption(Element) 26:5
      none
    Variables(Private) 27:5
      Variable 27:13
        Name 27:13 Raw
        none
        AsType 27:17
          TypeName 27:20 Integer
          none
          none
    Procedure(Function Public) 28:5
      Name 28:21 Value
      Parameters 28:26 ()
      AsType 28:29
        TypeName 28:32 Long
        none
        none
      Block 28:36
        Assignment 29:9
          Name 29:9 Value
          Name 29:17 Raw
    Operator 31:5
      OperatorSymbol 31:14 +
      Name 31:16 Plus
      Parameters 31:20
        Parameter(ByVal) 31:21
          Name 31:27 a
          AsType 31:29
            TypeName 31:32 Fixed16
            none
            none
          none
        Parameter(ByVal) 31:41
          Name 31:47 b
          AsType 31:49
            TypeName 31:52 Fixed16
            none
            none
          none
      AsType 31:61
        TypeName 31:64 Fixed16
        none
        none
      Block 31:71
        Exit(Operator) 32:9 Exit Operator
    Operator 34:5
      OperatorSymbol 34:14 &=
      Name 34:17 Join
      Parameters 34:21
        Parameter(ByVal) 34:22
          Name 34:28 b
          AsType 34:30
            TypeName 34:33 Fixed16
            none
            none
          none
      AsType 34:42
        TypeName 34:45 Fixed16
        none
        none
      Block 34:52 \r\n
    Procedure(Convert) 36:5
      Name 36:13 ToLong
      Parameters 36:19
        Parameter(ByVal) 36:20
          Name 36:26 v
          AsType 36:28
            TypeName 36:31 Fixed16
            none
            none
          none
      AsType 36:40
        TypeName 36:43 Long
        none
        none
      Block 36:47
        Exit(Convert) 37:9 Exit Convert
    LiteralBlock 39:5
      LiteralItem 40:9
        Name 40:9 Zero
        AsType 40:14
          TypeName 40:17 Fixed16
          none
          none
        Literal 40:27 0
  Variables(Dim) 43:1
    Variable 43:5
      Name 43:5 l
      none
      AsType 43:7
        TypeName 43:10 List
        none
        TypeName 43:18 Long
'@
Test-Dump 'additions' @{ 'U.bas' = (Get-Utf8 ($additions.TrimEnd() -split "`r?`n")) } ($additionsExpected -split "`r?`n") -Dump 'syntax'

# /dump:symbols (P5 and P6, 6.6, 6.7, 6.10): every kind of symbol a file declares, in the order of the
# source, under its owner: a module named by Attribute VB_Name and a class named by its
# file; variables (WithEvents too), a constant, a Type with its members, an Enum with its
# members, a Declare and an Event with their parameters; a Function's parameters, and its
# locals and labels wherever they stand (Static inside an If, a Const in an Else, a label
# in a Do in a For, a line number); Property Get and Let of one name; a Native Type with a
# field, a function with a local, an Operator, a Convert and a named literal. P6 adds each
# one's type, the record's and the native type's size and alignment (Option Bits 16: 2
# bytes), the fields' offsets and the values of the constants, members and the Optional
# default. The named literal of the native type is not built yet (UBE4001): its value needs
# the native type's own conversion.
$symbolsSbas = @'
Attribute VB_Name = "Shapes"
Option Explicit
Public Count As Long, Names() As String
Private Const Limit As Long = 10
Private Type Point
    X As Long
    Y As Long
End Type
Public Enum Colour
    Red
    Green = 2
End Enum
Private Declare Function Beep Lib "kernel32" (ByVal Hz As Long, ByVal Ms As Long) As Long
Public Function Area(ByVal W As Long, Optional H As Long = 1) As Long
    Dim A As Long
    If W > 0 Then
        Static Calls As Long
    Else
        Const Zero = 0
    End If
    For A = 1 To 2
        Do
Again:
        Loop
    Next
10  Area = W * H
End Function
Property Get Size() As Long
End Property
Property Let Size(ByVal V As Long)
End Property
Public Native Type Fixed16
    Option Bits 16
    Private Raw As Integer
    Public Function Value() As Long
        Dim T As Long
    End Function
    Operator + Plus(ByVal A As Fixed16, ByVal B As Fixed16) As Fixed16
    End Operator
    Convert ToLong(ByVal V As Fixed16) As Long
    End Convert
    Literal
        Zero As Fixed16 = 0
    End Literal
End Type
'@
$symbolsCcls = @'
Public Event Changed(ByVal N As Long)
Private WithEvents Other As C
Sub Raise()
End Sub
'@
$symbolsExpected = @'
== C.cls
Class C (file name)
  Event Changed 1:14
    Parameter(ByVal) N 1:28 As Long
  Variable(Private WithEvents) Other 2:20 As C
  Procedure(Sub) Raise 3:5
== S.bas
Module Shapes 1:21
  Variable(Public) Count 3:8 As Long
  Variable(Public) Names 3:23 As String()
  Constant(Private) Limit 4:15 As Long = Long 10 bits=0000000A
  RecordType(Private) Point 5:14 size 8 align 4
    Field X 6:5 As Long offset 0
    Field Y 7:5 As Long offset 4
  EnumType(Public) Colour 9:13
    EnumMember Red 10:5 As Colour = Long 0 bits=00000000
    EnumMember Green 11:5 As Colour = Long 2 bits=00000002
  Declare(Function Private) Beep 13:26 As Long
    Parameter(ByVal) Hz 13:53 As Long
    Parameter(ByVal) Ms 13:71 As Long
  Procedure(Function Public) Area 14:17 As Long
    Parameter(ByVal) W 14:28 As Long
    Parameter(Optional) H 14:48 As Long = Long 1 bits=00000001
    Variable(Dim) A 15:9 As Long
    Variable(Static) Calls 17:16 As Long
    Constant Zero 19:15 As Integer = Integer 0 bits=0000
    Label Again 23:1
    Label 10 26:1
  Property(Get) Size 28:14 As Long
  Property(Let) Size 30:14
    Parameter(ByVal) V 30:25 As Long
  NativeType(Public) Fixed16 32:20 size 2 align 2
    Field(Private) Raw 34:13 As Integer
    Procedure(Function Public) Value 35:21 As Long
      Variable(Dim) T 36:13 As Long
    Operator Plus 38:16 As Fixed16
      Parameter(ByVal) A 38:27 As Fixed16
      Parameter(ByVal) B 38:47 As Fixed16
    Convert ToLong 40:13 As Long
      Parameter(ByVal) V 40:26 As Fixed16
    Constant Zero 43:9 As Fixed16
'@
# The layout of P6 (7.6, the x64 C layout; 3.16): each field at a multiple of its alignment,
# the size rounded up to the largest alignment; String * 3 is 6 bytes aligned to 2; a fixed
# array of records holds its elements one after another; a Variant's size is not known
# while the library has no block for it, nor that of its record; Option Size 12 is 12
# bytes aligned to 4; Option Bits 40 is 5 bytes rounded up to 8, Option Bits 200 25 bytes
# rounded up to 32 (16 at a time); Option Align 16 raises a 4-byte native type to 16.
$layout = @'
Attribute VB_Name = "L"
Private Type A
    B As Byte
    D As Double
    S As String * 3
    I As Integer
End Type
Private Type N
    X As Byte
    Arr(1 To 3) As A
    L As Long
End Type
Private Type V
    X As Long
    Y As Variant
End Type
Public Native Type Size12
    Option Size 12
End Type
Public Native Type Bits40
    Option Bits 40
End Type
Public Native Type Bits200
    Option Bits 200
End Type
Public Native Type Aligned
    Option Align 16
    Private Raw As Long
End Type
'@
Test-Dump 'layout' @{ 'L.bas' = (Get-Utf8 ($layout.TrimEnd() -split "`r?`n")) } @(
    '== L.bas',
    'Module L 1:21',
    '  RecordType(Private) A 2:14 size 24 align 8',
    '    Field B 3:5 As Byte offset 0',
    '    Field D 4:5 As Double offset 8',
    '    Field S 5:5 As String * 3 offset 16',
    '    Field I 6:5 As Integer offset 22',
    '  RecordType(Private) N 8:14 size 88 align 8',
    '    Field X 9:5 As Byte offset 0',
    '    Field Arr 10:5 As A(1 To 3) offset 8',
    '    Field L 11:5 As Long offset 80',
    '  RecordType(Private) V 13:14 size ?',
    '    Field X 14:5 As Long offset 0',
    '    Field Y 15:5 As Variant',
    '  NativeType(Public) Size12 17:20 size 12 align 4',
    '  NativeType(Public) Bits40 20:20 size 8 align 8',
    '  NativeType(Public) Bits200 23:20 size 32 align 16',
    '  NativeType(Public) Aligned 26:20 size 16 align 16',
    '    Field(Private) Raw 28:13 As Long offset 0') -Dump 'symbols'
Test-Dump 'symbols' @{ 'S.bas' = (Get-Utf8 ($symbolsSbas -split "`r?`n")); 'C.cls' = (Get-Utf8 ($symbolsCcls -split "`r?`n")) } ($symbolsExpected -split "`r?`n") -Dump 'symbols' -Diagnostics @('UBE4001(43,27)')

# P2 (6.3): each directive line one Directive token, the left-out part one InactiveText
# token, and the open string inside it not reported (exit code 0).
Test-Dump 'directives' @{ 'D.bas' = (Get-Utf8 @('#Const A = 1', '#If A Then', 'x = 1', '#Else', 'y = "open', '#End If')) } @(
    '== D.bas (UTF-8)',
    '1:1 Directive #Const A = 1', '1:13 LineEnd \r\n', '2:1 Directive #If A Then', '2:11 LineEnd \r\n',
    '3:1 Word x', '3:3 Symbol =', '3:5 Number 1', '3:6 LineEnd \r\n', '4:1 Directive #Else', '4:6 LineEnd \r\n',
    '5:1 InactiveText y = "open\r\n', '6:1 Directive #End If', '6:8 LineEnd \r\n')
# /dump:bound (P7, 6.11): names point to their symbols (a field, a constant, an enum member,
# a label), each implicit conversion is a Convert node with its method, each operator names
# its rule (Wide64: worked out in 64 bits), a negated constant is folded, a left-out
# Optional argument is Missing, the extra arguments of a ParamArray are converted to
# Variant, the object of a With is named under each of its members, and a VB6 library name
# the library does not have yet (Len) is NotBuilt.
$bound = @'
Attribute VB_Name = "B"
Option Explicit
Private Type R
    X As Integer
End Type
Private Const C As Long = 2
Private Enum E
    One = 1
End Enum

Function F(ByVal A As Long, Optional ByVal B As Long = 3) As Double
    F = A / B
End Function

Sub P(Q As Integer, ParamArray More() As Variant)
End Sub

Sub Main()
    Dim I As Integer, L As Long, Rec As R, D As Double, S As String
    L = I + C
    D = F(L)
    Rec.X = -1
    If L > One Then I = 2 Else Exit Sub
    For I = 1 To 3 Step 2
        L = L * 2
    Next
    Select Case L
    Case 1, 2 To 3, Is > 4
    Case Else
        GoTo 10
    End Select
    With Rec
        .X = 4
    End With
    P I, 1, "a"
10  S = Len(S)
End Sub
'@
Test-Dump 'bound' @{ 'B.bas' = (Get-Utf8 ($bound -split "`r?`n")) } (@'
== B.bas
Function F 11:10
  Block 11:68
    Assign(Let) 12:5
      Result F As Double 12:5
      Binary(Divide) As Double 12:9
        Convert(Exact) As Double 12:9
          Variable A As Long 12:9
        Convert(Exact) As Double 12:9
          Variable B As Long 12:13
Sub P 15:5
  Block 15:50
Sub Main 18:5
  Block 18:11
    Assign(Let) 20:5
      Variable L As Long 20:5
      Binary(Add, Wide64) As Long 20:9
        Convert(Exact) As LongLong 20:9
          Variable I As Integer 20:9
        Convert(Exact) As LongLong 20:9
          Constant(Long 2 bits=00000002) C As Long 20:13
    Assign(Let) 21:5
      Variable D As Double 21:5
      Call F As Double 21:9
        Variable L As Long 21:11
        Missing B As Long 21:9
    Assign(Let) 22:5
      Field X As Integer 22:5
        Variable Rec As R 22:5
      Constant(Integer -1 bits=FFFF) As Integer 22:13
    If 23:5
      Binary(Greater) As Boolean 23:8
        Convert(Exact) As LongLong 23:8
          Variable L As Long 23:8
        Convert(Exact) As LongLong 23:8
          Constant(Long 1 bits=00000001) One As Long 23:12
      Block 23:21
        Assign(Let) 23:21
          Variable I As Integer 23:21
          Constant(Integer 2 bits=0002) As Integer 23:25
      Block 23:32
        Exit(Sub) 23:32
    For 24:5
      Variable I As Integer 24:9
      Constant(Integer 1 bits=0001) As Integer 24:13
      Constant(Integer 3 bits=0003) As Integer 24:18
      Constant(Integer 2 bits=0002) As Integer 24:25
      Block 24:26
        Assign(Let) 25:9
          Variable L As Long 25:9
          Binary(Multiply, Wide64) As Long 25:13
            Convert(Exact) As LongLong 25:13
              Variable L As Long 25:13
            Convert(Exact) As LongLong 25:13
              Constant(Integer 2 bits=0002) As Integer 25:17
    Select As Long 27:5
      Variable L As Long 27:17
      Case 28:5
        CaseTest 28:10
          Convert(Exact) As Long 28:10
            Constant(Integer 1 bits=0001) As Integer 28:10
          -
        CaseTest(flags 1) 28:13
          Convert(Exact) As Long 28:13
            Constant(Integer 2 bits=0002) As Integer 28:13
          Convert(Exact) As Long 28:18
            Constant(Integer 3 bits=0003) As Integer 28:18
          -
        CaseTest(flags 194) 28:21
          Convert(Exact) As Long 28:26
            Constant(Integer 4 bits=0004) As Integer 28:26
          -
        Block 28:27
      Case(flags 1) 29:5
        Block 29:14
          GoTo 10 30:9
    With 32:5
      Variable Rec As R 32:10
      Block 32:13
        Assign(Let) 33:9
          Field X As Integer 33:9
            WithObject As R 33:9
              Variable Rec As R 32:10
          Constant(Integer 4 bits=0004) As Integer 33:14
    CallStatement 35:5
      Call P 35:5
        Variable I As Integer 35:7
        ParamArray As Variant() 35:5
          Convert(ToVariant) As Variant 35:10
            Constant(Integer 1 bits=0001) As Integer 35:10
          Convert(ToVariant) As Variant 35:13
            Constant(String "a") As String 35:13
    Label 10 36:1
    Assign(Let) 36:5
      Variable S As String 36:5
      NotBuilt Len(S) As ? 36:9
        Variable S As String 36:13
'@ -split "`r?`n") -Dump 'bound'
Complete-Gate
