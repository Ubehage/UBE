# Gate "internal errors" (Target-Design 5.8 and 9.3), VB6 build: a run-time error inside the
# compiler ends with "internal compiler error", the error and the phase, exit code 3, no
# output written, and never a VB6 message box or a crash. A test build of the seed (built
# with TestBuild=1) raises error 5 at the start of a chosen phase with /testfault:<phase>,
# and provokes a real VB6 error 7 there with /testfault:<phase>:outofmemory (a 40 GB array,
# which a 32-bit process can never hold), which must be reported as running out of memory,
# and a real error 28 with /testfault:<phase>:outofstack (recursion without end), reported as
# running out of stack. The production seed must refuse /testfault as an unknown option.
#
# "Nothing was written" cannot fail today: no code path of the compiler writes output yet.
# It becomes a real check when the passes write files.
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'faults'
$testSeed = New-SeedBuild -Folder (Join-Path $folder 'test') -TestBuild
$seed = New-SeedBuild -Folder (Join-Path $folder 'production')
$root = New-FakeRoot -Parent $folder -SeedExe $testSeed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$project = Join-Path $root 'work\Hello.UBE'
$outFolder = Join-Path $root 'out'
$output = Join-Path $outFolder 'Hello.exe'
$phases = [ordered]@{ optioncheck = 'option check'; rootsearch = 'root search'; llvmsearch = 'LLVM search'; load = 'load'; decode = 'decode'; scan = 'scan'; parse = 'parse'; collect = 'collect'; declare = 'declare'; bind = 'bind' }

# Without a fault the same command ends normally, so a fault is what makes the difference.
$run = Invoke-Program -Path $exe -Arguments @($project, '/out', $output) -WorkingDirectory $root
Test-Check ($run.ExitCode -eq 2 -and $run.Error -match 'passes are not built yet') 'without a fault the test build ends normally (exit code 2, passes not built)' (Format-Run $run)

foreach ($key in $phases.Keys) {
    $name = $phases[$key]
    $run = Invoke-Program -Path $exe -Arguments @($project, '/out', $output, "/testfault:$key") -WorkingDirectory $root
    Test-Check (-not $run.TimedOut) "/testfault:${key}: the seed ends by itself (no message box, no hang)" (Format-Run $run)
    Test-Check ($run.ExitCode -eq 3) "/testfault:${key}: exit code 3" (Format-Run $run)
    Test-Check ($run.Error -match '^internal compiler error: error 5 \(Invalid procedure call or argument\) during the ' + [regex]::Escape($name)) "/testfault:${key}: the message names the error and the $name" (Format-Run $run)
    Test-Check (-not (Test-Path -LiteralPath $outFolder)) "/testfault:${key}: nothing was written"

    $run = Invoke-Program -Path $exe -Arguments @($project, '/out', $output, "/testfault:${key}:outofmemory") -WorkingDirectory $root
    Test-Check ($run.ExitCode -eq 3 -and -not $run.TimedOut) "/testfault:${key}:outofmemory: exit code 3" (Format-Run $run)
    Test-Check ($run.Error -match ('^error: the compiler ran out of memory during the ' + [regex]::Escape($name) + ' \(error 7: Out of memory\)')) "/testfault:${key}:outofmemory: VB6's error 7 is reported as running out of memory" (Format-Run $run)
    Test-Check (-not (Test-Path -LiteralPath $outFolder)) "/testfault:${key}:outofmemory: nothing was written"

    $run = Invoke-Program -Path $exe -Arguments @($project, '/out', $output, "/testfault:${key}:outofstack") -WorkingDirectory $root
    Test-Check ($run.ExitCode -eq 3 -and -not $run.TimedOut) "/testfault:${key}:outofstack: exit code 3" (Format-Run $run)
    Test-Check ($run.Error -match ('^error: the compiler ran out of stack during the ' + [regex]::Escape($name) + ' \(error 28: ')) "/testfault:${key}:outofstack: VB6's error 28 is reported as running out of stack" (Format-Run $run)
    Test-Check (-not (Test-Path -LiteralPath $outFolder)) "/testfault:${key}:outofstack: nothing was written"
}

# A fault in the bootstrap chain (no project given): exit code 3, and neither the compiler
# nor a generation is written.
$bin = Join-Path $root 'bootstrap\bin'
foreach ($key in 'rootsearch', 'llvmsearch') {
    $run = Invoke-Program -Path $exe -Arguments @("/testfault:$key") -WorkingDirectory $bin
    Test-Check ($run.ExitCode -eq 3 -and $run.Error -match '^internal compiler error: error 5' -and -not $run.TimedOut) "chain with /testfault:${key}: internal compiler error, exit code 3" (Format-Run $run)
    Test-Check (-not (Test-Path -LiteralPath (Join-Path $bin 'UBE.exe')) -and -not (Test-Path -LiteralPath (Join-Path $bin 'generation-1'))) "chain with /testfault:${key}: no compiler and no generation written"
    $chainLog = Join-Path $bin 'bootstrap.log'
    Test-Check ($run.Error.Contains("The log is $chainLog")) "chain with /testfault:${key}: the message names the log" (Format-Run $run)
    $logText = ''
    if (Test-Path -LiteralPath $chainLog) { $logText = [IO.File]::ReadAllText($chainLog) }
    Test-Check ($logText -match 'Internal compiler error: error 5 \(Invalid procedure call or argument\)') "chain with /testfault:${key}: the log holds the internal error" $logText
    if (Test-Path -LiteralPath $chainLog) { Remove-Item -LiteralPath $chainLog }
}

# The production seed knows no /testfault.
$run = Invoke-Program -Path $seed -Arguments @($project, "/testfault:rootsearch") -WorkingDirectory $root
Test-Check ($run.ExitCode -eq 2 -and $run.Error -match 'unknown option /testfault:rootsearch') 'the production seed refuses /testfault as an unknown option' (Format-Run $run)
Complete-Gate
