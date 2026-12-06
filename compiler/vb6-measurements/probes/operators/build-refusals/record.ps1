# Records which operator and conversion forms VB6 refuses when it builds a program (they
# cannot be lines of a run-time probe, because a refused line stops the whole build). Each
# case is a one-procedure program built with VB6.EXE /make (native code) in a temporary
# folder; the result is written to vb6-build.txt beside this script as
# "name=built" or "name=refused: <VB6's message>". Needs VB6 (run it on the VB6 machine).
# Used for OperatorRules (Target-Design 6.9).
. (Join-Path $PSScriptRoot '..\..\..\..\tests\support\gate-support.ps1')

# name | declarations | statement
$cases = @(
    'is-long-nothing | Dim l As Long, b As Boolean | b = l Is Nothing'
    'is-literal-nothing | Dim b As Boolean | b = 5 Is Nothing'
    'is-string-variant | Dim t As String, v As Variant, b As Boolean | b = t Is v'
    'is-variant-nothing | Dim v As Variant, b As Boolean | b = v Is Nothing'
    'is-empty-nothing | Dim b As Boolean | b = Empty Is Nothing'
    'set-object-long | Dim o As Object | Set o = 5'
    'set-object-string | Dim o As Object, t As String | Set o = t'
    'set-object-empty | Dim o As Object | Set o = Empty'
    'set-object-null | Dim o As Object | Set o = Null'
    'let-long-object | Dim o As Object, l As Long | l = o'
    'add-object-long | Dim o As Object, v As Variant | v = o + 1'
    'const-single-multiply | Dim v As Variant | Const K = 3E+38! * 10!'
    'const-single-divide | Dim v As Variant | Const K = 3E+38! / 0.1!'
    'const-single-add | Dim v As Variant | Const K = 3E+38! + 3E+38!'
    'const-currency-multiply | Dim v As Variant | Const K = 922337203685477@ * 10'
    'const-currency-double | Dim v As Variant | Const K = 10.5@ + 1.25'
    'const-date-add | Dim v As Variant | Const K = #1/1/2000# + 1'
    'const-integer-divide-big | Dim v As Variant | Const K = 3000000000# \ 1'
)

$folder = New-GateFolder 'build-refusals'
$lines = New-Object 'System.Collections.Generic.List[string]'
foreach ($case in $cases) {
    $parts = @($case.Split('|') | ForEach-Object { $_.Trim() })
    $caseFolder = Join-Path $folder $parts[0]
    $null = New-Item -ItemType Directory -Path $caseFolder
    $source = "Attribute VB_Name = `"CaseMain`"`r`nOption Explicit`r`n`r`nSub Main()`r`n    $($parts[1])`r`n    $($parts[2])`r`nEnd Sub`r`n"
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), $source)
    [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.vbp'), "Type=Exe`r`nModule=CaseMain; Main.bas`r`nStartup=`"Sub Main`"`r`nExeName32=`"Case.exe`"`r`nName=`"BuildCase`"`r`nCompilationType=0`r`n")
    $build = Invoke-Vb6Make -Project (Join-Path $caseFolder 'Case.vbp') -OutDir $caseFolder -TimeoutSeconds 120
    if ($build.ExitCode -eq 0) { $lines.Add("$($parts[0])=built") }
    else { $lines.Add("$($parts[0])=refused: " + (($build.Log -replace "Compile Error in File '[^']*', ", '') -replace '\s+', ' ').Trim()) }
}
[IO.File]::WriteAllLines((Join-Path $PSScriptRoot 'vb6-build.txt'), $lines.ToArray())
$lines
Complete-Gate
