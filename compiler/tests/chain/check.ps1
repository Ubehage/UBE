# Gate "chain" (Target-Design 5.1-5.3 and 9.3), as far as it can run before the compiler's
# passes exist: the seed started without a project runs the bootstrap chain. Every failure
# ends with a message on standard error, the log bootstrap.log, a non-zero exit code and
# no bootstrap\bin\UBE.exe; a UBE.exe from an earlier run stays as it was.
#
# The runs use a folder laid out like a clone (std-lib\UBECore.UBE, bootstrap\bin\ with the
# seed) so that the repository's own bootstrap\bin is not touched:
# - compiler\Compiler.UBE missing: the chain names it and stops before step 1;
# - compiler\Compiler.UBE present: step 1 runs the seed as a child process under its time
#   limit, which fails (today its own source cannot be bound yet: the UBE host and the
#   library's VB6 functions come in later steps, compiler\Progress.md); the chain reports step 1 failed,
#   with the child's output, and the log holds the command, the output and the exit code;
# - the seed copied where no root is above it: the root search's message with the hint of
#   5.2, the log beside the seed; with /root <clone> the chain runs from there;
# - /root given twice, and /llvm naming a folder without LLVM.
# The full chain (three generations, byte comparisons, negative control) is step S6.
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'chain'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$bin = Join-Path $root 'bootstrap\bin'
$exe = Join-Path $bin 'UBE-Bootstrap.exe'
$log = Join-Path $bin 'bootstrap.log'
$compiler = Join-Path $bin 'UBE.exe'

# Checks what every failed chain must leave: a message, exit code 2, the log, no UBE.exe.
function Test-FailedChain([string]$Name, $Run, [string]$Pattern, [string]$LogPath, [string]$CompilerPath) {
    Test-Check (-not $Run.TimedOut -and $Run.ExitCode -eq 2) "${Name}: the chain ends by itself with exit code 2" (Format-Run $Run)
    Test-Check ($Run.Output -match '^UBE bootstrap\r\n') "${Name}: the chain prints its heading" (Format-Run $Run)
    Test-Check ($Run.Error -match $Pattern) "${Name}: the message says what failed" (Format-Run $Run)
    Test-Check ($Run.Error.Contains("The log is $LogPath") -and $Run.Error -match 'Nothing was written to bootstrap\\bin\\UBE\.exe') "${Name}: the message names the log and says UBE.exe was not written" (Format-Run $Run)
    $logText = ''
    if (Test-Path -LiteralPath $LogPath) { $logText = [IO.File]::ReadAllText($LogPath) }
    Test-Check ($logText -match '^UBE bootstrap' -and $logText -match 'Error: ') "${Name}: the log is written and holds the error" $logText
    Test-Check (-not (Test-Path -LiteralPath $CompilerPath)) "${Name}: no UBE.exe is written"
    Test-Check ($Run.Error + $Run.Output -notmatch 'Run-time error') "${Name}: no VB6 run-time error"
}

# compiler\Compiler.UBE missing.
$run = Invoke-Program -Path $exe -WorkingDirectory $bin
Test-FailedChain 'Compiler.UBE missing' $run 'compiler\\Compiler\.UBE is missing in ' $log $compiler
Test-Check ($run.Output.Contains("Root:     $root`r`n") -and $run.Output -match 'LLVM:     .+ \(clang 23\.') 'Compiler.UBE missing: the root and LLVM are printed as found' (Format-Run $run)
Test-Check (-not (Test-Path -LiteralPath (Join-Path $bin 'generation-1'))) 'Compiler.UBE missing: no generation is started'

# compiler\Compiler.UBE present: step 1 runs and fails (exit code 1 with diagnostics, or 2
# when the passes are not built).
# A UBE.exe from an earlier run must stay as it was.
$null = New-Item -ItemType Directory -Path (Join-Path $root 'compiler')
Copy-Item -LiteralPath (Join-Path (Get-UbeRoot) 'compiler\Compiler.UBE') -Destination (Join-Path $root 'compiler\Compiler.UBE')
# Its sources, which the seed reads (P0) and works through.
Copy-Item -LiteralPath (Join-Path (Get-UbeRoot) 'compiler\src') -Destination (Join-Path $root 'compiler\src') -Recurse
Copy-Item -LiteralPath (Join-Path (Get-UbeRoot) 'compiler\host') -Destination (Join-Path $root 'compiler\host') -Recurse
$run = Invoke-Program -Path $exe -WorkingDirectory $bin
Test-FailedChain 'step 1 fails' $run 'building generation 1 failed with exit code [12]\. The compiler wrote:\r\n  \S' $log $compiler
Test-Check ($run.Output -match 'Step 1 of 3: the seed builds generation 1 \.\.\. +failed\r\n') 'step 1 fails: the step''s line ends with "failed"' (Format-Run $run)
$logText = [IO.File]::ReadAllText($log)
$command = "Command: $exe $(Join-Path $root 'compiler\Compiler.UBE') /out $(Join-Path $bin 'generation-1\UBE.exe') /opt:2 /root $root /llvm "
Test-Check ($logText.Contains($command) -and $logText -match 'Output:\r\n\S' -and $logText -match 'Exit code [12], \d+ ms') 'step 1 fails: the log holds the command, its output, its exit code and its time' $logText
Test-Check (-not (Test-Path -LiteralPath (Join-Path $bin 'generation-1\UBE.exe'))) 'step 1 fails: generation 1 is not written'

