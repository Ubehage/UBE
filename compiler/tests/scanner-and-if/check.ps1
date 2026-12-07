# Gate "scanner and #If" (Target-Design 9.3, 6.3), VB6 build: P2, #If and #Const, gives
# VB6's answer for every case of the recorded probe compiler\vb6-measurements\probes\
# directives, except where ube-differences.txt beside the probe names UBE's answer and the
# section of language-spec.md or of the design that makes it.
#
# Each case is the probe's own module (case-source.ps1) in a project with the probe's
# CondComp as ConditionalConstants. The seed runs it with /dump:tokens /dump:syntax. Its
# answer is written in the record's form: "refused: Line <n> : <message>" for the first
# diagnostic in a source file, with VB6's line number (two below the file's: VB6 does not
# count the Attribute line, and counts from 0; measured: const-twice is VB6's line 2, the
# second #Const), "refused: project <code>" for one in the project file, or "built: <R>", where R
# is what the live lines of Main set, read from the token dump: lines R = "x",
# R = R & "x", R = "x" & "y", and R = CStr(Len(T)) with the live member of T1.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/ compiler/vb6-measurements/probes/directives/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$probe = Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\directives'
. (Join-Path $probe 'case-source.ps1')
$folder = New-GateFolder 'scanner-and-if'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$utf8 = New-Object System.Text.UTF8Encoding($false)

# VB6's answers, and UBE's where it differs.
$record = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'vb6-build.txt'))) {
    $at = $line.IndexOf('=')
    $record[$line.Substring(0, $at)] = ($line.Substring($at + 1) -replace " Build of 'Case.exe' failed\.$", '').TrimEnd()
}
$differences = @{}
foreach ($line in [IO.File]::ReadAllLines((Join-Path $probe 'ube-differences.txt'))) {
    if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
    $parts = $line.Split('|')
    $differences[$parts[0].Trim()] = $parts[1].Trim()
}

# What the live lines of Main set R to, from the token dump of Main.bas.
function Get-LiveResult([string]$Dump, [string[]]$SourceLines) {
    $live = @{}
    foreach ($line in ($Dump -split "`r?`n")) {
        if ($line -match '^(\d+):\d+ (\S+)') {
            if ($Matches[2] -notin 'LineEnd', 'Directive', 'InactiveText', 'Comment') { $live[[int]$Matches[1]] = $true }
        }
    }
    $r = ''
    $inMain = $false
    for ($number = 1; $number -le $SourceLines.Count; $number++) {
        $text = $SourceLines[$number - 1].Trim()
        if ($text -eq 'Dim R As String') { $inMain = $true; continue }
        if ($text -eq 'Dim F As Integer') { break }
        if (-not $inMain -or -not $live.ContainsKey($number)) { continue }
        if ($text -match '^R = "([^"]*)"$') { $r = $Matches[1] }
        elseif ($text -match '^R = R & "([^"]*)"$') { $r += $Matches[1] }
        elseif ($text -match '^R = "([^"]*)" & "([^"]*)"$') { $r = $Matches[1] + $Matches[2] }
        elseif ($text -eq 'R = CStr(Len(T))') {
            for ($member = 1; $member -le $SourceLines.Count; $member++) {
                if (-not $live.ContainsKey($member)) { continue }
                if ($SourceLines[$member - 1].Trim() -eq 'A As Long') { $r = '4' }
                if ($SourceLines[$member - 1].Trim() -eq 'A As Integer') { $r = '2' }
            }
        }
        elseif ($text -ne 'Dim T As T1') { $r = "(line $number not read by the gate)" }
    }
    return "built: $r".TrimEnd()
}

$failures = New-Object 'System.Collections.Generic.List[string]'
$count = 0
foreach ($case in (Get-DirectiveCases)) {
    $count++
    $caseFolder = Join-Path $root "work\$($case.Name)"
    $null = New-Item -ItemType Directory -Path $caseFolder -Force
    $source = New-DirectiveCaseSource $case
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), $source, $utf8)
    $project = "UBE-Project 1`r`nName = `"DirectiveCase`"`r`nKind = `"Exe`"`r`nStartup = `"Main`"`r`nSource = `"Main.bas`"`r`n"
    if ($case.Constants) {
        $written = $case.Constants.Replace([string][char]34, [string][char]34 + [char]34)
        $project += 'ConditionalConstants = "' + $written + '"' + "`r`n"
    }
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.UBE'), $project, $utf8)
    $run = Invoke-Program -Path $exe -Arguments @((Join-Path $caseFolder 'Case.UBE'), '/dump:tokens', '/dump:syntax') -WorkingDirectory $caseFolder
    $diagnostics = @($run.Error -split "`r?`n" | Where-Object { $_ -match '\(\d+,\d+\): error UBE\d+: ' })
    if ($run.TimedOut -or $run.ExitCode -gt 1) {
        $got = "crashed or stopped: $(Format-Run $run)"
    } elseif ($diagnostics.Count -gt 0) {
        $first = $diagnostics[0]
        if ($first -match '^(.*)\((\d+),\d+\): error (UBE\d+): (.*)$') {
            if ($Matches[1] -like '*.UBE') { $got = "refused: project $($Matches[3])" }
            else { $got = "refused: Line $([int]$Matches[2] - 2) : $($Matches[4])" }
        }
    } else {
        $got = Get-LiveResult $run.Output ($source -split "`r`n")
    }
    if ($differences.ContainsKey($case.Name)) { $want = $differences[$case.Name] } else { $want = $record[$case.Name] }
    if ($got -cne $want) { $failures.Add("$($case.Name): got '$got', expected '$want' (VB6: '$($record[$case.Name])')") }
}
Write-Output "$count cases"
Test-Check ($count -eq $record.Count) "every recorded case is run ($count of $($record.Count))"
Test-Check ($failures.Count -eq 0) "P2 gives VB6's answer or the stated difference in every case ($($count - $failures.Count) of $count)" ($failures -join "`n")
Complete-Gate
