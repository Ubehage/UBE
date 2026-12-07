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
function Test-Dump([string]$Name, [hashtable]$Files, [string[]]$Expected, [string]$CodePage = '', [string]$Dump = 'tokens') {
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
    $ok = (-not $run.TimedOut) -and $run.ExitCode -eq 0 -and (($got -join "`n") -eq ($Expected -join "`n"))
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
    Variable 9:5
      Name 9:5 a
      Bounds 9:6
        Bound 9:7
          Literal 9:7 1
          Literal 9:12 2
      AsType 9:15
        TypeName 9:18 String
        Literal 9:27 5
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
      Parameter(Optional) 15:64
        Name 15:73 q
        AsType 15:75
          TypeName 15:78 Variant
          none
        Literal 15:88 1
    AsType 15:91
      TypeName 15:94 Long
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
    Variable 19:28
      Name 19:28 v
      Bounds 19:29
        Bound 19:30
          none
          Literal 19:30 3
      AsType 19:33
        TypeName 19:36 Long
        none
  Const(Public) 20:1
    ConstItem 20:14
      Name 20:14 K
      AsType 20:16
        TypeName 20:19 Long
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
Complete-Gate
