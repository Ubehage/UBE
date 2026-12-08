# Gate "command line" (Target-Design 5.11, 5.9 and 9.3 "root and LLVM"), VB6 build: the
# seed, given arguments, is the compiler with UBE.exe's command line. Every option is tried
# valid and invalid; the project file missing or wrong; the UBE root found from the
# compiler's folder, given with /root, wrong, and not found when the compiler is copied
# elsewhere; LLVM given with /llvm, missing, found under the root, and fake clang.exe
# programs that report another major version, report no version, fail or hang. Each run
# must end by itself with the expected exit code and message, never with a message box.
#
# The compiler's passes are not built, so a valid command ends with exit code 2 and "the
# compiler's passes are not built yet"; an invalid one with exit code 2 and its own message.
#
# The fake clang.exe programs are small .NET console programs compiled here by PowerShell's
# Add-Type; the version check runs "clang.exe --version" and reads its output, so a .cmd
# file would not be run.
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'cmd'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$project = Join-Path $root 'work\Hello.UBE'
$llvm = Get-LlvmFolder
$outside = Join-Path $folder 'outside'
$null = New-Item -ItemType Directory -Path $outside
$notBuilt = "passes are not built yet"

# Runs the seed (or another copy) and checks the exit code and a pattern in its output. The
# run is kept in $script:LastRun.
function Test-Run([string]$Description, [string[]]$Arguments, [int]$ExitCode, [string]$Pattern, [string]$Program = $exe, [string]$Folder = $outside, [hashtable]$Environment = @{}, [int]$TimeoutSeconds = 60) {
    $run = Invoke-Program -Path $Program -Arguments $Arguments -WorkingDirectory $Folder -Environment $Environment -TimeoutSeconds $TimeoutSeconds
    $text = $run.Output + $run.Error
    $ok = (-not $run.TimedOut) -and ($run.ExitCode -eq $ExitCode) -and ($text -match $Pattern) -and ($text -notmatch 'Run-time error')
    Test-Check $ok $Description (Format-Run $run)
    $script:LastRun = $run
}

