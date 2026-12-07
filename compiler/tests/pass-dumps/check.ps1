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
# (a name and its bytes), runs /dump:tokens and compares the output with the expected lines.
function Test-Dump([string]$Name, [hashtable]$Files, [string[]]$Expected, [string]$CodePage = '') {
    $caseFolder = Join-Path $root "work\$Name"
    $null = New-Item -ItemType Directory -Path $caseFolder -Force
    $lines = @('UBE-Project 1', "Name = `"Case`"", 'Kind = "Exe"', 'Startup = "Main"')
    if ($CodePage) { $lines += "CodePage = `"$CodePage`"" }
    foreach ($file in ($Files.Keys | Sort-Object)) {
        $lines += "Source = `"$file`""
        [IO.File]::WriteAllBytes((Join-Path $caseFolder $file), [byte[]]$Files[$file])
    }
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.UBE'), (($lines -join "`r`n") + "`r`n"), $utf8)
    $run = Invoke-Program -Path $exe -Arguments @((Join-Path $caseFolder 'Case.UBE'), '/dump:tokens') -WorkingDirectory $caseFolder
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
    Test-Check $ok "/dump:tokens $Name" $detail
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
Complete-Gate
