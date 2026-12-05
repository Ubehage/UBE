# Checks Empty and Null as values: Values.bas gives them to variables of each kind, hands them to
# the conversion functions, uses them as conditions and writes them as they stand, and each answer
# must be the one Visual Basic 6 gave for the same program (vb6-results.txt, written by
# vb6-probe.ps1), but for the differences listed below.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe',
 [int]$Show=0
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube variant values '+[guid]::NewGuid())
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

# Writes a project of the given source lines, or of a copy of a file of this folder, and returns its manifest.
function New-Project([string]$Name,[string]$SourceFile,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 if($SourceFile){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $SourceFile) -Destination (Join-Path $directory 'Program.bas')}
 else{[IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)}
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# What Visual Basic 6 gave, changed where the language differs from it:
# - Empty + 1 is a Long, because arithmetic on a narrow kind works as a Long (section 3.11 of
#   lang-doc/language-spec.md).
# - Hex, Oct and Str give a String here, so Null handed to them is error 94, as Visual Basic's
#   Hex$, Oct$ and Str$ answer; its Hex, Oct and Str give Null.
$expected=[IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'vb6-results.txt'),$utf8)
$changed=@{'written|4|2| 1'='written|4|3| 1';'converted|0|14|1|'='converted|0|14|E|94';'converted|0|15|1|'='converted|0|15|E|94';'converted|0|16|1|'='converted|0|16|E|94'}
$applied=0
for($index=0;$index -lt $expected.Count;$index++){
 if($changed.ContainsKey($expected[$index])){$expected[$index]=$changed[$expected[$index]];$applied++}
}
Require ($expected.Count -eq 186) ('vb6-results.txt has '+$expected.Count+' rows, expected 186.')
Require ($applied -eq $changed.Count) ('Only '+$applied+' of the '+$changed.Count+' known differences were found in vb6-results.txt.')

foreach($level in @('0','2')){
 $manifest=New-Project ('values-o'+$level) 'Values.bas' @() $level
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

# Empty and Null are made when the statement runs, so a constant cannot be one of them; the refusal
# names the place.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='null-in-a-constant';Reason='0/11/27';Location='Program.bas:2:';Lines=@('Private Const Unknown = Null')+$main},
 @{Name='empty-in-a-constant';Reason='0/11/27';Location='Program.bas:2:';Lines=@('Private Const Nothing_Yet = Empty')+$main}
)
$wrong=New-Object 'System.Collections.Generic.List[string]'
foreach($case in $rejected){
 $manifest=New-Project $case.Name '' $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 if($result.Exit -ne 1 -or -not $result.Error.Contains('operation/code/reason '+$case.Reason+')') -or -not $result.Error.Contains($case.Location) -or (Test-Path -LiteralPath $output)){
  $wrong.Add($case.Name+': expected '+$case.Reason+' at '+$case.Location+', got exit '+$result.Exit+' '+$result.Error.Trim())
 }
 $script:assertions+=3
}
Require ($wrong.Count -eq 0) ($wrong -join ' | ')
Write-Output "PASS $script:assertions assertions: Empty and Null as values give what Visual Basic 6 gives, unoptimized and optimized; evidence: $evidence"
