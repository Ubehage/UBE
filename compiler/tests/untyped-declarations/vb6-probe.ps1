# Builds Untyped.bas and Holder.cls with Visual Basic 6, runs the program, and writes what it gives
# to vb6-results.txt beside this script. check.ps1 compares the compiler's answers with that file.
# Run this again only when one of the two sources changes; ../../../VB6.md describes the Visual
# Basic installation.
param(
 [string]$VB6='C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$name='UntypedProbe'
$work=Join-Path ([IO.Path]::GetTempPath()) ('ube untyped declarations vb6 '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $work
foreach($file in @('Untyped.bas','Holder.cls')){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $file) -Destination (Join-Path $work $file)}
$ansi=[Text.Encoding]::GetEncoding(1252)
$project=@('Type=Exe','Module=Untyped; Untyped.bas','Class=Holder; Holder.cls','Startup="Sub Main"',('Name="'+$name+'"'),('ExeName32="'+$name+'.exe"'),'CompilationType=0')
[IO.File]::WriteAllText((Join-Path $work ($name+'.vbp')),($project -join "`r`n")+"`r`n",$ansi)
# Visual Basic reports a failed build in a message box; the watcher closes it so that the log is written.
$dismiss=[IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../../../bootstrap/tools/dismiss-vb6-message.ps1'))
$watcher=Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList ('-NoProfile -File "'+$dismiss+'" -ParentId '+$PID)
$log=Join-Path $work 'build.log'
$build=Start-Process $VB6 -ArgumentList ('/make "'+(Join-Path $work ($name+'.vbp'))+'" /out "'+$log+'" /outdir "'+$work+'"') -PassThru
if(-not $build.WaitForExit(120000)){$build.Kill();throw 'Visual Basic did not finish.'}
$exe=Join-Path $work ($name+'.exe')
if(-not (Test-Path -LiteralPath $exe)){
 if(Test-Path -LiteralPath $log){Get-Content -LiteralPath $log}
 throw "Visual Basic did not build the program. Evidence: $work"
}
$run=Start-Process $exe -WorkingDirectory $work -PassThru
if(-not $run.WaitForExit(60000)){$run.Kill();throw 'The program did not finish.'}
$rows=[IO.File]::ReadAllLines((Join-Path $work 'results.txt'),$ansi)
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'vb6-results.txt'),($rows -join "`r`n")+"`r`n",(New-Object Text.UTF8Encoding($false)))
Write-Output ("Wrote "+$rows.Count+" rows to vb6-results.txt; evidence: $work")