# Files of an earlier run must not pass for a step's output: each step deletes its
# generation's UBE.exe and UBE.pdb before the builder runs.
$staleExe = Join-Path $bin 'generation-1\UBE.exe'
$stalePdb = Join-Path $bin 'generation-1\UBE.pdb'
[IO.File]::WriteAllBytes($staleExe, [byte[]](9, 9))
[IO.File]::WriteAllBytes($stalePdb, [byte[]](9, 9))
$run = Invoke-Program -Path $exe -WorkingDirectory $bin
Test-Check ($run.ExitCode -eq 2 -and -not (Test-Path -LiteralPath $staleExe) -and -not (Test-Path -LiteralPath $stalePdb)) 'step 1 deletes the generation files of an earlier run before it builds' (Format-Run $run)
# When those files cannot be deleted (held open here without sharing delete), the chain stops.
[IO.File]::WriteAllBytes($staleExe, [byte[]](9, 9))
$holder = [IO.File]::Open($staleExe, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
try {
    $run = Invoke-Program -Path $exe -WorkingDirectory $bin
} finally {
    $holder.Close()
}
Test-FailedChain 'stale generation file cannot be deleted' $run ('cannot delete ' + [regex]::Escape($staleExe)) $log $compiler
Test-Check ([IO.File]::ReadAllText($log) -notmatch 'Command: ') 'stale generation file cannot be deleted: the builder is not started' ([IO.File]::ReadAllText($log))
Remove-Item -LiteralPath $staleExe
$earlier = [byte[]](1, 2, 3, 4)
[IO.File]::WriteAllBytes($compiler, $earlier)
$run = Invoke-Program -Path $exe -WorkingDirectory $bin
$kept = [IO.File]::ReadAllBytes($compiler)
Test-Check ($run.ExitCode -eq 2 -and $kept.Length -eq 4 -and $kept[0] -eq 1 -and $kept[3] -eq 4) 'step 1 fails: a UBE.exe from an earlier run stays as it was' (Format-Run $run)
Remove-Item -LiteralPath $compiler

# The seed saved where no root is above it.
$lonely = Join-Path $folder 'lonely\deep'
$null = New-Item -ItemType Directory -Path $lonely
$lonelyExe = Join-Path $lonely 'UBE-Bootstrap.exe'
Copy-Item -LiteralPath $seed -Destination $lonelyExe
$run = Invoke-Program -Path $lonelyExe -WorkingDirectory $lonely
Test-FailedChain 'root not found' $run 'the UBE root was not found[\s\S]*Put UBE-Bootstrap\.exe in bootstrap\\bin of the clone, or run it with /root <clone folder>\.' (Join-Path $lonely 'bootstrap.log') (Join-Path $lonely 'UBE.exe')
Remove-Item -LiteralPath $log
$run = Invoke-Program -Path $lonelyExe -Arguments @('/root', $root) -WorkingDirectory $lonely
Test-FailedChain 'seed elsewhere, /root given' $run 'building generation 1 failed with exit code [12]' $log $compiler
Test-Check ($run.Output.Contains("Root:     $root`r`n")) 'seed elsewhere, /root given: the chain uses the root given' (Format-Run $run)

# Wrong chain options.
$run = Invoke-Program -Path $exe -Arguments @('/root', $root, '/root', $root) -WorkingDirectory $bin
Test-FailedChain '/root twice' $run 'the option /root is given more than once' $log $compiler
$emptyLlvm = Join-Path $folder 'empty-llvm'
$null = New-Item -ItemType Directory -Path $emptyLlvm
$run = Invoke-Program -Path $exe -Arguments @('/llvm', $emptyLlvm) -WorkingDirectory $bin
Test-FailedChain '/llvm without LLVM' $run 'lacks clang\.exe, lld-link\.exe, llvm-dlltool\.exe' $log $compiler
Complete-Gate
