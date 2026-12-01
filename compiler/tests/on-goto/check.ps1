# Checks On ... GoTo and On ... GoSub: which label each value selects, values that select none,
# values that are refused while the program runs, rounding, one evaluation of the value, the
# statement after it, a subroutine called from a For Each loop, and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube on branch '+[guid]::NewGuid())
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

# Writes a project of one module into its own folder and returns the manifest path.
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
 'goto'=@(
  "' 0 is no label, 1 to 3 a label, 500 and more an error: 5 outside 0 to 255, 6 outside an Integer.",
  'Private Function Pick(ByVal Index As Long) As Long',
  '    On Error GoTo Failed',
  '    On Index GoTo One, Two, 300',
  '    Exit Function',
  'One:',
  '    Pick = 1',
  '    Exit Function',
  'Two:',
  '    Pick = 2',
  '    Exit Function',
  '300 Pick = 3',
  '    Exit Function',
  'Failed:',
  '    Pick = 500 + Err.Number',
  'End Function',
  "' A value with a fraction is rounded as a conversion to a whole number rounds it.",
  'Private Function PickDouble(ByVal Index As Double) As Long',
  '    On Error GoTo Failed',
  '    On Index GoTo One, Two',
  '    Exit Function',
  'One:',
  '    PickDouble = 1',
  '    Exit Function',
  'Two:',
  '    PickDouble = 2',
  '    Exit Function',
  'Failed:',
  '    PickDouble = 500 + Err.Number',
  'End Function',
  'Private Function PickBoolean(ByVal Index As Boolean) As Long',
  '    On Error GoTo Failed',
  '    On Index GoTo One',
  '    Exit Function',
  'One:',
  '    PickBoolean = 1',
  '    Exit Function',
  'Failed:',
  '    PickBoolean = 500 + Err.Number',
  'End Function',
  "' A Variant is converted as it is for a Long: text that is a number selects, other text is error 13.",
  'Private Function PickAny(ByVal Index As Variant) As Long',
  '    On Error GoTo Failed',
  '    On Index GoTo One, Two',
  '    Exit Function',
  'One:',
  '    PickAny = 1',
  '    Exit Function',
  'Two:',
  '    PickAny = 2',
  '    Exit Function',
  'Failed:',
  '    PickAny = 500 + Err.Number',
  'End Function',
  'Private Calls As Long',
  'Private Function Counted() As Long',
  '    Calls = Calls + 1',
  '    Counted = 2',
  'End Function',
  "' The value is evaluated once.",
  'Private Function Once() As Long',
  '    On Counted() + 0 GoTo A, B',
  '    Exit Function',
  'A:',
  '    Once = 10 + Calls',
  '    Exit Function',
  'B:',
  '    Once = 20 + Calls',
  'End Function',
  'Private Function InIf(ByVal I As Long) As Long',
  '    If I > 0 Then On I GoTo A, B Else InIf = 9: Exit Function',
  '    InIf = 7',
  '    Exit Function',
  'A:',
  '    InIf = 1',
  '    Exit Function',
  'B:',
  '    InIf = 2',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Unset As Variant',
  '    Main = 1: If Pick(0) <> 0 Then Exit Function',
  '    Main = 2: If Pick(1) <> 1 Then Exit Function',
  '    Main = 3: If Pick(2) <> 2 Then Exit Function',
  '    Main = 4: If Pick(3) <> 3 Then Exit Function',
  '    Main = 5: If Pick(4) <> 0 Then Exit Function',
  '    Main = 6: If Pick(255) <> 0 Then Exit Function',
  '    Main = 7: If Pick(256) <> 505 Then Exit Function',
  '    Main = 8: If Pick(-1) <> 505 Then Exit Function',
  '    Main = 9: If Pick(2147483647) <> 506 Then Exit Function',
  '    Main = 29: If Pick(32767) <> 505 Then Exit Function',
  '    Main = 30: If Pick(32768) <> 506 Then Exit Function',
  '    Main = 31: If Pick(-40000) <> 506 Then Exit Function',
  '    Main = 10: If PickDouble(1.5) <> 2 Then Exit Function',
  '    Main = 11: If PickDouble(2.5) <> 2 Then Exit Function',
  '    Main = 12: If PickDouble(0.5) <> 0 Then Exit Function',
  '    Main = 13: If PickDouble(0.4) <> 0 Then Exit Function',
  '    Main = 14: If PickDouble(-0.4) <> 0 Then Exit Function',
  '    Main = 15: If PickDouble(-0.5) <> 0 Then Exit Function',
  '    Main = 16: If PickDouble(255.5) <> 505 Then Exit Function',
  '    Main = 17: If PickDouble(1E+20) <> 506 Then Exit Function',
  '    Main = 18: If PickBoolean(True) <> 505 Then Exit Function',
  '    Main = 19: If PickBoolean(False) <> 0 Then Exit Function',
  '    Main = 20: If Once() <> 21 Then Exit Function',
  '    Main = 21: If InIf(0) <> 9 Then Exit Function',
  '    Main = 22: If InIf(1) <> 1 Then Exit Function',
  '    Main = 23: If InIf(2) <> 2 Then Exit Function',
  '    Main = 24: If InIf(3) <> 7 Then Exit Function',
  '    Main = 25: If PickAny("2") <> 2 Then Exit Function',
  '    Main = 26: If PickAny("x") <> 513 Then Exit Function',
  '    Main = 27: If PickAny(1.5) <> 2 Then Exit Function',
  '    Main = 28: If PickAny(Unset) <> 0 Then Exit Function',
  '    Main = 42',
  'End Function')
 'gosub'=@(
  'Private Function PickSub(ByVal Index As Long) As String',
  '    Dim Text As String',
  '    On Error GoTo Failed',
  '    On Index GoSub One, Two, 300',
  '    Text = Text & "after"',
  '    PickSub = Text',
  '    Exit Function',
  'One:',
  '    Text = Text & "one,"',
  '    Return',
  'Two:',
  '    Text = Text & "two,"',
  '    Return',
  '300 Text = Text & "three,"',
  '    Return',
  'Failed:',
  '    PickSub = "error"',
  '    If Err.Number = 5 Then PickSub = "error5"',
  'End Function',
  "' Return goes to the statement after On ... GoSub, also on the same line. A label may be listed twice.",
  'Private Function Same() As String',
  '    Dim I As Long',
  '    Dim Text As String',
  '    For I = 1 To 3',
  '        On I GoSub Part, Part, Other: Text = Text & "|"',
  '    Next',
  '    Same = Text',
  '    Exit Function',
  'Part:',
  '    Text = Text & "p"',
  '    Return',
  'Other:',
  '    Text = Text & "o"',
  '    Return',
  'End Function',
  "' The subroutine lies outside the For Each loop and returns into it.",
  'Private Function Walk() As Long',
  '    Dim Items(1 To 3) As Long',
  '    Dim Item As Variant',
  '    Dim Value As Long',
  '    Dim Total As Long',
  '    Items(1) = 2',
  '    Items(2) = 1',
  '    Items(3) = 7',
  '    For Each Item In Items',
  '        Value = Item',
  '        On Value GoSub Small, Large',
  '        Total = Total * 10',
  '    Next',
  '    Walk = Total',
  '    Exit Function',
  'Small:',
  '    Total = Total + 1',
  '    Return',
  'Large:',
  '    Total = Total + 2',
  '    Return',
  'End Function',
  "' Each On ... GoSub is one of the GoSubs a call of a procedure can hold.",
  'Private Function Deep() As Long',
  '    Dim Count As Long',
  '    On Error GoTo Full',
  'Again:',
  '    Count = Count + 1',
  '    On 1 GoSub Again',
  '    Exit Function',
  'Full:',
  '    Deep = Count * 100 + Err.Number',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If PickSub(0) <> "after" Then Exit Function',
  '    Main = 2: If PickSub(1) <> "one,after" Then Exit Function',
  '    Main = 3: If PickSub(2) <> "two,after" Then Exit Function',
  '    Main = 4: If PickSub(3) <> "three,after" Then Exit Function',
  '    Main = 5: If PickSub(4) <> "after" Then Exit Function',
  '    Main = 6: If PickSub(-1) <> "error5" Then Exit Function',
  '    Main = 7: If PickSub(256) <> "error5" Then Exit Function',
  '    Main = 8: If Same() <> "p|p|o|" Then Exit Function',
  '    Main = 9: If Walk() <> 2100 Then Exit Function',
  '    Main = 10: If Deep() <> 12728 Then Exit Function',
  '    Main = 42',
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

# Each rejected program must stop the build with the expected reason and location and leave no output.
$rejected=@(
 @{Name='unknown-label';Reason='0/12/10';Location='Program.bas:3:15';Lines=@('Public Function Main() As Long','    On 1 GoTo Missing','End Function')},
 @{Name='unknown-second-label';Reason='0/12/10';Location='Program.bas:4:22';Lines=@('Public Function Main() As Long','Part:','    On 1 GoSub Part, Missing','End Function')},
 @{Name='no-label';Reason='8/2/2';Location='Program.bas:3:14';Lines=@('Public Function Main() As Long','    On 1 GoTo','End Function')},
 @{Name='comma-without-label';Reason='8/2/4';Location='Program.bas:4:20';Lines=@('Public Function Main() As Long','Part:','    On 1 GoTo Part,','End Function')},
 @{Name='labels-without-comma';Reason='8/2/3';Location='Program.bas:4:20';Lines=@('Public Function Main() As Long','Part:','    On 1 GoTo Part Part','End Function')},
 @{Name='no-value';Reason='8/3/11';Location='Program.bas:4:8';Lines=@('Public Function Main() As Long','Part:','    On GoTo Part','End Function')},
 @{Name='neither-goto-nor-gosub';Reason='8/2/1';Location='Program.bas:4:10';Lines=@('Public Function Main() As Long','Part:','    On 1 Part','End Function')},
 @{Name='text-that-is-no-number';Reason='0/8/86';Location='Program.bas:4:8';Lines=@('Public Function Main() As Long','Part:','    On Nothing GoTo Part','End Function')},
 @{Name='outside-a-procedure';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('On 1 GoTo Part','Public Function Main() As Long','Part:','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: On ... GoTo and On ... GoSub with named and numbered labels; values that select no label; values refused while the program runs; rounding; one evaluation; the statement after; a subroutine called from For Each; refused forms are located; evidence: $evidence"
