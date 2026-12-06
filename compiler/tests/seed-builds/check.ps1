# Gate "seed builds" (Target-Design 9.3, 5.2, 5.10): VB6 builds bootstrap\UBE-Bootstrap.vbp
# with /make into bootstrap\bin\ (the project's Path32), the result is a 32-bit console
# program that is large-address-aware, and the project file is as the design wants it.
# Reports the build time, the size and the count of unique public names (VB6 refuses a
# project with about 32,000, RB9).
#
# -IdeLoad adds a check that the VB6 IDE opens the project without a message box (a missing
# file, an unknown key). It is not part of the default run: it opens the IDE, which is meant
# for a virtual machine with a clean VB6. It opens a copy of the project in a temporary
# folder, never the repository's own file, refuses to start while any VB6.EXE runs, and ends
# the VB6 it started on every path. It never types into a window.
param([switch]$IdeLoad)
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$root = Get-UbeRoot
$project = Join-Path $root 'bootstrap\UBE-Bootstrap.vbp'
$projectFolder = Split-Path $project -Parent
$seed = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$projectText = [IO.File]::ReadAllText($project)
$projectHash = (Get-FileHash -LiteralPath $project -Algorithm SHA256).Hash

# The project file: the keys of Target-Design 5.2 and 5.10, written as the IDE writes them.
$lines = $projectText -split "`r`n"
$required = @(
    'Type=Exe', 'Startup="Sub Main"', 'ExeName32="UBE-Bootstrap.exe"', 'Path32="bin"', 'Command32=""',
    'VersionCompanyName=""', 'CompilationType=0', 'OptimizationType=0', 'FavorPentiumPro(tm)=0',
    'CodeViewDebugInfo=0', 'NoAliasing=0', 'BoundsCheck=0', 'OverflowCheck=0', 'FlPointCheck=0',
    'FDIVCheck=0', 'UnroundedFP=0', '[VBCompiler]', 'LinkSwitches=/SUBSYSTEM:CONSOLE /LARGEADDRESSAWARE'
)
foreach ($key in $required) {
    Test-Check ($lines -contains $key) "the project file has the line $key"
}
Test-Check ($projectText -notmatch "[^`r]`n" -and $projectText.EndsWith("`r`n")) 'the project file has Windows line ends only'

# Every listed module exists relative to the project file, and VB6 can read it: CRLF line
# ends, ASCII only, and its VB_Name equal to the name the project gives it.
$modules = @($lines | Where-Object { $_ -match '^Module=([^;]+);\s*(.+)$' } | ForEach-Object {
    [pscustomobject]@{ Name = $Matches[1].Trim(); Path = [IO.Path]::GetFullPath((Join-Path $projectFolder $Matches[2].Trim())) }
})
Test-Check ($modules.Count -gt 0) "the project lists modules ($($modules.Count))"
foreach ($module in $modules) {
    $exists = Test-Path -LiteralPath $module.Path -PathType Leaf
    Test-Check $exists "module $($module.Name) exists: $($module.Path)"
    if (-not $exists) { continue }
    $bytes = [IO.File]::ReadAllBytes($module.Path)
    $nonAscii = @($bytes | Where-Object { $_ -gt 127 }).Count
    $text = [Text.Encoding]::ASCII.GetString($bytes)
    $bareLineFeeds = [regex]::Matches($text, "(?<!`r)`n").Count
    Test-Check ($nonAscii -eq 0 -and $bareLineFeeds -eq 0) "module $($module.Name) is ASCII with CRLF line ends" "non-ASCII bytes: $nonAscii; LF without CR: $bareLineFeeds"
    Test-Check ($text -match ('^Attribute VB_Name = "' + [regex]::Escape($module.Name) + '"')) "module $($module.Name) starts with its VB_Name"
}

# The count of unique public names: procedures (public unless Private), public variables,
# constants, types, enumerations and the members of public enumerations.
$names = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($module in $modules) {
    if (-not (Test-Path -LiteralPath $module.Path)) { continue }
    $inPublicEnum = $false
    foreach ($line in [IO.File]::ReadAllLines($module.Path)) {
        if ($inPublicEnum) {
            if ($line -match '^\s*End Enum') { $inPublicEnum = $false }
            elseif ($line -match '^\s*([A-Za-z_]\w*)') { $null = $names.Add($Matches[1]) }
            continue
        }
        if ($line -match '^(Public\s+|Global\s+)?(Friend\s+)?(Sub|Function|Property\s+(Get|Let|Set))\s+([A-Za-z_]\w*)') { $null = $names.Add($Matches[5]) }
        elseif ($line -match '^(Public|Global)\s+Declare\s+(Sub|Function)\s+([A-Za-z_]\w*)') { $null = $names.Add($Matches[3]) }
        elseif ($line -match '^(Public|Global)\s+(Const|Type)\s+([A-Za-z_]\w*)') { $null = $names.Add($Matches[3]) }
        elseif ($line -match '^Public\s+Enum\s+([A-Za-z_]\w*)') { $null = $names.Add($Matches[1]); $inPublicEnum = $true }
        elseif ($line -match '^(Public|Global)\s+([A-Za-z_]\w*)\s*(\(|As\b)') { $null = $names.Add($Matches[2]) }
    }
}
Write-Output "Unique public names: $($names.Count) (VB6 refuses a project with about 32,000, RB9)"