# Fake clang.exe programs: each prints a text, waits and ends with an exit code. With
# -StartsChild it first starts a copy of itself that only waits, as a tool that starts
# another process does; that child must be ended with it when its time limit passes.
function New-FakeLlvm([string]$Name, [string]$Text, [int]$ExitCode = 0, [int]$SleepMilliseconds = 0, [switch]$StartsChild) {
    $bin = Join-Path $folder "fake-$Name"
    $null = New-Item -ItemType Directory -Path $bin
    $class = 'FakeClang' + ($Name -replace '[^A-Za-z0-9]', '')
    $child = ''
    if ($StartsChild) {
        $child = 'if (arguments.Length > 0 && arguments[0] == "child") { System.Threading.Thread.Sleep(120000); return 0; } ' +
            'var child = new System.Diagnostics.ProcessStartInfo(System.Reflection.Assembly.GetEntryAssembly().Location, "child"); ' +
            'child.UseShellExecute = false; child.CreateNoWindow = true; System.Diagnostics.Process.Start(child); '
    }
    $source = "public static class $class { public static int Main(string[] arguments) { $child System.Console.Out.Write(`"$Text`"); System.Threading.Thread.Sleep($SleepMilliseconds); return $ExitCode; } }"
    Add-Type -TypeDefinition $source -OutputAssembly (Join-Path $bin 'clang.exe') -OutputType ConsoleApplication
    foreach ($tool in 'lld-link.exe', 'llvm-dlltool.exe') { Copy-Item -LiteralPath (Join-Path $bin 'clang.exe') -Destination (Join-Path $bin $tool) }
    return $bin
}
$fake22 = New-FakeLlvm 'v22' 'clang version 22.1.0\nTarget: x86_64-pc-windows-msvc\n'
$fake23 = New-FakeLlvm 'v23' 'clang version 23.0.0\nTarget: x86_64-pc-windows-msvc\n'
$fakeVendor = New-FakeLlvm 'vendor' 'Vendor clang version 23.1.3 (build 7)\n'
$fakeSilent = New-FakeLlvm 'silent' 'hello\n'
$fakeFailing = New-FakeLlvm 'failing' 'cannot start\n' 1
$fakeHanging = New-FakeLlvm 'hanging' '' 0 120000
$fakeParent = New-FakeLlvm 'parent' '' 0 120000 -StartsChild
$emptyLlvm = Join-Path $folder 'empty-llvm'
$null = New-Item -ItemType Directory -Path $emptyLlvm
$clangOnly = Join-Path $folder 'clang-only'
$null = New-Item -ItemType Directory -Path $clangOnly
Copy-Item -LiteralPath (Join-Path $fake23 'clang.exe') -Destination $clangOnly

# A valid command, and each option given validly.
Test-Run 'a project alone: the command is valid' @($project) 2 $notBuilt
$valid = @(
    @('/out', (Join-Path $folder 'Hello.exe')), @('/opt:0'), @('/opt:2'), @('/opt:s'), @('/OPT:S'), @('/jobs', '4'),
    @('/root', $root), @('/llvm', $llvm), @('/timings'),
    @('/dump:lowered'), @('/nocache'), @('/timelimit', '60'), @('/maxerrors', '5'), @('/jobs', '2147483647')
)
foreach ($option in $valid) {
    Test-Run "valid option $($option -join ' ')" (@($project) + $option) 2 $notBuilt
}
# /dump:tokens, /dump:syntax, /dump:symbols and /dump:bound alone are built (P1, P3-P7): the build
# ends after the dump with exit code 0.
Test-Run 'valid option /dump:tokens' @($project, '/dump:tokens') 0 '== .*Hello\.bas'
Test-Run 'valid option /dump:syntax' @($project, '/dump:syntax') 0 '== .*Hello\.bas'
Test-Run 'valid option /dump:symbols' @($project, '/dump:symbols') 0 '== .*Hello\.bas'
Test-Run 'valid option /dump:bound' @($project, '/dump:bound') 0 '== .*Hello\.bas'
Test-Run 'every option at once, options before the project' @('/out', (Join-Path $folder 'Hello.exe'), '/opt:2', '/jobs', '3', '/root', $root, '/llvm', $llvm, '/timings', '/dump:tokens', '/dump:syntax', '/dump:symbols', '/dump:bound', '/dump:lowered', '/nocache', '/timelimit', '10', '/maxerrors', '1', $project) 2 $notBuilt
Test-Run 'a relative project path from the current folder' @('Hello.UBE') 2 $notBuilt -Folder (Join-Path $root 'work')

# Invalid options and values.
$invalid = @(
    @{ A = @('/opt:1'); P = 'unknown optimisation level /opt:1; use /opt:0, /opt:2 or /opt:s' },
    @{ A = @('/opt:'); P = 'unknown optimisation level /opt:' },
    @{ A = @('/opt'); P = 'unknown optimisation level /opt;' },
    @{ A = @('/dump:foo'); P = 'unknown dump /dump:foo; use /dump:tokens' },
    @{ A = @('/dump'); P = 'unknown dump /dump;' },
    @{ A = @('/foo'); P = 'unknown option /foo' },
    @{ A = @('-out', 'x.exe'); P = 'only one project can be built at a time' },
    @{ A = @('/jobs', '0'); P = 'the option /jobs needs a whole number from 1 to 2147483647, not "0"' },
    @{ A = @('/jobs', '-1'); P = 'the option /jobs needs a whole number from 1 to 2147483647, not "-1"' },
    @{ A = @('/jobs', 'abc'); P = 'not "abc"' },
    @{ A = @('/jobs', '2147483648'); P = 'not "2147483648"' },
    @{ A = @('/jobs', '99999999999999999999'); P = 'not "99999999999999999999"' },
    @{ A = @('/jobs', '1.5'); P = 'not "1.5"' },
    @{ A = @('/jobs'); P = 'the option /jobs needs a number of threads' },
    @{ A = @('/out'); P = 'the option /out needs the file to write' },
    @{ A = @('/out', '/jobs', '2'); P = 'the option /out needs the file to write, but was followed by "/jobs"' },
    @{ A = @('/root'); P = 'the option /root needs a folder' },
    @{ A = @('/llvm'); P = 'the option /llvm needs a folder' },
    @{ A = @('/timelimit', '0'); P = 'the option /timelimit needs a whole number' },
    @{ A = @('/timelimit'); P = 'the option /timelimit needs a number of seconds' },
    @{ A = @('/maxerrors', 'x'); P = 'the option /maxerrors needs a whole number' },
    @{ A = @('/maxerrors', ''); P = 'the option /maxerrors needs a number of errors, but was followed by ""' },
    @{ A = @('/out', 'a.exe', '/out', 'b.exe'); P = 'the option /out is given more than once' },
    @{ A = @('/opt:0', '/opt:2'); P = 'the option /opt is given more than once' },
    @{ A = @('/timings', '/TIMINGS'); P = 'the option /timings is given more than once' },
    @{ A = @('/dump:tokens', '/dump:tokens'); P = 'the option /dump:tokens is given more than once' },
    @{ A = @('Other.UBE'); P = 'only one project can be built at a time' }
)
foreach ($case in $invalid) {
    Test-Run "invalid: $($case.A -join ' ')" (@($project) + $case.A) 2 ([regex]::Escape($case.P))
}
Test-Run 'an option error is followed by the usage text' @($project, '/foo') 2 'Usage: UBE <project.UBE> \[options\]'

# Never-crash regression: VB6's AscW gives a negative Integer from U+8000 up, and the
# number reader once worked on it in 16 bits, so such a character after /jobs raised
# error 6 and the seed ended with "internal compiler error", exit code 3.
foreach ($name in '/jobs', '/timelimit', '/maxerrors') {
    foreach ($code in 0x8000, 0x802F, 0xFFFD, 0x4E00) {
        $value = [string][char]$code
        Test-Run ("a number option with U+{0:X4}: $name" -f $code) @($project, $name, $value) 2 ([regex]::Escape("the option $name needs a whole number from 1 to 2147483647, not `"$value`""))
    }
}

