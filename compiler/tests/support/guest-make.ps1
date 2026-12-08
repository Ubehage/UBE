<#
Runs inside the build machine. Makes one VB6 project with VB6.EXE /make, lets
dismiss-vb6-message.ps1 close the harmless start-up boxes of that VB6 only, and
always ends the VB6 it started. VB6 writes its own log to -Log.

  powershell -File guest-make.ps1 -Project C:\...\X.vbp -Log C:\...\X.log
Exit code: 0 made, 1 VB6 reported errors, 2 VB6 did not finish in time.
#>
param(
    [Parameter(Mandatory = $true)][string]$Project,
    [Parameter(Mandatory = $true)][string]$Log,
    [int]$TimeoutSeconds = 300
)

$ErrorActionPreference = 'Stop'
$vb6Path = 'C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE'
$dismisser = Join-Path $PSScriptRoot 'dismiss-vb6-message.ps1'

if (Test-Path $Log) { Remove-Item $Log -Force }
$vb6 = Start-Process -FilePath $vb6Path -ArgumentList '/make', ('"' + $Project + '"'), '/out', ('"' + $Log + '"') -PassThru
$watcher = $null
try {
    $watcher = Start-Process powershell -WindowStyle Hidden -PassThru -ArgumentList @(
        '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', ('"' + $dismisser + '"'),
        '-ParentId', $PID, '-TargetId', $vb6.Id)
    if (-not $vb6.WaitForExit($TimeoutSeconds * 1000)) {
        Write-Output "VB6 did not finish within $TimeoutSeconds seconds."
        exit 2
    }
}
finally {
    if (-not $vb6.HasExited) { Stop-Process -Id $vb6.Id -Force }
    if ($null -ne $watcher -and -not $watcher.HasExited) { Stop-Process -Id $watcher.Id -Force }
}

$text = ''
if (Test-Path $Log) { $text = [IO.File]::ReadAllText($Log); Write-Output $text.TrimEnd() }
if ($text -match 'succeeded') { exit 0 }
exit 1
