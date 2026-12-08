# Procedures the gates under compiler\tests share. A gate dot-sources this file:
#   . (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
#
# It builds VB6 projects with VB6.EXE /make (with the start-up message watcher running),
# runs programs with a time limit while capturing their output and exit code, reads the
# PE header of an executable, and records each check's result. A gate ends with
# Complete-Gate, which prints the summary and exits 0 only when every check passed.
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$script:UbeRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$script:Vb6Exe = 'C:\Program Files (x86)\Microsoft Visual Studio\VB98\VB6.EXE'
$script:CheckCount = 0
$script:FailureCount = 0
$script:TemporaryFolders = New-Object 'System.Collections.Generic.List[string]'

# The repository's root folder.
function Get-UbeRoot { return $script:UbeRoot }

# Records one check: prints PASS or FAIL with its description, and the detail on failure.
function Test-Check([bool]$Condition, [string]$Description, [string]$Detail = '') {
    $script:CheckCount++
    if ($Condition) {
        Write-Output "PASS  $Description"
    } else {
        $script:FailureCount++
        Write-Output "FAIL  $Description"
        if ($Detail) { foreach ($line in ($Detail -split "`r?`n")) { Write-Output "        $line" } }
    }
}

# Prints the summary, removes the gate's temporary folders and ends the gate's process.
function Complete-Gate {
    foreach ($folder in $script:TemporaryFolders) {
        if (Test-Path -LiteralPath $folder) { Remove-Item -LiteralPath $folder -Recurse -Force -ErrorAction SilentlyContinue }
    }
    Write-Output ''
    Write-Output "$($script:CheckCount - $script:FailureCount) of $($script:CheckCount) checks passed."
    if ($script:FailureCount -gt 0) { exit 1 }
    exit 0
}

# A new empty folder under the user's temporary folder, removed by Complete-Gate.
function New-GateFolder([string]$Name) {
    $folder = Join-Path ([IO.Path]::GetTempPath()) ('ube-gate-' + $Name + '-' + [Guid]::NewGuid().ToString('N').Substring(0, 8))
    $null = New-Item -ItemType Directory -Path $folder
    $script:TemporaryFolders.Add($folder)
    return $folder
}

# Starts the watcher that closes VB6's harmless start-up message boxes (VB6.md) for the one
# VB6 process this gate started (-TargetId), never for another VB6. It ends by itself when
# that process or this one ends.
function Start-Vb6MessageWatcher([int]$TargetId) {
    $watcher = Join-Path $PSScriptRoot 'dismiss-vb6-message.ps1'
    $null = Start-Process -FilePath 'powershell.exe' -WindowStyle Hidden -ArgumentList ('-NoProfile -ExecutionPolicy Bypass -File "' + $watcher + '" -ParentId ' + $PID + ' -TargetId ' + $TargetId)
}

# The running VB6.EXE processes, each with its process id and command line.
function Get-Vb6Processes {
    return @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'VB6.EXE'" -ErrorAction SilentlyContinue |
        ForEach-Object { [pscustomobject]@{ ProcessId = [int]$_.ProcessId; CommandLine = [string]$_.CommandLine } })
}

# Throws when a running VB6.EXE has the project open: its file name on the VB6 command line,
# or a VB6 window titled with the project's Name ("UBEBootstrap - Microsoft Visual Basic"),
# which also finds a project opened with File > Open or the recent-files list. A second VB6
# on the same project makes VB6 complain that the project is open in another window, and a
# gate must never disturb a VB6 someone is working in.
function Assert-ProjectNotOpen([string]$Project) {
    $fileName = [IO.Path]::GetFileName($Project)
    $projectName = ''
    foreach ($line in [IO.File]::ReadAllLines($Project)) {
        if ($line -match '^Name="([^"]*)"') { $projectName = $Matches[1]; break }
    }
    $open = New-Object 'System.Collections.Generic.List[int]'
    foreach ($vb6 in Get-Vb6Processes) {
        $byCommand = $vb6.CommandLine -and $vb6.CommandLine.IndexOf($fileName, [StringComparison]::OrdinalIgnoreCase) -ge 0
        $byTitle = $false
        if ($projectName) {
            $pattern = '^[^|]*\|' + [regex]::Escape($projectName) + ' - Microsoft Visual Basic'
            $byTitle = @(Get-ProcessWindows $vb6.ProcessId | Where-Object { $_ -match $pattern }).Count -gt 0
        }
        if ($byCommand -or $byTitle) { $open.Add($vb6.ProcessId) }
    }
    if ($open.Count -gt 0) {
        throw "VB6 already has the project $fileName open (VB6 process $($open -join ', ')). The gate does not start a second VB6 on the same project; close that project in VB6 and run the gate again."
    }
}

