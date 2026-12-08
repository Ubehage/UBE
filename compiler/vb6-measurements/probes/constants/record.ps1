# Records what VB6 does with the declarations P6 works out (Target-Design 6.5-6.7, 6.10):
# the value and kind of a Const, an Enum member and an Optional default, where VB6 refuses
# one at build time and with which message (EXPRESSIONS.md, summary table and E10), and the
# types of declared names (As, suffixes, DefType, records, enums, fixed-length strings,
# fixed arrays) with VB6's message where it refuses one. Each case of cases.txt is a small
# program built with VB6.EXE /make (native code) in a temporary folder. A program that builds
# is run; it writes what Show is given, as "vt=<VarType> bytes=<hex>" (or "text=" for a
# string). The result is written to vb6-build.txt beside this script as
# "name=built: <lines written, joined by ;>" or "name=refused: <file> Line <n> : <VB6's
# message>". Needs VB6 (run it on the VB6 machine). The gate compiler\tests\constants builds
# the same cases with UBE.
#
# A line of cases.txt: name | module lines before Main | lines in Main | lines of module Two.
. (Join-Path $PSScriptRoot '..\..\..\tests\support\gate-support.ps1')
. (Join-Path $PSScriptRoot 'case-source.ps1')

$ansi = [Text.Encoding]::GetEncoding(1252)
$folder = New-GateFolder 'constants'
$lines = New-Object 'System.Collections.Generic.List[string]'
foreach ($case in (Get-ConstantCases)) {
    $caseFolder = Join-Path $folder $case.Name
    $null = New-Item -ItemType Directory -Path $caseFolder
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-ConstantCaseSource $case), $ansi)
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Show.bas'), (New-ConstantShowSource), $ansi)
    $modules = "Module=CaseMain; Main.bas`r`nModule=CaseShow; Show.bas`r`n"
    if ($case.Two) {
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Two.bas'), (New-ConstantTwoSource $case), $ansi)
        $modules += "Module=Two; Two.bas`r`n"
    }
    $project = "Type=Exe`r`n$($modules)Startup=`"Sub Main`"`r`nExeName32=`"Case.exe`"`r`nName=`"ConstantCase`"`r`nCompilationType=0`r`n"
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.vbp'), $project)
    $build = Invoke-Vb6Make -Project (Join-Path $caseFolder 'Case.vbp') -OutDir $caseFolder -TimeoutSeconds 120
    if ($build.ExitCode -eq 0) {
        $run = Invoke-Program -Path (Join-Path $caseFolder 'Case.exe') -WorkingDirectory $caseFolder -TimeoutSeconds 30
        $out = Join-Path $caseFolder 'out.txt'
        $shown = ''
        if (Test-Path $out) { $shown = (@([IO.File]::ReadAllLines($out)) -join ';') }
        if ($run.TimedOut -or $run.ExitCode -ne 0) { $shown += " (run: $(Format-Run $run))" }
        $lines.Add("$($case.Name)=built: $shown")
    } else {
        $message = $build.Log -replace "Compile Error in File '[^']*\\([^'\\]+)', ", '$1 '
        $message = $message -replace "'[^']*\\Case\.vbp'", "'Case.vbp'"
        $lines.Add("$($case.Name)=refused: " + (($message -replace " Build of 'Case.exe' failed\.", '') -replace '\s+', ' ').Trim())
    }
}
$text = [regex]::Replace(($lines.ToArray() -join "`r`n"), '[^\x00-\x7F]', { param($m) '\u{0:X4}' -f [int][char]$m.Value })
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'vb6-build.txt'), $text + "`r`n")
$lines
Complete-Gate
