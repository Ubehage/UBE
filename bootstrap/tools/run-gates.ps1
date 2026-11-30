# Runs every test gate in the repository once and records which pass.
#
# A gate is a check script under bootstrap/tests, compiler/tests, runtime/tests or
# std-lib/tests. Each gate runs in its own process with the supplied compiler and
# seed. Results go to results.tsv in -Output, with one log per gate beside it.
# The script exits 0 only when no gate failed or timed out.
param(
    [Parameter(Mandatory=$true)][string]$CompilerExe,
    [Parameter(Mandatory=$true)][string]$BootstrapExe,
    [Parameter(Mandatory=$true)][string]$Output,
    [string]$Filter = '',
    [int]$TimeoutSeconds = 1500
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$CompilerExe = [IO.Path]::GetFullPath($CompilerExe)
$BootstrapExe = [IO.Path]::GetFullPath($BootstrapExe)
foreach ($path in $CompilerExe, $BootstrapExe) {
    if (-not (Test-Path -LiteralPath $path -PathType Leaf)) { throw "Executable was not found: $path" }
}
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw "Output folder already exists: $Output" }
$null = New-Item -ItemType Directory -Path $Output
$results = Join-Path $Output 'results.tsv'

# Appends one result line; tabs inside a field would break the table.
function Add-Result([string]$Status, [string]$Exit, [string]$Seconds, [string]$Script, [string]$Note) {
    $line = @($Status, $Exit, $Seconds, $Script, ($Note -replace "[`t`r`n]+", ' ')) -join "`t"
    Add-Content -LiteralPath $results -Value $line -Encoding UTF8
}
Set-Content -LiteralPath $results -Value "status`texit`tseconds`tscript`tnote" -Encoding UTF8

# Scripts in the test folders that are helpers, oracles, benchmarks, or reproductions
# of earlier behavior. They are not gates and are listed as skipped.
$notGates = 'fault-tail|oracle|probe-|storage-profile|performance[\\/]check|floating-vectors|NativeMemory|baseline|rebuild-check' +
    '|ide-context[\\/]admission-check|managed-text[\\/]admission-check'
# Gates whose file name does not contain "check".
$alsoGates = 'arithmetic.ps1', 'formatting.ps1', 'power.ps1', 'integer-conversions.ps1', 'construct-diagnostics.ps1', 'counted-boundaries.ps1'
# Parameters this script can supply to a gate.
$supplied = @{ CompilerExe = $CompilerExe; BootstrapExe = $BootstrapExe; SeedExe = $BootstrapExe }

$scripts = foreach ($folder in 'bootstrap\tests', 'compiler\tests', 'runtime\tests', 'std-lib\tests') {
    Get-ChildItem -LiteralPath (Join-Path $root $folder) -Recurse -Filter *.ps1
}
# Many gates start VB6, which sometimes opens a harmless message box and waits. The
# watcher closes that box; it ends by itself when this script ends.
$watcher = Join-Path $PSScriptRoot 'dismiss-vb6-message.ps1'
$null = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $watcher + '" -ParentId ' + $PID)

$failed = 0
$number = 0
foreach ($script in ($scripts | Sort-Object FullName)) {
    $relative = $script.FullName.Substring($root.Length).TrimStart('\', '/')
    if ($Filter -and $relative -notmatch $Filter) { continue }
    $isGate = ($script.Name -like '*check*') -or ($alsoGates -contains $script.Name)
    if (-not $isGate -or $relative -match $notGates) {
        Add-Result 'SKIP' '' '' $relative 'not a gate: helper, oracle, benchmark or reproduction of earlier behavior'
        continue
    }
    $parameters = $null
    try { $parameters = (Get-Command -Name $script.FullName).Parameters } catch { $parameters = $null }
    if ($null -eq $parameters) {
        Add-Result 'SKIP' '' '' $relative 'its parameters could not be read'
        continue
    }
    $arguments = @()
    $missing = @()
    foreach ($name in $parameters.Keys) {
        $mandatory = $false
        foreach ($attribute in $parameters[$name].Attributes) {
            if ($attribute -is [System.Management.Automation.ParameterAttribute] -and $attribute.Mandatory) { $mandatory = $true }
        }
        if ($supplied.ContainsKey($name)) { $arguments += @("-$name", ('"' + $supplied[$name] + '"')) }
        elseif ($mandatory) { $missing += $name }
    }
    if ($missing.Count -gt 0) {
        Add-Result 'SKIP' '' '' $relative "needs input produced by another gate: $($missing -join ', ')"
        continue
    }
    $number++
    $log = Join-Path $Output ('{0:000}-{1}.log' -f $number, ($relative -replace '[\\/]', '_'))
    $errorLog = $log + '.err'
    $argumentText = '-NoProfile -ExecutionPolicy Bypass -File "' + $script.FullName + '" ' + ($arguments -join ' ')
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = Start-Process -FilePath 'powershell.exe' -ArgumentList $argumentText -WorkingDirectory $root -NoNewWindow -PassThru -RedirectStandardOutput $log -RedirectStandardError $errorLog
    # Reading the handle now keeps the exit code available after the process ends.
    $null = $process.Handle
    $status = 'PASS'
    $exit = ''
    if (-not $process.WaitForExit($TimeoutSeconds * 1000)) {
        try { & taskkill.exe /PID $process.Id /T /F | Out-Null } catch { }
        $status = 'TIMEOUT'
    } else {
        $process.WaitForExit()
        $exit = [string]$process.ExitCode
        if ($process.ExitCode -ne 0) { $status = 'FAIL' }
    }
    $note = ''
    if ($status -ne 'PASS') {
        $failed++
        $tail = @()
        if (Test-Path -LiteralPath $errorLog) { $tail += @(Get-Content -LiteralPath $errorLog -TotalCount 2) }
        if (Test-Path -LiteralPath $log) { $tail += @(Get-Content -LiteralPath $log -Tail 1) }
        $note = ($tail -join ' | ')
        if ($note.Length -gt 300) { $note = $note.Substring(0, 300) }
    }
    Add-Result $status $exit ([string][int]$timer.Elapsed.TotalSeconds) $relative $note
    Write-Output "$status $relative"
}
Write-Output "Results: $results"
if ($failed -gt 0) { Write-Output "$failed gate(s) failed or timed out."; exit 1 }
exit 0
