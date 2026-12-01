# Checks Select Case: every form of a Case, evaluation of the tested value once, the first matching
# Case only, the types a value may have, nesting, exits and jumps, and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube select case '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$evidence;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
 if($Arguments.Count -gt 0){$start.ArgumentList=(($Arguments|ForEach-Object{Quote $_}) -join ' ')}
 $p=Start-Process @start
 try{$null=$p.Handle;if(-not $p.WaitForExit($Deadline)){$p.Kill();$null=$p.WaitForExit(5000);throw "Deadline: $prefix"};$p.Refresh();return [pscustomobject]@{Exit=$p.ExitCode;Out=[IO.File]::ReadAllText($prefix+'.stdout',$utf8);Error=[IO.File]::ReadAllText($prefix+'.stderr',$utf8)}}finally{$p.Dispose()}
}

# Writes a one-module project into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead.
$accepted=[ordered]@{
 'case-forms'=@(
  'Private Function Pick(ByVal Value As Long) As Long',
  '    Select Case Value',
  '    Case 1',
  '        Pick = 10',
  '    Case 2, 3',
  '        Pick = 20',
  '    Case 4 To 6',
  '        Pick = 30',
  '    Case Is >= 100',
  '        Pick = 40',
  '    Case 8, 10 To 12, Is < 0',
  '        Pick = 50',
  '    Case Else',
  '        Pick = 60',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Pick(1) <> 10 Then Exit Function',
  '    Main = 2: If Pick(2) <> 20 Then Exit Function',
  '    Main = 3: If Pick(3) <> 20 Then Exit Function',
  '    Main = 4: If Pick(4) <> 30 Then Exit Function',
  '    Main = 5: If Pick(6) <> 30 Then Exit Function',
  '    Main = 6: If Pick(100) <> 40 Then Exit Function',
  '    Main = 7: If Pick(8) <> 50 Then Exit Function',
  '    Main = 8: If Pick(11) <> 50 Then Exit Function',
  '    Main = 9: If Pick(-5) <> 50 Then Exit Function',
  '    Main = 10: If Pick(7) <> 60 Then Exit Function',
  '    Main = 11: If Pick(99) <> 60 Then Exit Function',
  '    Main = 42',
  'End Function')
 'value-once-and-first-match-only'=@(
  'Private Calls As Long',
  'Private Trace As Long',
  'Private Function Counted(ByVal Value As Long) As Long',
  '    Calls = Calls + 1',
  '    Counted = Value',
  'End Function',
  'Private Function Mark(ByVal Digit As Long, ByVal Value As Long) As Long',
  '    Trace = Trace * 10 + Digit',
  '    Mark = Value',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Hits As Long',
  '    Select Case Counted(5)',
  '    Case 1, 2, 3',
  '        Hits = Hits + 100',
  '    Case 5',
  '        Hits = Hits + 1',
  '    Case 5',
  '        Hits = Hits + 10',
  '    Case Else',
  '        Hits = Hits + 1000',
  '    End Select',
  '    Main = 1: If Calls <> 1 Then Exit Function',
  '    Main = 2: If Hits <> 1 Then Exit Function',
  '    Select Case 2',
  '    Case Mark(1, 1)',
  '    Case Mark(2, 2)',
  '    Case Mark(3, 2)',
  '    End Select',
  '    Main = 3: If Trace <> 12 Then Exit Function',
  "    ' As in VB6: the items of a list after the first match are not evaluated.",
  '    Trace = 0',
  '    Select Case 1',
  '    Case Mark(1, 1), Mark(2, 1), Mark(3, 9)',
  '        Hits = Hits + 10',
  '    End Select',
  '    Main = 4: If Trace <> 1 Or Hits <> 11 Then Exit Function',
  '    Trace = 0',
  '    Select Case 3',
  '    Case Mark(1, 1), Mark(2, 2), Mark(3, 3), Mark(4, 4)',
  '        Hits = Hits + 100',
  '    End Select',
  '    Main = 5: If Trace <> 123 Or Hits <> 111 Then Exit Function',
  "    ' As in VB6: both ends of a range are evaluated, also when the first already excludes the value.",
  '    Trace = 0',
  '    Select Case 5',
  '    Case Mark(1, 7) To Mark(2, 9)',
  '        Hits = 0',
  '    End Select',
  '    Main = 6: If Trace <> 12 Or Hits <> 111 Then Exit Function',
  '    Main = 42',
  'End Function')
 'comparison-without-is'=@(
  'Private Function Sign(ByVal Value As Long) As Long',
  '    Select Case Value',
  '    Case > 0: Sign = 1',
  '    Case = 0: Sign = 2',
  '    Case <> 0: Sign = 3',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Sign(7) <> 1 Then Exit Function',
  '    Main = 2: If Sign(0) <> 2 Then Exit Function',
  '    Main = 3: If Sign(-7) <> 3 Then Exit Function',
  '    Main = 42',
  'End Function')
 'failures-under-resume-next'=@(
  'Private Function Broken() As Long',
  '    Err.Raise 5',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Seen As Long',
  '    On Error Resume Next',
  "    ' As in VB6: when the tested value fails, no Case runs.",
  '    Select Case Broken()',
  '    Case 0: Seen = 1',
  '    Case Else: Seen = 2',
  '    End Select',
  '    Main = 1: If Seen <> 0 Or Err.Number <> 5 Then Exit Function',
  '    Seen = 7',
  '    Do',
  '        Select Case Broken()',
  '        Case Else: Seen = 2',
  '        End Select',
  '    Loop While False',
  '    Main = 2: If Seen <> 7 Then Exit Function',
  "    ' A Case whose value fails does not match, like a failed If condition; the next Case is tried.",
  '    Err.Clear',
  '    Select Case 1',
  '    Case Broken(): Seen = 1',
  '    Case 1: Seen = 3',
  '    Case Else: Seen = 4',
  '    End Select',
  '    Main = 3: If Seen <> 3 Or Err.Number <> 5 Then Exit Function',
  '    Main = 42',
  'End Function')
 'value-types'=@(
  'Private Function Word(ByVal Text As String) As Long',
  '    Select Case Text',
  '    Case "apple": Word = 1',
  '    Case "b" To "c": Word = 2',
  '    Case Is > "x": Word = 3',
  '    Case Else: Word = 4',
  '    End Select',
  'End Function',
  'Private Function Real(ByVal Value As Double) As Long',
  '    Select Case Value',
  '    Case 2: Real = 1',
  '    Case 2 To 3: Real = 2',
  '    Case Is < 0.5: Real = 3',
  '    Case Else: Real = 4',
  '    End Select',
  'End Function',
  'Private Function Flag(ByVal Value As Boolean) As Long',
  '    Select Case Value',
  '    Case True: Flag = 1',
  '    Case False: Flag = 2',
  '    End Select',
  'End Function',
  'Private Function Small(ByVal Value As Byte) As Long',
  '    Select Case Value',
  '    Case 255: Small = 1',
  '    Case 300: Small = 2',
  '    Case Else: Small = 3',
  '    End Select',
  'End Function',
  'Private Function Wide(ByVal Value As LongLong) As Long',
  '    Select Case Value',
  '    Case 5000000000&&: Wide = 1',
  '    Case Else: Wide = 2',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Word("apple") <> 1 Then Exit Function',
  '    Main = 2: If Word("bat") <> 2 Then Exit Function',
  '    Main = 3: If Word("zebra") <> 3 Then Exit Function',
  '    Main = 4: If Word("d") <> 4 Then Exit Function',
  '    Main = 5: If Real(2) <> 1 Then Exit Function',
  '    Main = 6: If Real(2.5) <> 2 Then Exit Function',
  '    Main = 7: If Real(0.25) <> 3 Then Exit Function',
  '    Main = 8: If Real(9) <> 4 Then Exit Function',
  '    Main = 9: If Flag(True) <> 1 Then Exit Function',
  '    Main = 10: If Flag(False) <> 2 Then Exit Function',
  '    Main = 11: If Small(255) <> 1 Then Exit Function',
  '    Main = 12: If Small(44) <> 3 Then Exit Function',
  '    Main = 13: If Wide(5000000000&&) <> 1 Then Exit Function',
  '    Main = 14: If Wide(5) <> 2 Then Exit Function',
  '    Main = 42',
  'End Function')
 'select-case-true'=@(
  'Private Function Size(ByVal Value As Long) As Long',
  '    Select Case True',
  '    Case Value < 10: Size = 1',
  '    Case Value < 100: Size = 2',
  '    Case Else: Size = 3',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Size(5) <> 1 Then Exit Function',
  '    Main = 2: If Size(50) <> 2 Then Exit Function',
  '    Main = 3: If Size(500) <> 3 Then Exit Function',
  '    Main = 42',
  'End Function')
 'nested-and-repeated'=@(
  'Private Function Cell(ByVal Row As Long, ByVal Column As Long) As Long',
  '    Select Case Row',
  '    Case 1',
  '        Select Case Column',
  '        Case 1: Cell = 11',
  '        Case 2: Cell = 12',
  '        End Select',
  '    Case 2',
  '        Select Case Column',
  '        Case 1: Cell = 21',
  '        Case Else: Cell = 29',
  '        End Select',
  '    End Select',
  '    Select Case Cell',
  '    Case 0: Cell = -1',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Cell(1, 1) <> 11 Then Exit Function',
  '    Main = 2: If Cell(1, 2) <> 12 Then Exit Function',
  '    Main = 3: If Cell(2, 1) <> 21 Then Exit Function',
  '    Main = 4: If Cell(2, 7) <> 29 Then Exit Function',
  '    Main = 5: If Cell(3, 1) <> -1 Then Exit Function',
  '    Main = 6: If Cell(1, 3) <> -1 Then Exit Function',
  '    Main = 42',
  'End Function')
 'loops-exits-and-jumps'=@(
  'Public Function Main() As Long',
  '    Dim Index As Long, Total As Long, Text As String',
  '    For Index = 1 To 10',
  '        Select Case Index',
  '        Case 1 To 3',
  '            Total = Total + 1',
  '        Case 4',
  '            Text = Text & "four"',
  '        Case 6',
  '            Exit For',
  '        Case Else',
  '            Total = Total + 100',
  '        End Select',
  '    Next Index',
  '    Main = 1: If Total <> 103 Then Exit Function',
  '    Main = 2: If Index <> 6 Then Exit Function',
  '    Main = 3: If Text <> "four" Then Exit Function',
  '    Do',
  '        Select Case Total',
  '        Case 103',
  '            Total = 7',
  '            GoTo Done',
  '        End Select',
  '        Total = 0',
  '    Loop',
  'Done:',
  '    Main = 4: If Total <> 7 Then Exit Function',
  '    Select Case Total',
  '    Case 7',
  '        Main = 42',
  '        Exit Function',
  '    End Select',
  '    Main = 5',
  'End Function')
 'layout'=@(
  'Public Function Main() As Long',
  '    Dim Count As Long',
  '    Select Case 3',
  '',
  "    ' A comment may stand before the first Case.",
  '    Case 3: Count = Count + 1: Count = Count + 1',
  '        Count = Count + 10',
  '    End Select: Count = Count + 100',
  '    Select Case Count',
  '    End Select',
  '    Select Case Count',
  '    Case Else',
  '        Count = Count + 1000',
  '    End Select',
  '    Select Case Count',
  '    Case 5',
  '    Case 1112',
  '    Case Else',
  '        Count = 0',
  '    End Select',
  '    Main = 1: If Count <> 1112 Then Exit Function',
  '    Main = 42',
  'End Function')
 'tested-value-fails'=@(
  'Private Function Broken() As Long',
  '    Err.Raise 5',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Seen As Long',
  '    On Error GoTo Handler',
  '    Select Case Broken()',
  '    Case 0: Seen = 1',
  '    Case Else: Seen = 2',
  '    End Select',
  '    Main = 1',
  '    Exit Function',
  'Handler:',
  '    If Err.Number = 5 And Seen = 0 Then Main = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 foreach($level in @('0','2')){
  $manifest=New-Project ($name+'-o'+$level) $accepted[$name] $level
  $output=Join-Path (Split-Path $manifest) 'Probe.exe'
  $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
  Require ($result.Exit -eq 0) ($name+' O'+$level+' did not build: '+$result.Error)
  $result=Run $output @()
  Require ($result.Exit -eq 42) ($name+' O'+$level+' returned '+$result.Exit+', expected 42.')
 }
}

