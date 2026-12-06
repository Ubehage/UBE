# The runner of the VB6 comparison suite (Target-Design 9.2).
#
# -Record (needs VB6; run it on the VB6 machine) builds every probe - each folder under
# this one that holds Probe.vbp - twice with VB6.EXE /make, as native code and as P-code,
# runs both with a time limit and writes their output to vb6-native.txt and vb6-pcode.txt
# in the probe's folder. A build that fails writes "build failed: <VB6's message>"; a
# program that does not end within -TimeoutSeconds writes "timed out"; one that ends with
# another exit code than 0 adds the line "crashed (exit code <n>)". The log names the size
# of both executables and lists the lines where the two records differ.
#
# Without -Record the runner compares UBE builds of the probes with the records. That
# needs the UBE compiler, which does not build programs yet (step S3), so it stops.
param([switch]$Record, [string]$Filter = '', [int]$TimeoutSeconds = 60)
. (Join-Path $PSScriptRoot '..\..\tests\support\gate-support.ps1')

if (-not $Record) {
    Write-Output 'run-probes.ps1 without -Record compares UBE builds with the records, and the UBE compiler does not build programs yet (Target-Design 11.3, S3). Use -Record on the VB6 machine.'
    exit 2
}

# A copy of a probe's project in Folder, with its source paths made absolute and the
# compilation type set (0 native code, -1 P-code). Returns the copy's path.
function New-ProbeProject([string]$Project, [string]$Folder, [int]$CompilationType) {
    $probeFolder = Split-Path $Project -Parent
    $lines = foreach ($line in [IO.File]::ReadAllLines($Project)) {
        if ($line -match '^(Module|Class)=([^;]+);\s*(.+)$') {
            "$($Matches[1])=$($Matches[2]); " + [IO.Path]::GetFullPath((Join-Path $probeFolder $Matches[3].Trim()))
        } elseif ($line -match '^CompilationType=') {
            "CompilationType=$CompilationType"
        } else { $line }
    }
    $copy = Join-Path $Folder 'Probe.vbp'
    [IO.File]::WriteAllLines($copy, [string[]]$lines)
    return $copy
}

# Builds and runs one probe in one mode; returns the record's lines and the size of the
# executable VB6 built (0 when the build failed), which shows in the run log which build
# made the record (a P-code executable is much smaller than a native one).
function Get-ProbeRecord([string]$Project, [int]$CompilationType) {
    $folder = New-GateFolder 'probe'
    $copy = New-ProbeProject $Project $folder $CompilationType
    $build = Invoke-Vb6Make -Project $copy -OutDir $folder
    $exe = Join-Path $folder 'Probe.exe'
    if ($build.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $exe)) {
        return [pscustomobject]@{ Lines = @('build failed: ' + ($build.Log -replace '\s+', ' ')); Size = 0 }
    }
    $size = (Get-Item -LiteralPath $exe).Length
    $run = Invoke-Program -Path $exe -Arguments @($folder) -TimeoutSeconds $TimeoutSeconds
    $output = Join-Path $folder 'output.txt'
    $lines = @()
    if (Test-Path -LiteralPath $output) { $lines = @([IO.File]::ReadAllLines($output)) }
    if ($run.TimedOut) { $lines += 'timed out' }
    elseif ($run.ExitCode -ne 0) { $lines += "crashed (exit code $($run.ExitCode))" }
    return [pscustomobject]@{ Lines = $lines; Size = $size }
}

foreach ($project in @(Get-ChildItem -LiteralPath $PSScriptRoot -Recurse -Filter 'Probe.vbp' | Sort-Object FullName)) {
    $name = $project.DirectoryName.Substring($PSScriptRoot.Length).TrimStart('\')
    if ($Filter -and $name -notmatch $Filter) { continue }
    $nativeRecord = Get-ProbeRecord $project.FullName 0
    $pcodeRecord = Get-ProbeRecord $project.FullName -1
    $native = @($nativeRecord.Lines)
    $pcode = @($pcodeRecord.Lines)
    Write-Output "$name`: native executable $($nativeRecord.Size) bytes, P-code executable $($pcodeRecord.Size) bytes"
    [IO.File]::WriteAllLines((Join-Path $project.DirectoryName 'vb6-native.txt'), [string[]]$native)
    [IO.File]::WriteAllLines((Join-Path $project.DirectoryName 'vb6-pcode.txt'), [string[]]$pcode)
    $differ = @()
    for ($index = 0; $index -lt [Math]::Max($native.Count, $pcode.Count); $index++) {
        $a = ''; $b = ''
        if ($index -lt $native.Count) { $a = $native[$index] }
        if ($index -lt $pcode.Count) { $b = $pcode[$index] }
        if ($a -ne $b) { $differ += "native: $a | P-code: $b" }
    }
    $failed = @($native + $pcode | Where-Object { $_ -like 'build failed*' })
    Test-Check ($failed.Count -eq 0 -and $native.Count -gt 0 -and $pcode.Count -gt 0) "$name builds as native code and P-code ($($native.Count) and $($pcode.Count) lines)" ($failed -join "`n")
    Write-Output "$name`: $($differ.Count) lines differ between native code and P-code"
    $differ | ForEach-Object { Write-Output "    $_" }
}
Complete-Gate
