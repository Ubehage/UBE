# Gate "declarations" (Target-Design 6.6, 9.3), VB6 build: P5, Collect, finds the names
# declared twice in one scope where VB6 does and as VB6 says, for every case of the recorded
# probe compiler\vb6-measurements\probes\declarations, except where ube-differences.txt
# beside the probe names UBE's answer and the reason; and it compares names with letters
# outside ASCII as VB6 does in code page 1252.
#
# Each case is the probe's own module (case-source.ps1), written as UTF-8, in a project of
# its own. The seed builds it. Its answer is written in the record's form: "refused: Line
# <n> : <message>" for the first diagnostic, with VB6's line number (two below the file's:
# VB6 does not count the Attribute line, and counts from 0), or "built" when the build ends
# at the passes not built yet. A character outside ASCII is written \uXXXX, as in the record.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/ compiler/vb6-measurements/probes/declarations/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$probe = Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\declarations'
. (Join-Path $probe 'case-source.ps1')
$folder = New-GateFolder 'declarations'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# VB6's answers, and UBE's where it differs.
$record = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'vb6-build.txt'))) {
    if (-not $line.Trim()) { continue }
    $at = $line.IndexOf('=')
    $record[$line.Substring(0, $at)] = ($line.Substring($at + 1) -replace " Build of 'Case.exe' failed\.$", '').TrimEnd()
}
$differences = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'ube-differences.txt'))) {
    if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
    $parts = $line.Split('|')
    $differences[$parts[0].Trim()] = $parts[1].Trim()
}

$failures = New-Object 'System.Collections.Generic.List[string]'
$count = 0
foreach ($case in (Get-DeclarationCases)) {
    $count++
    $caseFolder = Join-Path $root "work\$($case.Name)"
    $null = New-Item -ItemType Directory -Path $caseFolder -Force
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-DeclarationCaseSource $case), $utf8)
    $project = "UBE-Project 1`r`nName = `"DeclarationCase`"`r`nKind = `"Exe`"`r`nStartup = `"Main`"`r`nSource = `"Main.bas`"`r`n"
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.UBE'), $project, $utf8)
    $run = Invoke-Program -Path $exe -Arguments @((Join-Path $caseFolder 'Case.UBE')) -WorkingDirectory $caseFolder
    $diagnostics = @($run.Error -split "`r?`n" | Where-Object { $_ -match '\(\d+,\d+\): error UBE\d+: ' })
    if ($run.TimedOut -or $run.ExitCode -gt 2) {
        $got = "crashed or stopped: $(Format-Run $run)"
    } elseif ($diagnostics.Count -gt 0) {
        $got = "unreadable diagnostic: $($diagnostics[0])"
        if ($diagnostics[0] -match '^(.*)\((\d+),\d+\): error (UBE\d+): (.*)$') {
            $got = "refused: Line $([int]$Matches[2] - 2) : $($Matches[4])"
        }
    } elseif ($run.ExitCode -eq 2 -and $run.Error -match 'passes are not built yet') {
        $got = 'built'
    } else {
        $got = "unexpected end: $(Format-Run $run)"
    }
    $got = [regex]::Replace($got, '[^\x00-\x7F]', { param($m) '\u{0:X4}' -f [int][char]$m.Value })
    if ($differences.ContainsKey($case.Name)) { $want = $differences[$case.Name] } else { $want = $record[$case.Name] }
    if ($got -cne $want) { $failures.Add("$($case.Name): got '$got', expected '$want' (VB6: '$($record[$case.Name])')") }
}
Write-Output "$count cases"
Test-Check ($count -eq $record.Count) "every recorded case is run ($count of $($record.Count))"
Test-Check ($failures.Count -eq 0) "P5 gives VB6's answer or the stated difference in every case ($($count - $failures.Count) of $count)" ($failures -join "`n")
Complete-Gate
