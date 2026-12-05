# Checks Optional parameters that are a Variant and IsMissing: Missing.bas leaves arguments out and
# gives them, and each answer must be the one Visual Basic 6 gave for the same program
# (missing-vb6-results.txt, written by missing-vb6-probe.ps1).
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe',
 [int]$Show=0
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube optional missing '+[guid]::NewGuid())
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
# - CStr of a value that was left out is error 13, as every other use of it is. Visual Basic gives
#   the text "Error 448": an error value as a text, which waits for CVErr.
$expected=[IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'missing-vb6-results.txt'),$utf8)
$changed=@{'use|10|8|[Error 448]'='use|10|E|13'}
$applied=0
for($index=0;$index -lt $expected.Count;$index++){
 if($changed.ContainsKey($expected[$index])){$expected[$index]=$changed[$expected[$index]];$applied++}
}
Require ($applied -eq $changed.Count) ('Only '+$applied+' of the '+$changed.Count+' known differences were found in missing-vb6-results.txt.')
Require ($expected.Count -eq 42) ('missing-vb6-results.txt has '+$expected.Count+' rows, expected 42.')

foreach($level in @('0','2')){
 $manifest=New-Project ('missing-o'+$level) 'Missing.bas' @() $level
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

# Empty and Null are the default of a Variant only; the refusal names the place.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='null-as-the-default-of-a-number';Reason='0/11/10';Location='Program.bas:2:';Lines=@('Private Sub Take(Optional ByVal L As Long = Null)','End Sub')+$main},
 @{Name='optional-array-without-a-type';Reason='0/3/25';Location='Program.bas:2:';Lines=@('Private Sub Take(Optional Row())','End Sub')+$main}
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
Write-Output "PASS $script:assertions assertions: Optional on a Variant and IsMissing give what Visual Basic 6 gives, unoptimized and optimized; evidence: $evidence"
