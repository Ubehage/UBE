# Records what VB6 does with the declarations of one module (Target-Design 6.6, P5): which
# names may be declared twice in one scope, in which scopes, and VB6's message where it
# refuses; and how VB6 compares names with letters outside ASCII (Target-Design section 12),
# in code page 1252. Each case of cases.txt is a small program built with VB6.EXE /make
# (native code) in a temporary folder, its module written in code page 1252. The result is
# written to vb6-build.txt beside this script as "name=built" or "name=refused: <VB6's
# message>". Needs VB6 (run it on the VB6 machine). The gate compiler\tests\declarations
# builds the same cases with UBE.
#
# A line of cases.txt: name | module lines before Main | lines in Main.
. (Join-Path $PSScriptRoot '..\..\..\tests\support\gate-support.ps1')
. (Join-Path $PSScriptRoot 'case-source.ps1')

$ansi = [Text.Encoding]::GetEncoding(1252)
$folder = New-GateFolder 'declarations'
$lines = New-Object 'System.Collections.Generic.List[string]'
foreach ($case in (Get-DeclarationCases)) {
    $caseFolder = Join-Path $folder $case.Name
    $null = New-Item -ItemType Directory -Path $caseFolder
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-DeclarationCaseSource $case), $ansi)
    $project = "Type=Exe`r`nModule=CaseMain; Main.bas`r`nStartup=`"Sub Main`"`r`nExeName32=`"Case.exe`"`r`nName=`"DeclarationCase`"`r`nCompilationType=0`r`n"
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.vbp'), $project)
    $build = Invoke-Vb6Make -Project (Join-Path $caseFolder 'Case.vbp') -OutDir $caseFolder -TimeoutSeconds 120
    if ($build.ExitCode -eq 0) {
        $lines.Add("$($case.Name)=built")
    } else {
        $message = ($build.Log -replace "Compile Error in File '[^']*', ", '') -replace "'[^']*\\Case\.vbp'", "'Case.vbp'"
        $lines.Add("$($case.Name)=refused: " + ($message -replace '\s+', ' ').Trim())
    }
}
# The record is ASCII: a character outside it is written \uXXXX, as in cases.txt.
$text = [regex]::Replace(($lines.ToArray() -join "`r`n"), '[^\x00-\x7F]', { param($m) '\u{0:X4}' -f [int][char]$m.Value })
[IO.File]::WriteAllText((Join-Path $PSScriptRoot 'vb6-build.txt'), $text + "`r`n")
$lines
Complete-Gate