# Ends a VB6 this gate started, with every process it started, if it still runs.
function Stop-StartedVb6($Process) {
    if ($null -eq $Process) { return }
    try {
        if (-not $Process.HasExited) {
            & taskkill.exe /PID $Process.Id /T /F 2>&1 | Out-Null
            $null = $Process.WaitForExit(10000)
        }
    } catch { }
}

# Builds a VB6 project with VB6.EXE /make. -OutDir puts the executable there instead of the
# project's Path32; -Defines passes conditional constants ("TestBuild=1"). Returns the exit
# code, VB6's build log and the time taken. Refuses to start when another VB6 has the same
# project open. The VB6 started here is ended on every path: after -TimeoutSeconds, and when
# anything throws while it runs.
function Invoke-Vb6Make([string]$Project, [string]$OutDir = '', [string]$Defines = '', [int]$TimeoutSeconds = 300) {
    if (-not (Test-Path -LiteralPath $script:Vb6Exe)) { throw "VB6 was not found at $($script:Vb6Exe) (see VB6.md)." }
    Assert-ProjectNotOpen $Project
    $logFolder = New-GateFolder 'vb6log'
    $log = Join-Path $logFolder 'build.log'
    $arguments = '/make "' + $Project + '" /out "' + $log + '"'
    if ($OutDir) { $arguments += ' /outdir "' + $OutDir + '"' }
    if ($Defines) { $arguments += ' /d ' + $Defines }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = $null
    $timedOut = $false
    try {
        $process = Start-Process -FilePath $script:Vb6Exe -ArgumentList $arguments -PassThru
        $null = $process.Handle
        Start-Vb6MessageWatcher $process.Id
        $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
    } finally {
        if ($timedOut -or ($null -ne $process -and -not $process.HasExited)) { Stop-StartedVb6 $process }
    }
    $timer.Stop()
    $text = ''
    # VB6 writes its log in the system's ANSI code page (a name outside ASCII in a message).
    if (Test-Path -LiteralPath $log) { $text = [IO.File]::ReadAllText($log, [Text.Encoding]::Default) }
    $exitCode = -1
    if (-not $timedOut) { $exitCode = $process.ExitCode }
    return [pscustomobject]@{ ExitCode = $exitCode; Log = $text.Trim(); Milliseconds = [int]$timer.ElapsedMilliseconds; TimedOut = $timedOut }
}