# Each rejected program must stop the build with a located message and leave no output.
$rejected=@(
 @{Name='missing-end-select';Location='Program.bas:6:';Lines=@('Public Function Main() As Long','    Select Case 1','    Case 1','        Main = 42','End Function')},
 @{Name='statement-before-first-case';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Select Case 1','        Main = 1','    Case 1','    End Select','End Function')},
 @{Name='case-after-case-else';Location='Program.bas:5:';Lines=@('Public Function Main() As Long','    Select Case 1','    Case Else','    Case 1','    End Select','End Function')},
 @{Name='case-outside-select';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Case 1','    Main = 42','End Function')},
 @{Name='end-select-outside-select';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    End Select','End Function')},
 @{Name='is-without-comparison';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Select Case 1','    Case Is 1','    End Select','End Function')},
 @{Name='empty-case-list';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Select Case 1','    Case','    End Select','End Function')},
 @{Name='select-without-case-word';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Select 1','    End Select','End Function')},
 @{Name='select-in-one-line-if';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    If True Then Select Case 1','    End Select','End Function')},
 @{Name='object-value';Reason='0/8/87';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Item As Object','    Select Case Item','    End Select','End Function')},
 @{Name='array-value';Reason='0/8/87';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Items(0 To 1) As Long','    Select Case Items','    End Select','End Function')},
 @{Name='record-value';Reason='0/8/87';Location='Program.bas:7:';Lines=@('Private Type Pair','    First As Long','End Type','Public Function Main() As Long','    Dim Item As Pair','    Select Case Item','    End Select','End Function')},
 @{Name='unknown-name-in-case';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Select Case 1','    Case Missing','    End Select','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 if($case.ContainsKey('Reason')){Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)}
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: Select Case with values, lists, ranges, Is comparisons and Case Else; one evaluation of the tested value; first match only; numbers, text and Boolean; nesting, exits and jumps; refused forms are located; evidence: $evidence"