# The build, with /make and the project's own settings (no /outdir).
if (Test-Path -LiteralPath $seed) { Remove-Item -LiteralPath $seed -Force }
$build = Invoke-Vb6Make -Project $project
Write-Output "VB6 /make took $($build.Milliseconds) ms. VB6 wrote: $($build.Log)"
$limitHint = ''
if ($build.ExitCode -eq 1 -and -not $build.Log) { $limitHint = 'Exit code 1 with an empty log: VB6 reports its limit of unique public names this way (RB9).' }
Test-Check ($build.ExitCode -eq 0 -and -not $build.TimedOut) 'VB6 /make builds the project' "exit code $($build.ExitCode), timed out: $($build.TimedOut). $($build.Log) $limitHint"
$built = Test-Path -LiteralPath $seed
Test-Check $built 'the seed is written to bootstrap\bin\UBE-Bootstrap.exe (Path32="bin")'
if ($built) {
    $header = Get-PeHeader $seed
    $size = (Get-Item -LiteralPath $seed).Length
    Write-Output "Seed size: $size bytes"
    Test-Check ($header.Machine -eq 0x14C) 'the seed is a 32-bit x86 program' ('machine 0x{0:X}' -f $header.Machine)
    Test-Check ($header.Subsystem -eq 3) 'the seed is a console program (PE subsystem 3)' "subsystem $($header.Subsystem)"
    Test-Check $header.LargeAddressAware 'the seed is large-address-aware (flag 0x20)'
}
Test-Check ((Get-FileHash -LiteralPath $project -Algorithm SHA256).Hash -eq $projectHash) 'VB6 /make leaves the project file unchanged'

# -IdeLoad: the IDE opens a copy of the project without a message box. The start-up messages
# of VB6.md are harmless and closed by the watcher; they are ignored here.
if ($IdeLoad) {
    $running = @(Get-Vb6Processes)
    if ($running.Count -gt 0) {
        Test-Check $false 'the IDE check starts only when no VB6.EXE runs' "VB6.EXE is running (process $(@($running | ForEach-Object { $_.ProcessId }) -join ', ')). Close every VB6 and run the gate again."
        Complete-Gate
    }
    # The copy keeps the project's place relative to the repository, so that its paths to
    # files outside its folder (..\compiler\src\) resolve the same way.
    $copyRoot = New-GateFolder 'ide'
    $copyProject = Join-Path $copyRoot 'bootstrap\UBE-Bootstrap.vbp'
    $null = New-Item -ItemType Directory -Path (Split-Path $copyProject -Parent)
    Copy-Item -LiteralPath $project -Destination $copyProject
    foreach ($module in $modules) {
        $target = Join-Path $copyRoot $module.Path.Substring($root.Length).TrimStart('\')
        $null = New-Item -ItemType Directory -Path (Split-Path $target -Parent) -Force
        Copy-Item -LiteralPath $module.Path -Destination $target
    }
    $harmless = "Method '~' of object '~' failed|accessing the Windows Clipboard|^#32770\|Data View\|OK / Automation error"
    $opened = $false
    $messages = @()
    $allWindows = ''
    $ide = $null
    try {
        $ide = Start-Process -FilePath $script:Vb6Exe -ArgumentList ('"' + $copyProject + '"') -PassThru
        Start-Vb6MessageWatcher $ide.Id
        $deadline = (Get-Date).AddSeconds(60)
        while ((Get-Date) -lt $deadline -and -not $ide.HasExited) {
            Start-Sleep -Milliseconds 500
            $windows = @(Get-ProcessWindows $ide.Id)
            $messages = @($windows | Where-Object { $_ -like '#32770|*' -and $_ -notmatch $harmless })
            if ($messages.Count -gt 0) { break }
            if (@($windows | Where-Object { $_ -match '^wndclass_desked_gsk\|UBEBootstrap - Microsoft Visual Basic' }).Count -gt 0) {
                # Give the IDE time to show a message about a module it could not load.
                Start-Sleep -Seconds 3
                $messages = @(Get-ProcessWindows $ide.Id | Where-Object { $_ -like '#32770|*' -and $_ -notmatch $harmless })
                $opened = $true
                break
            }
        }
        if (-not $ide.HasExited) { $allWindows = @(Get-ProcessWindows $ide.Id) -join "`n" }
    } finally {
        Stop-StartedVb6 $ide
    }
    Test-Check ($opened -and $messages.Count -eq 0) 'the VB6 IDE opens a copy of the project without a message box' ("windows of VB6: " + $allWindows)
    Test-Check ([IO.File]::ReadAllText($copyProject) -eq $projectText) 'opening the project in the IDE leaves the project file unchanged'
}
Complete-Gate