# One argument quoted the way Windows' CommandLineToArgvW reads it back.
function ConvertTo-CommandArgument([string]$Argument) {
    if ($Argument.Length -gt 0 -and $Argument -notmatch '[\s"]') { return $Argument }
    $builder = New-Object Text.StringBuilder
    $null = $builder.Append('"')
    $backslashes = 0
    foreach ($character in $Argument.ToCharArray()) {
        if ($character -eq '\') { $backslashes++; continue }
        if ($character -eq '"') { $null = $builder.Append('\' * (2 * $backslashes + 1)).Append('"') }
        else { $null = $builder.Append('\' * $backslashes).Append($character) }
        $backslashes = 0
    }
    $null = $builder.Append('\' * (2 * $backslashes)).Append('"')
    return $builder.ToString()
}

# Runs a program with the given arguments and returns its exit code, standard output and
# error (read as UTF-8) and time. Standard input is an empty pipe, so a program that waits
# for input does not hang. A program still running after -TimeoutSeconds is stopped and
# TimedOut is set: a VB6 message box or a crash dialog shows up as a time-out.
# -Environment sets or, with an empty value, removes environment variables for the program.
function Invoke-Program([string]$Path, [string[]]$Arguments = @(), [string]$WorkingDirectory = '', [int]$TimeoutSeconds = 60, [hashtable]$Environment = @{}) {
    $info = New-Object Diagnostics.ProcessStartInfo
    $info.FileName = $Path
    $info.Arguments = (@($Arguments | ForEach-Object { ConvertTo-CommandArgument $_ }) -join ' ')
    $info.UseShellExecute = $false
    $info.RedirectStandardInput = $true
    $info.RedirectStandardOutput = $true
    $info.RedirectStandardError = $true
    $info.StandardOutputEncoding = New-Object Text.UTF8Encoding($false)
    $info.StandardErrorEncoding = New-Object Text.UTF8Encoding($false)
    $info.CreateNoWindow = $true
    if ($WorkingDirectory) { $info.WorkingDirectory = $WorkingDirectory }
    foreach ($name in $Environment.Keys) {
        if ($Environment[$name]) { $info.EnvironmentVariables[$name] = $Environment[$name] }
        elseif ($info.EnvironmentVariables.ContainsKey($name)) { $info.EnvironmentVariables.Remove($name) }
    }
    $timer = [Diagnostics.Stopwatch]::StartNew()
    $process = [Diagnostics.Process]::Start($info)
    $process.StandardInput.Close()
    $outputTask = $process.StandardOutput.ReadToEndAsync()
    $errorTask = $process.StandardError.ReadToEndAsync()
    $timedOut = -not $process.WaitForExit($TimeoutSeconds * 1000)
    if ($timedOut) {
        try { & taskkill.exe /PID $process.Id /T /F 2>&1 | Out-Null } catch { }
        $null = $process.WaitForExit(10000)
    }
    # The streams end when every process holding them has ended; a process the program
    # started may hold them longer, so the wait is limited and the gate goes on.
    $null = $outputTask.Wait(10000)
    $null = $errorTask.Wait(10000)
    $timer.Stop()
    $exitCode = $null
    if (-not $timedOut) { $exitCode = $process.ExitCode }
    $notEnded = '(this stream did not end within 10 s after the program; a process it started may hold it open)'
    $outputText = $notEnded
    if ($outputTask.IsCompleted) { $outputText = $outputTask.Result }
    $errorText = $notEnded
    if ($errorTask.IsCompleted) { $errorText = $errorTask.Result }
    return [pscustomobject]@{
        ExitCode = $exitCode
        Output = $outputText
        Error = $errorText
        TimedOut = $timedOut
        Milliseconds = [int]$timer.ElapsedMilliseconds
    }
}

# A short description of a program run for a failed check.
function Format-Run($Run) {
    return "exit code: $($Run.ExitCode); timed out: $($Run.TimedOut)`nstdout: $($Run.Output.Trim())`nstderr: $($Run.Error.Trim())"
}

# The machine, subsystem and characteristics fields of a PE executable's header.
function Get-PeHeader([string]$Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $pe = [BitConverter]::ToInt32($bytes, 0x3C)
    if ([BitConverter]::ToUInt32($bytes, $pe) -ne 0x00004550) { throw "Not a PE file: $Path" }
    $machine = [BitConverter]::ToUInt16($bytes, $pe + 4)
    $characteristics = [BitConverter]::ToUInt16($bytes, $pe + 22)
    $optional = $pe + 24
    $subsystem = [BitConverter]::ToUInt16($bytes, $optional + 68)
    return [pscustomobject]@{
        Machine = $machine
        Subsystem = $subsystem
        LargeAddressAware = (($characteristics -band 0x20) -ne 0)
    }
}

# Builds the seed from bootstrap\UBE-Bootstrap.vbp into a folder of the gate (not into
# bootstrap\bin), as a production build or, with -TestBuild, a test build of the host.
# Returns the path of the executable, or throws with VB6's log.
function New-SeedBuild([string]$Folder, [switch]$TestBuild) {
    $defines = ''
    if ($TestBuild) { $defines = 'TestBuild=1' }
    # VB6 cannot build into a folder that does not exist (M7).
    $null = New-Item -ItemType Directory -Path $Folder -Force
    $build = Invoke-Vb6Make -Project (Join-Path $script:UbeRoot 'bootstrap\UBE-Bootstrap.vbp') -OutDir $Folder -Defines $defines
    $exe = Join-Path $Folder 'UBE-Bootstrap.exe'
    if ($build.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $exe)) {
        throw "VB6 could not build the seed (exit code $($build.ExitCode), timed out: $($build.TimedOut)): $($build.Log)"
    }
    return $exe
}

# Makes a folder laid out like a clone as far as the root search needs: std-lib\UBECore.UBE,
# bootstrap\bin\ with a copy of the seed, and a project work\Hello.UBE. Returns the root.
function New-FakeRoot([string]$Parent, [string]$SeedExe, [switch]$WithCompilerProject) {
    $root = Join-Path $Parent 'root'
    $null = New-Item -ItemType Directory -Path (Join-Path $root 'std-lib'), (Join-Path $root 'bootstrap\bin'), (Join-Path $root 'work') -Force
    Copy-Item -LiteralPath (Join-Path $script:UbeRoot 'std-lib\UBECore.UBE') -Destination (Join-Path $root 'std-lib\UBECore.UBE')
    # The library's sources, which the compiler reads with every project (P0).
    Copy-Item -LiteralPath (Join-Path $script:UbeRoot 'std-lib\src') -Destination (Join-Path $root 'std-lib\src') -Recurse
    Copy-Item -LiteralPath $SeedExe -Destination (Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe')
    [IO.File]::WriteAllText((Join-Path $root 'work\Hello.UBE'), "UBE-Project 1`r`nName = `"Hello`"`r`nKind = `"Exe`"`r`nStartup = `"Main`"`r`nSource = `"Hello.bas`"`r`n")
    [IO.File]::WriteAllText((Join-Path $root 'work\Hello.bas'), "Attribute VB_Name = `"Hello`"`r`nOption Explicit`r`n`r`nSub Main()`r`nEnd Sub`r`n")
    if ($WithCompilerProject) {
        $null = New-Item -ItemType Directory -Path (Join-Path $root 'compiler') -Force
        Copy-Item -LiteralPath (Join-Path $script:UbeRoot 'compiler\Compiler.UBE') -Destination (Join-Path $root 'compiler\Compiler.UBE')
        Copy-Item -LiteralPath (Join-Path $script:UbeRoot 'compiler\src') -Destination (Join-Path $root 'compiler\src') -Recurse
        Copy-Item -LiteralPath (Join-Path $script:UbeRoot 'compiler\host') -Destination (Join-Path $root 'compiler\host') -Recurse
    }
    return $root
}

# The bin folder of the LLVM the gates use, as the compiler's own search finds it.
function Get-LlvmFolder {
    # ProgramW6432 is tested before Join-Path, which throws on an unset variable.
    if ($env:ProgramW6432) { $folder = Join-Path $env:ProgramW6432 'LLVM\bin' }
    else { $folder = Join-Path $env:ProgramFiles 'LLVM\bin' }
    if (-not (Test-Path -LiteralPath (Join-Path $folder 'clang.exe'))) { throw "LLVM was not found in $folder." }
    return $folder
}

# The visible top-level windows of a process, each with its title, window class and the
# texts of its child windows, so that a gate can see a message box a program shows.
function Get-ProcessWindows([int]$ProcessId) {
    if (-not ('GateWindows' -as [type])) {
        Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;
public static class GateWindows {
    private delegate bool WindowCallback(IntPtr window, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool EnumWindows(WindowCallback callback, IntPtr parameter);
    [DllImport("user32.dll")] private static extern bool EnumChildWindows(IntPtr parent, WindowCallback callback, IntPtr parameter);
    [DllImport("user32.dll")] private static extern uint GetWindowThreadProcessId(IntPtr window, out uint processId);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetClassName(IntPtr window, StringBuilder text, int capacity);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] private static extern int GetWindowText(IntPtr window, StringBuilder text, int capacity);
    [DllImport("user32.dll")] private static extern bool IsWindowVisible(IntPtr window);
    private static string Text(IntPtr window) { StringBuilder text = new StringBuilder(2048); GetWindowText(window, text, text.Capacity); return text.ToString(); }
    private static string ClassOf(IntPtr window) { StringBuilder text = new StringBuilder(256); GetClassName(window, text, text.Capacity); return text.ToString(); }
    // One line per visible top-level window of the process: class, title, then the child texts.
    public static string[] List(uint processId) {
        List<string> found = new List<string>();
        EnumWindows(delegate(IntPtr window, IntPtr unused) {
            uint owner;
            GetWindowThreadProcessId(window, out owner);
            if (owner != processId || !IsWindowVisible(window)) return true;
            List<string> children = new List<string>();
            EnumChildWindows(window, delegate(IntPtr child, IntPtr unusedChild) {
                string text = Text(child);
                if (text.Length > 0) children.Add(text);
                return true;
            }, IntPtr.Zero);
            found.Add(ClassOf(window) + "|" + Text(window) + "|" + string.Join(" / ", children.ToArray()));
            return true;
        }, IntPtr.Zero);
        return found.ToArray();
    }
}
'@
    }
    return @([GateWindows]::List([uint32]$ProcessId))
}
