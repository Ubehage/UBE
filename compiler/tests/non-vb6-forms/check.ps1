# Checks that forms Visual Basic 6 does not have are rejected, that their VB6 replacements work,
# and that the library results that answer yes or no are Boolean.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube non-vb6 forms '+[guid]::NewGuid())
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
function New-Project([string]$Name,[string[]]$Lines){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# The declarations a program needs to start a thread and ask about it.
$threads=@(
 'Private Intrinsic Function Wait(ByVal Id As LongLong, ByVal Timeout As LongLong) As Boolean',
 'Attribute Wait.UBE_Primitive = "Thread.Wait"',
 'End Function',
 'Private Intrinsic Function RequestStop(ByVal Id As LongLong) As Boolean',
 'Attribute RequestStop.UBE_Primitive = "Thread.RequestStop"',
 'End Function',
 'Private Sub Work()',
 'End Sub')

# Each accepted program must build and return 42.
$accepted=[ordered]@{
 'declare-then-assign'=@(
  'Private Count As Long',
  'Private Const Base As Long = 40',
  'Public Function Main() As Long',
  '    Dim Extra As Long: Extra = 2',
  '    Dim Label As String',
  '    Label = "ab"',
  '    Count = Base',
  '    If Label = "ab" Then Main = Count + Extra',
  'End Function')
 'not-is'=@(
  'Public Function Main() As Long',
  '    Dim First As Object, Second As Object',
  '    If First Is Second Then Main = 40',
  '    If Not (First Is Nothing) Then Main = 0',
  '    If Not First Is Second Then Main = 0 Else Main = Main + 2',
  'End Function')
 'isnot-is-an-ordinary-name'=@(
  'Public Function Main() As Long',
  '    Dim IsNot As Long',
  '    IsNot = 42',
  '    Main = IsNot',
  'End Function')
 'exit-do-inside-while-leaves-the-do'=@(
  'Public Function Main() As Long',
  '    Dim Count As Long',
  '    Do',
  '        While True',
  '            Count = Count + 1',
  '            Exit Do',
  '        Wend',
  '        Count = 100',
  '    Loop',
  '    Main = Count + 41',
  'End Function')
 'goto-leaves-nested-loops'=@(
  'Public Function Main() As Long',
  '    Dim Outer As Long, Inner As Long',
  '    For Outer = 1 To 3',
  '        While True',
  '            Do',
  '                Inner = Inner + 1',
  '                GoTo Finished',
  '            Loop',
  '        Wend',
  '    Next Outer',
  'Finished:',
  '    If Outer = 1 And Inner = 1 Then Main = 42',
  'End Function')
 'wait-and-request-stop-answer-boolean'=($threads+@(
  'Public Function Main() As Long',
  '    Dim Id As LongLong',
  '    Dim Finished As Boolean, Asked As Boolean',
  '    Id = CallNew Work()',
  '    Finished = Wait(Id, -1)',
  '    Asked = RequestStop(Id)',
  '    If Finished = True And Asked = False Then Main = 42',
  'End Function'))
 'collect-garbage-answers-boolean'=@(
  'Private Intrinsic Function CollectGarbage() As Boolean',
  'Attribute CollectGarbage.UBE_Primitive = "Memory.Collect"',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Released As Boolean',
  '    Dim Label As String',
  '    Label = "a" & "b"',
  '    Released = CollectGarbage()',
  '    If (Released = True Or Released = False) And Label = "ab" Then Main = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 $manifest=New-Project $name $accepted[$name]
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 0) ($name+' did not build: '+$result.Error)
 $result=Run $output @()
 Require ($result.Exit -eq 42) ($name+' returned '+$result.Exit+', expected 42.')
}

# Each rejected program must stop the build with a located message and leave no output.
$rejected=@(
 @{Name='local-declaration-with-value';Reason='8/2/46';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Dim Count As Long = 42','    Main = Count','End Function')},
 @{Name='module-declaration-with-value';Reason='8/2/46';Location='Program.bas:2:';Lines=@('Private Count As Long = 42','Public Function Main() As Long','    Main = Count','End Function')},
 @{Name='array-declaration-with-value';Reason='8/2/46';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim First(0 To 1) As Long','    Dim Second(0 To 1) As Long = First','    Main = 42','End Function')},
 @{Name='isnot-operator';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim First As Object, Second As Object','    If First IsNot Second Then Main = 1','    Main = 42','End Function')},
 @{Name='exit-loop';Reason='8/2/19';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Do','        Exit Loop','    Loop','    Main = 42','End Function')},
 @{Name='exit-while';Reason='8/2/19';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    While True','        Exit While','    Wend','    Main = 42','End Function')},
 @{Name='exit-do-inside-while-only';Reason='8/2/18';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    While True','        Exit Do','    Wend','    Main = 42','End Function')},
 @{Name='wait-declared-long';Location='Program.bas:2:';Lines=@('Private Intrinsic Function Wait(ByVal Id As LongLong, ByVal Timeout As LongLong) As Long','Attribute Wait.UBE_Primitive = "Thread.Wait"','End Function','Public Function Main() As Long','    Main = 42','End Function')},
 @{Name='request-stop-declared-long';Location='Program.bas:2:';Lines=@('Private Intrinsic Function RequestStop(ByVal Id As LongLong) As Long','Attribute RequestStop.UBE_Primitive = "Thread.RequestStop"','End Function','Public Function Main() As Long','    Main = 42','End Function')},
 @{Name='collect-garbage-declared-long';Location='Program.bas:2:';Lines=@('Private Intrinsic Function CollectGarbage() As Long','Attribute CollectGarbage.UBE_Primitive = "Memory.Collect"','End Function','Public Function Main() As Long','    Main = 42','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'.')
 if($case.ContainsKey('Reason')){Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)}
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: declaration values, IsNot, Exit Loop and Exit While are rejected with a location; their VB6 replacements build and run; Wait, RequestStop and CollectGarbage answer Boolean; evidence: $evidence"
