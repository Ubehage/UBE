# Checks declarations without a type: Untyped.bas and Holder.cls declare variables, arrays,
# parameters, functions and members of a class without one, and each answer must be the one Visual
# Basic 6 gave for the same program (vb6-results.txt, written by vb6-probe.ps1).
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe',
 [int]$Show=0
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube untyped declarations '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[string]$Directory,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$Directory;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
 if($Arguments.Count -gt 0){$start.ArgumentList=(($Arguments|ForEach-Object{Quote $_}) -join ' ')}
 $p=Start-Process @start
 try{$null=$p.Handle;if(-not $p.WaitForExit($Deadline)){$p.Kill();$null=$p.WaitForExit(5000);throw "Deadline: $prefix"};$p.Refresh();return [pscustomobject]@{Exit=$p.ExitCode;Out=[IO.File]::ReadAllText($prefix+'.stdout',$utf8);Error=[IO.File]::ReadAllText($prefix+'.stderr',$utf8)}}finally{$p.Dispose()}
}

# Writes a project of copies of files of this folder, or of the given source lines, and returns its manifest.
function New-Project([string]$Name,[string[]]$SourceFiles,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 $sources=@()
 if($SourceFiles.Count -gt 0){
  foreach($file in $SourceFiles){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination (Join-Path $directory $file);$sources+=('Source = "'+$file+'"')}
 }else{
  [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
  $sources+='Source = "Program.bas"'
 }
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,((@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'))+$sources) -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# What Visual Basic 6 gave, changed where the language differs from it:
# - For Each over an array that has no elements runs no times and leaves its variable holding
#   nothing. Visual Basic raises error 92 for an array that was never given a size.
$expected=[IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'vb6-results.txt'),$utf8)
$changed=@{'loop|7|E|92'='loop|7|0|'}
$applied=0
for($index=0;$index -lt $expected.Count;$index++){
 if($changed.ContainsKey($expected[$index])){$expected[$index]=$changed[$expected[$index]];$applied++}
}
Require ($expected.Count -eq 89) ('vb6-results.txt has '+$expected.Count+' rows, expected 89.')
Require ($applied -eq $changed.Count) ('Only '+$applied+' of the '+$changed.Count+' known differences were found in vb6-results.txt.')

foreach($level in @('0','2')){
 $manifest=New-Project ('untyped-o'+$level) @('Untyped.bas','Holder.cls') @() $level
 $directory=Split-Path $manifest
 $output=Join-Path $directory 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 Require ($result.Exit -eq 0) ('The program did not build, O'+$level+': '+$result.Error)
 $result=Run $output @() $directory 120000
 Require ($result.Exit -eq 0) ('The program returned '+$result.Exit+', O'+$level+'.')
 $got=[IO.File]::ReadAllLines((Join-Path $directory 'results.txt'),$utf8)
 $different=New-Object 'System.Collections.Generic.List[string]'
 for($index=0;$index -lt [Math]::Min($got.Count,$expected.Count);$index++){
  if($got[$index] -cne $expected[$index]){$different.Add($expected[$index]+'  but got  '+$got[$index])}
 }
 if($Show -gt 0){$different|Select-Object -First $Show|ForEach-Object{Write-Output $_}}
 Require ($got.Count -eq $expected.Count) ('The program wrote '+$got.Count+' rows, expected '+$expected.Count+', O'+$level+'.')
 Require ($different.Count -eq 0) ([string]$different.Count+' of '+$expected.Count+' answers differ from Visual Basic, O'+$level+'. The first: '+(($different|Select-Object -First 5) -join '; '))
 $script:assertions+=$expected.Count
}

# What is not accepted yet, or never: each is refused with the place of the message.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='for-counter-without-a-type';Reason='0/3/21';Location='Program.bas:4:9';Lines=@('Public Function Main() As Long','    Dim I, Total As Long','    For I = 1 To 3','        Total = Total + 1','    Next','    Main = 42','End Function')},
 @{Name='element-for-a-parameter-without-a-type';Reason='0/10/12';Location='Program.bas:7:10';Lines=@('Private Sub Take(X)','    X = 1','End Sub','Public Function Main() As Long','    Dim Row(2) As Long','    Take Row(1)','    Main = 42','End Function')},
 @{Name='object-for-a-parameter-without-a-type';Reason='0/10/12';Location='Program.bas:6:10';Lines=@('Private Sub Take(X)','End Sub','Public Function Main() As Long','    Dim O As Object','    Take O','    Main = 42','End Function')},
 @{Name='name-that-is-not-declared';Reason='0/2/10';Location='Program.bas:3:5';Lines=@('Public Function Main() As Long','    Counted = 5','    Main = 42','End Function')},
 @{Name='default-type-by-letter';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('DefInt A-Z')+$main},
 @{Name='field-without-a-type';Reason='8/2/8';Location='Program.bas:3:';Lines=@('Private Type Pair','    First','End Type')+$main}
)
$wrong=New-Object 'System.Collections.Generic.List[string]'
foreach($case in $rejected){
 $manifest=New-Project $case.Name @() $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 if($result.Exit -ne 1 -or -not $result.Error.Contains('operation/code/reason '+$case.Reason+')') -or -not $result.Error.Contains($case.Location) -or (Test-Path -LiteralPath $output)){
  $wrong.Add($case.Name+': expected '+$case.Reason+' at '+$case.Location+', got exit '+$result.Exit+' '+$result.Error.Trim())
 }
 $script:assertions+=3
}
Require ($wrong.Count -eq 0) ($wrong -join ' | ')

# Different from Visual Basic: a variable of a declared type gets what a parameter without a type
# was given when the call has returned, so a call that fails leaves the variable as it was.
$manifest=New-Project 'failed-call' @() @('Private Sub Take(X)','    X = 5','    Err.Raise 5','End Sub','Public Function Main() As Long','    Dim L As Long','    On Error Resume Next','    L = 42','    Take L','    Main = L','End Function') '0'
$output=Join-Path (Split-Path $manifest) 'Probe.exe'
$result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
Require ($result.Exit -eq 0) ('The program with a failing call did not build: '+$result.Error)
$result=Run $output @() (Split-Path $manifest) 60000
Require ($result.Exit -eq 42) ('The variable handed to a call that failed is '+$result.Exit+', expected 42.')
Write-Output "PASS $script:assertions assertions: declarations without a type give what Visual Basic 6 gives, unoptimized and optimized; evidence: $evidence"
