# Assembles the compiler's native runtime from its UBECore source parts, or checks that the shipped copy is current.
param([switch]$Write)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$encoding = New-Object Text.UTF8Encoding($false, $true)
$partsFolder = Join-Path $root 'std-lib/src/win-lib/runtime'
$runtimePath = Join-Path $root 'compiler/llvm/windows-runtime.ll'
$definitionPath = Join-Path $root 'compiler/llvm/kernel32.def'
$loweringPath = Join-Path $root 'compiler/src/NativeLowering.bas'

# The parts are joined byte for byte in name order; the two-digit prefix fixes the order.
$parts = @(Get-ChildItem -LiteralPath $partsFolder -Filter '*.ll' | Sort-Object Name)
if ($parts.Count -eq 0) { throw "No runtime parts in $partsFolder" }
foreach ($part in $parts) {
    if ($part.Name -cnotmatch '^[0-9]{2}-[a-z][a-z0-9-]*\.ll$') { throw "Runtime part name must be NN-name.ll: $($part.Name)" }
}
$bytes = New-Object 'System.Collections.Generic.List[byte]'
foreach ($part in $parts) {
    $partBytes = [IO.File]::ReadAllBytes($part.FullName)
    # Reject a byte-order mark or a bare LF: the compiler pins the exact bytes it links.
    if ($partBytes.Length -ge 3 -and $partBytes[0] -eq 0xEF -and $partBytes[1] -eq 0xBB -and $partBytes[2] -eq 0xBF) { throw "Byte-order mark in $($part.Name)" }
    for ($index = 0; $index -lt $partBytes.Length; $index++) {
        if ($partBytes[$index] -eq 10 -and ($index -eq 0 -or $partBytes[$index - 1] -ne 13)) { throw "Line end without CR in $($part.Name)" }
    }
    $bytes.AddRange($partBytes)
}
$runtimeBytes = $bytes.ToArray()
$runtime = $encoding.GetString($runtimeBytes)

# Every operating-system entry point belongs to Kernel32; a new DLL needs an explicit reviewed mapping.
$allowed = @(
 'VirtualAlloc','VirtualFree','CreateFileW','GetFileType','GetFileSizeEx','SetFilePointerEx','GetLocaleInfoW','ReadFile','WriteFile','CloseHandle',
 'FlushFileBuffers','MultiByteToWideChar','GetCommandLineW','GetStdHandle','WideCharToMultiByte',
 'GetFullPathNameW','GetFinalPathNameByHandleW','CompareStringOrdinal','GetFileInformationByHandle',
 'GetModuleFileNameW','GetTickCount64','GetCurrentProcess','DuplicateHandle','CreateProcessW',
 'InitializeProcThreadAttributeList','UpdateProcThreadAttribute','DeleteProcThreadAttributeList',
 'CreateJobObjectW','SetInformationJobObject','AssignProcessToJobObject','ResumeThread',
 'WaitForSingleObject','GetExitCodeProcess','QueryInformationJobObject','TerminateJobObject',
 'TerminateProcess','Sleep','GetLastError','GetFileAttributesW','CreateDirectoryW','RemoveDirectoryW',
 'DeleteFileW','MoveFileExW','CreateThread','GetEnvironmentVariableW','OpenJobObjectW','IsProcessInJob',
 'CreateEventExW','SetLastError','LCMapStringEx','LoadLibraryW','GetProcAddress'
)
$names = New-Object 'System.Collections.Generic.List[string]'
foreach ($line in ($runtime -split '\r?\n')) {
    if ($line -notmatch '^declare dllimport ') { continue }
    if ($line -notmatch '^declare dllimport (?:ptr|i32|i64|void) @([A-Za-z][A-Za-z0-9]*)\(') { throw "Unreviewed import declaration: $line" }
    $name = $Matches[1]
    if ($allowed -cnotcontains $name) { throw "Unreviewed target DLL mapping: $name" }
    if ($names.Contains($name)) { throw "Duplicate target import: $name" }
    $names.Add($name)
}
if ($names.Count -lt 2) { throw 'Missing target runtime imports' }
$ordered = $names.ToArray()
[Array]::Sort($ordered, [StringComparer]::Ordinal)
$definition = ((@('LIBRARY KERNEL32.dll', 'EXPORTS') + $ordered) -join "`r`n") + "`r`n"

# The compiler checks the runtime it links against these two constants.
$length = $runtimeBytes.Length
$sum = [long]0
foreach ($value in $runtimeBytes) { $sum += $value }
$lowering = [IO.File]::ReadAllText($loweringPath, $encoding)
$constants = @(@('RuntimeLength', $length), @('RuntimeByteSum', $sum))

if ($Write) {
    [IO.File]::WriteAllBytes($runtimePath, $runtimeBytes)
    [IO.File]::WriteAllText($definitionPath, $definition, $encoding)
    foreach ($entry in $constants) {
        $pattern = '(?m)^(Private Const ' + $entry[0] + ' As Long = )[0-9]+(\s*)$'
        if (-not [regex]::IsMatch($lowering, $pattern)) { throw "Missing constant in NativeLowering.bas: $($entry[0])" }
        $lowering = [regex]::Replace($lowering, $pattern, ('${1}' + $entry[1] + '${2}'))
    }
    [IO.File]::WriteAllText($loweringPath, $lowering, $encoding)
}

if (-not [IO.File]::Exists($runtimePath)) { throw 'Missing compiler/llvm/windows-runtime.ll; run with -Write' }
$shipped = [IO.File]::ReadAllBytes($runtimePath)
if ($shipped.Length -ne $runtimeBytes.Length -or [Convert]::ToBase64String($shipped) -cne [Convert]::ToBase64String($runtimeBytes)) {
    throw 'compiler/llvm/windows-runtime.ll differs from the runtime parts; run with -Write after review'
}
if (-not [IO.File]::Exists($definitionPath) -or [IO.File]::ReadAllText($definitionPath, $encoding) -cne $definition) {
    throw 'compiler/llvm/kernel32.def differs from the runtime imports; run with -Write after review'
}
foreach ($entry in $constants) {
    $match = [regex]::Match($lowering, ('(?m)^Private Const ' + $entry[0] + ' As Long = ([0-9]+)\s*$'))
    if (-not $match.Success -or [long]$match.Groups[1].Value -ne [long]$entry[1]) { throw "NativeLowering.bas $($entry[0]) differs from the runtime; run with -Write" }
}
Write-Output "PASS runtime: $($parts.Count) parts, $length bytes, $($names.Count) Kernel32 imports"
