<#
Runs the compiler's tests on the owner's PC, hidden (Agent-permissions.md).

  programs\<name>\  every program is built with the compiler, run, and its
                    output compared with expected.txt (and its exit code with
                    exitcode.txt, when there is one; otherwise 0).
  errors\<name>\    every program must fail to build with exit code 1 and
                    exactly the messages in expected.txt (paths shown from
                    the test's folder).

The compiler must never end with an internal error (exit code 3).
Built programs go to a folder in the temporary folder, never into the
repository.

  run-tests.ps1 [-Compiler <exe>] [-Only name1,name2]
#>
param(
    [string]$Compiler = '',
    [string[]]$Only = @()
)

$ErrorActionPreference = 'Stop'
$tests = $PSScriptRoot
$repo = (Resolve-Path (Join-Path $tests '..\..')).Path
if ($Compiler -eq '') { $Compiler = Join-Path $repo 'bootstrap\bin\UBE-Bootstrap.exe' }
if (-not (Test-Path $Compiler)) { Write-Output "The compiler $Compiler does not exist."; exit 2 }
$work = Join-Path ([IO.Path]::GetTempPath()) 'ube-tests'

# Runs a program hidden and gives its exit code and output.
function Invoke-Hidden([string]$Program, [string[]]$Arguments, [int]$Seconds = 120) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Program
    $info.Arguments = ($Arguments | ForEach-Object { if ($_ -match '[\s"]') { '"' + ($_ -replace '"', '\"') + '"' } else { $_ } }) -join ' '
    $info.UseShellExecute = $false
    $info.CreateNoWindow = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $process = [Diagnostics.Process]::Start($info)
    $out = $process.StandardOutput.ReadToEndAsync()
    $err = $process.StandardError.ReadToEndAsync()
    if (-not $process.WaitForExit($Seconds * 1000)) {
        $process.Kill()
        return [pscustomobject]@{ Code = -1; Output = ''; Errors = "did not finish within $Seconds seconds" }
    }
    $process.WaitForExit()
    return [pscustomobject]@{ Code = $process.ExitCode; Output = $out.Result; Errors = $err.Result }
}

function Get-Lines([string]$Text) {
    return @(($Text -replace "`r`n", "`n" -replace "`r", "`n").TrimEnd("`n") -split "`n" | Where-Object { $true })
}

$passed = 0
$failed = 0
$started = Get-Date

foreach ($folder in Get-ChildItem (Join-Path $tests 'programs') -Directory) {
    $name = $folder.Name
    if ($Only.Count -gt 0 -and $Only -notcontains $name) { continue }
    $project = Join-Path $folder.FullName "$name.UBE"
    $exe = Join-Path $work "programs\$name\$name.exe"
    $build = Invoke-Hidden $Compiler @($project, '/out', $exe, '/root', $repo)
    if ($build.Code -ne 0) {
        $failed++
        Write-Output "FAIL $name : the compiler ended with exit code $($build.Code)"
        Write-Output ($build.Output + $build.Errors)
        continue
    }
    $run = Invoke-Hidden $exe @() 30
    $expected = Get-Lines ([IO.File]::ReadAllText((Join-Path $folder.FullName 'expected.txt')))
    $actual = Get-Lines $run.Output
    $codeFile = Join-Path $folder.FullName 'exitcode.txt'
    $expectedCode = 0
    if (Test-Path $codeFile) { $expectedCode = [int]([IO.File]::ReadAllText($codeFile).Trim()) }
    $difference = Compare-Object $expected $actual -SyncWindow 0
    if ($difference -or $run.Code -ne $expectedCode -or $expected.Count -ne $actual.Count) {
        $failed++
        Write-Output "FAIL $name : exit code $($run.Code) (expected $expectedCode)"
        for ($line = 0; $line -lt [Math]::Max($expected.Count, $actual.Count); $line++) {
            $want = if ($line -lt $expected.Count) { $expected[$line] } else { '<none>' }
            $got = if ($line -lt $actual.Count) { $actual[$line] } else { '<none>' }
            if ($want -ne $got) { Write-Output ("  line {0}: expected {1}, got {2}" -f ($line + 1), $want, $got) }
        }
        continue
    }
    $passed++
    Write-Output "ok   $name"
}

foreach ($folder in Get-ChildItem (Join-Path $tests 'errors') -Directory) {
    $name = $folder.Name
    if ($Only.Count -gt 0 -and $Only -notcontains $name) { continue }
    $project = Join-Path $folder.FullName "$name.UBE"
    $exe = Join-Path $work "errors\$name\$name.exe"
    $build = Invoke-Hidden $Compiler @($project, '/out', $exe, '/root', $repo)
    $prefix = $folder.FullName + '\'
    $actual = Get-Lines (($build.Output + $build.Errors).Replace($prefix, ''))
    $expectedFile = Join-Path $folder.FullName 'expected.txt'
    $expected = @()
    if (Test-Path $expectedFile) { $expected = Get-Lines ([IO.File]::ReadAllText($expectedFile)) }
    $difference = Compare-Object $expected $actual -SyncWindow 0
    if ($build.Code -ne 1 -or $difference -or $expected.Count -ne $actual.Count) {
        $failed++
        Write-Output "FAIL $name : exit code $($build.Code) (expected 1)"
        $actual | ForEach-Object { Write-Output "  got: $_" }
        continue
    }
    $passed++
    Write-Output "ok   $name"
}

$seconds = [Math]::Round(((Get-Date) - $started).TotalSeconds, 1)
Write-Output "$passed passed, $failed failed ($seconds s)"
if ($failed -gt 0) { exit 1 }
exit 0