# The project file.
Test-Run 'no project, only options' @('/timings') 2 'no project file was given'
Test-Run 'an empty project argument' @('') 2 'an empty argument was given where the project file was expected'
Test-Run 'a project that is not a .UBE file' @((Join-Path $root 'work\Hello.txt')) 2 'the project file must be a \.UBE file'
Test-Run 'a missing project file' @((Join-Path $root 'work\Missing.UBE')) 2 'the project file was not found: .*Missing\.UBE'
Test-Run '/out naming the running compiler is refused' @($project, '/out', $exe) 2 'cannot overwrite the executable it runs from'
Test-Run '/out naming the running compiler in other letter case is refused' @($project, '/out', $exe.ToUpperInvariant()) 2 'cannot overwrite the executable it runs from'
$link = Join-Path $root 'bootstrap\bin\Linked.exe'
$null = New-Item -ItemType HardLink -Path $link -Value $exe
Test-Run '/out naming the running compiler through a hard link is refused (file identity)' @($project, '/out', $link) 2 'cannot overwrite the executable it runs from'
Test-Run '/out naming a folder is refused' @($project, '/out', $outside) 2 'the output path is a folder'
$unicodeFolder = Join-Path $root ('work\Pr' + [char]0xF8 + 've ' + [char]0x3A9)
$null = New-Item -ItemType Directory -Path $unicodeFolder
$unicodeProject = Join-Path $unicodeFolder ('Hell' + [char]0xF8 + '.UBE')
Copy-Item -LiteralPath $project -Destination $unicodeProject
Copy-Item -LiteralPath (Join-Path $root 'work\Hello.bas') -Destination $unicodeFolder
Test-Run 'a project path with non-ASCII letters and spaces' @($unicodeProject) 2 ([regex]::Escape("so $unicodeProject was not compiled"))

# The UBE root (5.9).
$lonely = Join-Path $folder 'lonely\deep'
$null = New-Item -ItemType Directory -Path $lonely
$lonelyExe = Join-Path $lonely 'UBE-Bootstrap.exe'
Copy-Item -LiteralPath $seed -Destination $lonelyExe
Test-Run 'root not found: a compiler copied where no root is above it' @($project) 2 'the UBE root was not found: no folder tried holds std-lib\\UBECore\.UBE' -Program $lonelyExe -Folder $lonely
$run = $script:LastRun
Test-Check ($run.Error.Contains("  $lonely`r`n") -and $run.Error.Contains("  $(Split-Path $lonely -Parent)`r`n") -and $run.Error -match 'Give the root with /root <folder>') 'root not found: the message names the folders tried' $run.Error
Test-Run 'root not found, but given with /root' @($project, '/root', $root) 2 $notBuilt -Program $lonelyExe -Folder $lonely
Test-Run 'a root found from the current folder' @($project) 2 $notBuilt -Program $lonelyExe -Folder (Join-Path $root 'work')
Test-Run '/root naming a folder without std-lib\UBECore.UBE' @($project, '/root', $outside) 2 'is not a UBE root, because it holds no std-lib\\UBECore\.UBE'
Test-Run '/root naming a missing folder' @($project, '/root', (Join-Path $folder 'missing')) 2 'the folder given with /root does not exist'

