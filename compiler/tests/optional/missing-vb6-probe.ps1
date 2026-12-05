# Builds Missing.bas with Visual Basic 6, runs it, and writes what it gives to missing-vb6-results.txt
# beside this script. check.ps1 compares the compiler's answers with that file. Run this again only
# when Missing.bas changes; ../../../VB6.md describes the Visual Basic installation.
param(
 [string]$VB6='C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$name='MissingProbe'
$work=Join-Path ([IO.Path]::GetTempPath()) ('ube optional missing vb6 '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $work
Copy-Item -LiteralPath (Join-Path $PSScriptRoot 'Missing.bas') -Destination (Join-Path $work 'Missing.bas')
$ansi=[Text.Encoding]::GetEncoding(1252)
$project=@('Type=Exe','Module=Missing; Missing.bas','Startup="Sub Main"',('Name="'+$name+'"'),('ExeName32="'+$name+'.exe"'),'CompilationType=0')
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
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'missing-vb6-results.txt'),($rows -join "`r`n")+"`r`n",(New-Object Text.UTF8Encoding($false)))
Write-Output ("Wrote "+$rows.Count+" rows to missing-vb6-results.txt; evidence: $work")
