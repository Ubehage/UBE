# Gate "constants" (Target-Design 6.5-6.7, 6.10 and 9.3), VB6 build: P6 works out each
# declaration's type and each Const, Enum member and Optional default as VB6 does. The cases
# are those of the probe compiler\vb6-measurements\probes\constants (cases.txt), with VB6's
# results recorded in its vb6-build.txt. Each case is built by the seed with /dump:symbols,
# and the result is compared with VB6's:
# - VB6 refused it: the seed's first diagnostic is in the same file and line, with the code
#   that stands for VB6's message (codes are compared, never the words; 6.20).
# - VB6 built it: the seed reports nothing. Where VB6's program showed K, the dump's K (the
#   last symbol named K in the main module) must agree: a value with the same VarType and
#   bytes; a declaration without a value with a type of that VarType (a Variant holds any);
#   for "Show UBound(K)" the upper bound of K's type.
# A case listed in the probe's ube-differences.txt is a difference the language
# specification states; its result must be the one listed there instead.
# Gate sources: compiler/src/ bootstrap/ std-lib/UBECore.UBE std-lib/src/ compiler/vb6-measurements/probes/constants/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$probe = Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\constants'
. (Join-Path (Get-UbeRoot) 'compiler\vb6-measurements\probes\module-cases.ps1')
. (Join-Path $PSScriptRoot '..\support\module-case-gate.ps1')
$folder = New-GateFolder 'constants'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'

# The recorded VB6 results and the stated differences, by case name.
$results = Read-ProbeResults $probe
$vb6 = $results.Vb6
$differences = $results.Differences

$failures = 0
$work = Join-Path $root 'work'
foreach ($case in (Get-ModuleCases (Join-Path $probe 'cases.txt'))) {
    $built = Invoke-SeedModuleCase $work $exe $case '/dump:symbols'
    $run = $built.Run
    $ube = $built.Result
    if ($ube -eq 'built:') {
        # The last line of K in the main module's part of the dump.
        $part = ''
        if ($run.Output -match '(?s)== [^\r\n]*Main\.bas\r?\n(.*?)(\r?\n== |$)') { $part = $Matches[1] }
        $lineOfK = @([regex]::Matches($part, '(?m)^ *[A-Za-z]+(?:\([^)]*\))? K[$%&@!#]? \d+:\d+(.*?)\r?$')) | Select-Object -Last 1
        $type = ''; $value = ''
        if ($lineOfK) {
            $rest = $lineOfK.Groups[1].Value
            if ($rest -match ' = (.*)$') { $value = $Matches[1] }
            if ($rest -match '^ As (.+?)(?: offset \d+)?(?: = .*)?$') { $type = $Matches[1] }
        }
        if ($value) { $ube = "built: $(ConvertTo-ShowLine $value)" }
        elseif ($type) { $ube = "built: type $type" }
        else { $ube = 'built:' }
    }

    # What it must be.
    if ($differences.ContainsKey($case.Name)) {
        $expected = $differences[$case.Name]
        $ok = ($ube -eq $expected)
        $what = "the stated difference: $expected"
    } else {
        $expected = ConvertFrom-Vb6Result $vb6[$case.Name]
        $what = "as VB6: $expected"
        if ($expected.StartsWith('refused:')) {
            $ok = ($ube -eq $expected)
        } elseif (-not $ube.StartsWith('built:')) {
            $ok = $false
        } else {
            $shown = ($expected -replace '^built:\s*', '')
            if (-not $shown) {
                $ok = $true
            } elseif ($case.Body -match 'UBound\(K\)') {
                $ok = ($ube -match '^built: type .*\(\S+ To (-?\d+)\)$') -and ($shown -eq ('vt=3 bytes={0:X8}' -f [int]$Matches[1]))
            } elseif ($ube.StartsWith('built: vt=')) {
                $ok = ($ube -eq "built: $shown")
            } elseif ($ube -match '^built: type (.+)$') {
                $varType = Get-TypeVarType $Matches[1]
                $ok = ($varType -eq -1) -or ($shown -match "^vt=$varType(\s|$)")
            } else {
                $ok = $false
            }
        }
    }
    if (-not $ok) { $failures++ }
    Test-Check $ok "$($case.Name): $what" "UBE: $ube`n$(Format-Run $run)"
}
Write-Output "Cases that differ: $failures"
Complete-Gate