# LLVM (5.9).
Test-Run '/llvm naming an empty folder' @($project, '/llvm', $emptyLlvm) 2 'lacks clang\.exe, lld-link\.exe, llvm-dlltool\.exe'
Test-Run '/llvm naming a folder with clang.exe only' @($project, '/llvm', $clangOnly) 2 'lacks lld-link\.exe, llvm-dlltool\.exe\.'
Test-Run '/llvm naming a missing folder' @($project, '/llvm', (Join-Path $folder 'missing')) 2 'the folder given with /llvm does not exist'
Test-Run '/dump needs no LLVM' @($project, '/dump:tokens', '/llvm', $emptyLlvm) 0 '== .*Hello\.bas'
$noLlvm = @{ ProgramW6432 = $emptyLlvm; ProgramFiles = $emptyLlvm; PATH = $outside }
Test-Run 'LLVM missing: nothing found by the search' @($project) 2 'LLVM was not found: no folder tried holds clang\.exe' -Environment $noLlvm
$run = $script:LastRun
Test-Check ($run.Error.Contains((Join-Path $root 'llvm\bin')) -and $run.Error.Contains((Join-Path $emptyLlvm 'LLVM\bin')) -and $run.Error.Contains($outside)) 'LLVM missing: the message names the root''s llvm\bin, Program Files and PATH' $run.Error
Test-Run 'LLVM found through PATH' @($project) 2 $notBuilt -Environment @{ ProgramW6432 = $emptyLlvm; ProgramFiles = $emptyLlvm; PATH = "$outside;$llvm" }
$rootLlvm = Join-Path $root 'llvm\bin'
$null = New-Item -ItemType Directory -Path (Split-Path $rootLlvm -Parent)
Copy-Item -LiteralPath $fake22 -Destination $rootLlvm -Recurse
Test-Run 'llvm\bin under the root comes first in the search' @($project) 2 ([regex]::Escape("the LLVM in $rootLlvm is version 22.1.0"))
Remove-Item -LiteralPath (Split-Path $rootLlvm -Parent) -Recurse -Force
Test-Run 'a fake clang.exe of major version 22 is refused, naming both versions' @($project, '/llvm', $fake22) 2 'is version 22\.1\.0, but this compiler is tested with LLVM 23'
Test-Run 'a fake clang.exe of major version 23 is accepted' @($project, '/llvm', $fake23) 2 $notBuilt
Test-Run 'a vendor''s clang version line is read' @($project, '/llvm', $fakeVendor) 2 $notBuilt
Test-Run 'a clang.exe that reports no version' @($project, '/llvm', $fakeSilent) 2 'did not report a clang version\. It wrote:\s+hello'
Test-Run 'a clang.exe that fails' @($project, '/llvm', $fakeFailing) 2 'failed with exit code 1\. It wrote:\s+cannot start'
Test-Run 'a clang.exe that hangs is stopped after its time limit' @($project, '/llvm', $fakeHanging) 2 'did not finish within 15 seconds and was stopped' -TimeoutSeconds 90
$run = $script:LastRun
Test-Check ($run.Milliseconds -lt 45000) "the hanging clang.exe was stopped in time ($($run.Milliseconds) ms)"
Start-Sleep -Milliseconds 500
Test-Check (@(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($fakeHanging, [StringComparison]::OrdinalIgnoreCase) }).Count -eq 0) 'no fake clang.exe is left running'

# A tool that starts another process and hangs: the time limit ends both, through the job
# object (HostProcess). Any process left over is ended here, so the gate leaves none.
Test-Run 'a clang.exe that starts another process and hangs is stopped' @($project, '/llvm', $fakeParent) 2 'did not finish within 15 seconds and was stopped' -TimeoutSeconds 90
Start-Sleep -Milliseconds 1000
$leftOver = @(Get-Process -ErrorAction SilentlyContinue | Where-Object { $_.Path -and $_.Path.StartsWith($fakeParent, [StringComparison]::OrdinalIgnoreCase) })
Test-Check ($leftOver.Count -eq 0) 'the process the hanging clang.exe started is ended with it' ("still running: " + (@($leftOver | ForEach-Object { $_.Id }) -join ', '))
foreach ($process in $leftOver) { try { $process.Kill() } catch { } }
Complete-Gate
