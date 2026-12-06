# Runs the test gates of the repository and records which pass.
#
# A gate is a folder under compiler\tests or std-lib\tests that holds check.ps1 (and a
# README.md saying what it checks). Each gate runs whole, in its own PowerShell process,
# with the repository root as its working folder. Results go to results.tsv in -Output,
# with one log per gate beside it. The script exits 0 only when no gate failed or timed out.
#
# -Since <git revision> runs only the gates that the files changed since that revision can
# affect (the working tree compared with the revision, and files git does not know yet).
# The other gates are listed as UNAFFECTED. Without -Since every gate runs. -List runs
# nothing and lists the gates that would run as LISTED. -Filter runs only the gates whose
# folder path matches the regular expression.
#
# What a gate depends on: its own folder, compiler\tests\support\, and the paths named on a
# line of its check.ps1 that starts with "# Gate sources:" (separated by spaces; a path
# ending in / is a folder). Without such a line a gate depends on everything that makes up
# the compiler: bootstrap\, compiler\src\, compiler\host\, compiler\Compiler.UBE and std-lib\.
param(
    [string]$Output = '',
    [string]$Filter = '',
    [string]$Since = '',
    [switch]$List,
    [int]$TimeoutSeconds = 1500
)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..'))
if (-not $Output) { $Output = Join-Path ([IO.Path]::GetTempPath()) ('ube-gates-' + (Get-Date -Format 'yyyyMMdd-HHmmss')) }
$Output = [IO.Path]::GetFullPath($Output)
if (Test-Path -LiteralPath $Output) { throw "Output folder already exists: $Output" }
$null = New-Item -ItemType Directory -Path $Output
$results = Join-Path $Output 'results.tsv'

# Appends one result line; tabs inside a field would break the table.
function Add-Result([string]$Status, [string]$Exit, [string]$Seconds, [string]$Gate, [string]$Note) {
    $line = @($Status, $Exit, $Seconds, $Gate, ($Note -replace "[`t`r`n]+", ' ')) -join "`t"
    Add-Content -LiteralPath $results -Value $line -Encoding UTF8
}
Set-Content -LiteralPath $results -Value "status`texit`tseconds`tgate`tnote" -Encoding UTF8

$productSources = 'bootstrap/', 'compiler/src/', 'compiler/host/', 'compiler/Compiler.UBE', 'std-lib/'

# The gate scripts: check.ps1 directly inside a folder of compiler\tests or std-lib\tests.
$gates = foreach ($folder in 'compiler\tests', 'std-lib\tests') {
    $path = Join-Path $root $folder
    if (Test-Path -LiteralPath $path) {
        foreach ($gateFolder in Get-ChildItem -LiteralPath $path -Directory) {
            $script = Join-Path $gateFolder.FullName 'check.ps1'
            if (Test-Path -LiteralPath $script) { Get-Item -LiteralPath $script }
        }
    }
}

# The files and folders (ending in /) whose change can change the result of a gate.
function Get-GateSources([IO.FileInfo]$Script) {
    $sources = New-Object 'System.Collections.Generic.List[string]'
    $sources.Add($Script.DirectoryName.Substring($root.Length).TrimStart('\', '/').Replace('\', '/') + '/')
    $sources.Add('compiler/tests/support/')
    $declared = @(Get-Content -LiteralPath $Script.FullName | Where-Object { $_ -match '^#\s*Gate sources:' })
    if ($declared.Count -eq 0) {
        $sources.AddRange([string[]]$productSources)
    } else {
        foreach ($line in $declared) {
            foreach ($item in (($line -replace '^#\s*Gate sources:', '').Trim() -split '\s+')) {
                if ($item) { $sources.Add($item.Replace('\', '/')) }
            }
        }
    }
    return $sources.ToArray()
}

# The files changed since the revision, with forward slashes.
$changed = $null
if ($Since) {
    $changed = @(& git -C $root diff --name-only $Since --)
    if ($LASTEXITCODE -ne 0) { throw "git could not compare the working tree with: $Since" }
    $changed += @(& git -C $root ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'git could not list the files it does not know.' }
    $changed = @($changed | Where-Object { $_ } | ForEach-Object { $_.Replace('\', '/') })
    Write-Output "Changed files since ${Since}: $($changed.Count)"
}

# Tells whether one of the changed files is one of the sources.
function Test-Affected([string[]]$Sources) {
    foreach ($path in $changed) {
        foreach ($source in $Sources) {
            if ($source.EndsWith('/')) {
                if ($path.StartsWith($source, [StringComparison]::OrdinalIgnoreCase)) { return $true }
            } elseif ([string]::Equals($path, $source, [StringComparison]::OrdinalIgnoreCase)) { return $true }
        }
    }
    return $false
}

# VB6 sometimes opens a harmless message box when it starts and waits (VB6.md). Each gate
# that starts VB6 also starts a watcher for that one VB6 process (gate-support.ps1,
# Start-Vb6MessageWatcher), so no VB6 that a person uses is touched.

$failed = 0
$number = 0
foreach ($script in ($gates | Sort-Object FullName)) {
    $gate = $script.DirectoryName.Substring($root.Length).TrimStart('\', '/')
    if ($Filter -and $gate -notmatch $Filter) { continue }
    if ($null -ne $changed -and -not (Test-Affected (Get-GateSources $script))) {
        Add-Result 'UNAFFECTED' '' '' $gate "no file changed since $Since can change its result"
        continue
    }
    if ($List) {
        Add-Result 'LISTED' '' '' $gate ''
        Write-Output "LISTED $gate"
        continue
    }
    $number++
    $log = Join-Path $Output ('{0:000}-{1}.log' -f $number, ($gate -replace '[\\/]', '_'))
    $errorLog = $log + '.err'
    $argumentText = '-NoProfile -NonInteractive -ExecutionPolicy Bypass -File "' + $script.FullName + '"'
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
    Add-Result $status $exit ([string][int]$timer.Elapsed.TotalSeconds) $gate $note
    Write-Output "$status $gate"
}
Write-Output "Results: $results"
if ($failed -gt 0) { Write-Output "$failed gate(s) failed or timed out."; exit 1 }
exit 0
