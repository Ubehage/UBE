# Records what VB6 does with #If and #Const (Target-Design 6.3, P2): the values of
# conditions, the names VB6 supplies, project constants (CondComp in the .vbp), and the
# messages of directives it refuses. Each case of cases.txt is a small program built with
# VB6.EXE /make (native code) in a temporary folder; a program that builds is run and
# writes the text R it chose. The result is written to vb6-build.txt beside this script as
# "name=built: <R>" or "name=refused: <VB6's message>". Needs VB6 (run it on the VB6
# machine). The gate compiler\tests\scanner-and-if builds the same cases with UBE.
#
# A line of cases.txt: name | CondComp | module lines before Main | lines in Main that set
# R, with "\n" between lines. New-DirectiveCaseSource writes the module, so that VB6 and
# UBE read the same text.
. (Join-Path $PSScriptRoot '..\..\..\tests\support\gate-support.ps1')
. (Join-Path $PSScriptRoot 'case-source.ps1')

$folder = New-GateFolder 'directives'
$lines = New-Object 'System.Collections.Generic.List[string]'
foreach ($case in (Get-DirectiveCases)) {
    $caseFolder = Join-Path $folder $case.Name
    $null = New-Item -ItemType Directory -Path $caseFolder
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-DirectiveCaseSource $case))
    $project = "Type=Exe`r`nModule=CaseMain; Main.bas`r`nStartup=`"Sub Main`"`r`nExeName32=`"Case.exe`"`r`nName=`"DirectiveCase`"`r`nCompilationType=0`r`n"
    if ($case.Constants) {
        $written = $case.Constants.Replace([string][char]34, [string][char]34 + [char]34)
        $project += 'CondComp="' + $written + '"' + "`r`n"
    }
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.vbp'), $project)
    $build = Invoke-Vb6Make -Project (Join-Path $caseFolder 'Case.vbp') -OutDir $caseFolder -TimeoutSeconds 120
    if ($build.ExitCode -eq 0) {
        $run = Invoke-Program -Path (Join-Path $caseFolder 'Case.exe') -WorkingDirectory $caseFolder -TimeoutSeconds 30
        $out = Join-Path $caseFolder 'out.txt'
        $text = '(no output)'
        if (Test-Path -LiteralPath $out) { $text = ([IO.File]::ReadAllText($out)).TrimEnd() }
        $lines.Add("$($case.Name)=built: $text")
    } else {
        $message = ($build.Log -replace "Compile Error in File '[^']*', ", '') -replace "'[^']*\\Case\.vbp'", "'Case.vbp'"
        $lines.Add("$($case.Name)=refused: " + ($message -replace '\s+', ' ').Trim())
    }
}
[IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'vb6-build.txt'), $lines.ToArray())
$lines
Complete-Gate
