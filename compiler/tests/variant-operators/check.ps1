# Checks the operators on a Variant: Operators.bas applies every operator to every pair of kinds a
# Variant can hold, and each answer must be the one Visual Basic 6 gave for the same program
# (vb6-results.txt, written by vb6-probe.ps1), but for the differences listed below.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe',
 [int]$Show=0
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube variant operators '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[string]$Directory,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$Directory;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
 if($Arguments.Count -gt 0){$start.ArgumentList=(($Arguments|ForEach-Object{Quote $_}) -join ' ')}
 $p=Start-Process @start
 try{$null=$p.Handle;if(-not $p.WaitForExit($Deadline)){$p.Kill();$null=$p.WaitForExit(5000);throw "Deadline: $prefix"};$p.Refresh();return [pscustomobject]@{Exit=$p.ExitCode;Out=[IO.File]::ReadAllText($prefix+'.stdout',$utf8);Error=[IO.File]::ReadAllText($prefix+'.stderr',$utf8)}}finally{$p.Dispose()}
}

# Writes a project of the given source lines, or of a copy of a file of this folder, and returns its manifest.
function New-Project([string]$Name,[string]$SourceFile,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 if($SourceFile){Copy-Item -LiteralPath (Join-Path $PSScriptRoot $SourceFile) -Destination (Join-Path $directory 'Program.bas')}
 else{[IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)}
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# What Visual Basic 6 gave, changed where the language differs from it on purpose:
# - +, -, *, \, Mod and the minus sign work as a Long where Visual Basic works as a Byte or an
#   Integer (section 3.11 of lang-doc/language-spec.md), so such a result is a Long.
$expected=[IO.File]::ReadAllLines((Join-Path $PSScriptRoot 'vb6-results.txt'),$utf8)
$widened=@('0','1','2','4','5','100')
for($index=0;$index -lt $expected.Count;$index++){
 $part=$expected[$index].Split('|')
 if($widened -contains $part[0] -and ($part[3] -eq '2' -or $part[3] -eq '17')){$part[3]='3';$expected[$index]=$part -join '|'}
}
Require ($expected.Count -eq 3766) ('vb6-results.txt has '+$expected.Count+' rows, expected 3766.')

foreach($level in @('0','2')){
 $manifest=New-Project ('operators-o'+$level) 'Operators.bas' @() $level
 $directory=Split-Path $manifest
 $output=Join-Path $directory 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 Require ($result.Exit -eq 0) ('The program did not build, O'+$level+': '+$result.Error)
 $result=Run $output @() $directory 120000
 Require ($result.Exit -eq 0) ('The program returned '+$result.Exit+', O'+$level+'.')
 $got=[IO.File]::ReadAllLines((Join-Path $directory 'results.txt'),$utf8)
 Require ($got.Count -eq $expected.Count) ('The program wrote '+$got.Count+' rows, expected '+$expected.Count+', O'+$level+'.')
 $different=New-Object 'System.Collections.Generic.List[string]'
 for($index=0;$index -lt $expected.Count;$index++){
  if($got[$index] -cne $expected[$index]){$different.Add($expected[$index]+'  but got  '+$got[$index])}
 }
 if($Show -gt 0){$different|Select-Object -First $Show|ForEach-Object{Write-Output $_}}
 Require ($different.Count -eq 0) ([string]$different.Count+' of '+$expected.Count+' answers differ from Visual Basic, O'+$level+'. The first: '+(($different|Select-Object -First 5) -join '; '))
 $script:assertions+=$expected.Count
}

# What the table cannot hold: a Variant beside a value of a declared type in ordinary statements,
# and a LongLong in a Variant, which Visual Basic 6 does not have. Each function returns the number
# of its first failing check, which Main adds to a hundred for each function before it; all is well at 42.
$program=@(
 'Option Explicit',
 'Private Function Twice(ByVal Number As Long) As Long',
 '    Twice = Number * 2',
 'End Function',
 "' The number of the error the product of the two raises, or zero.",
 'Private Function ProductError(ByVal A As Variant, ByVal B As Variant) As Long',
 '    Dim X As Variant',
 '    On Error GoTo Failed',
 '    X = A * B',
 '    Exit Function',
 'Failed:',
 '    ProductError = Err.Number',
 'End Function',
 'Private Function Mixed() As Long',
 '    Dim V As Variant',
 '    Dim L As Long',
 '    Dim S As String',
 '    Dim D As Double',
 '    Dim Count As Long',
 '    V = 5',
 '    Mixed = 1: L = V + 1: If L <> 6 Then Exit Function',
 '    Mixed = 2: L = 1 + V: If L <> 6 Then Exit Function',
 '    Mixed = 3: S = V & "x": If S <> "5x" Then Exit Function',
 '    Mixed = 4: S = "x" & V: If S <> "x5" Then Exit Function',
 '    Mixed = 5: L = 0: If V = 5 Then L = 1',
 '    If L <> 1 Then Exit Function',
 '    Mixed = 6: If V <> 5 Then Exit Function',
 '    Mixed = 7: If Not (V > 4) Then Exit Function',
 '    Mixed = 8: L = (V + 1) * 2 - -V: If L <> 17 Then Exit Function',
 '    Mixed = 9: D = V / 2: If D <> 2.5 Then Exit Function',
 '    Mixed = 10',
 '    Do While V < 8',
 '        V = V + 1',
 '        Count = Count + 1',
 '    Loop',
 '    If Count <> 3 Or V <> 8 Then Exit Function',
 '    Mixed = 42',
 'End Function',
 'Private Function Kinds() As Long',
 '    Dim V As Variant',
 '    Dim L As Long',
 '    Dim Count As Long',
 '    V = 8',
 "    ' Arithmetic on an Integer in a Variant works as a Long.",
 '    Kinds = 1: If VarType(V + 1) <> 3 Or VarType(V & 1) <> 8 Or VarType(V = 8) <> 11 Then Exit Function',
 '    V = "abc"',
 '    Kinds = 2: If V & V <> "abcabc" Then Exit Function',
 '    Kinds = 3: If V + "d" <> "abcd" Then Exit Function',
 '    V = True',
 '    Kinds = 4: If Not V Then Exit Function',
 '    Kinds = 5: If V And False Then Exit Function',
 '    V = 3',
 '    Kinds = 6: L = 0',
 '    Select Case V',
 '    Case 1 To 5: L = 7',
 '    Case Else: L = 8',
 '    End Select',
 '    If L <> 7 Then Exit Function',
 '    Kinds = 7: Count = 0',
 '    For L = 1 To V + 1',
 '        Count = Count + 1',
 '    Next',
 '    If Count <> 4 Then Exit Function',
 '    Kinds = 8: If Twice(V + 1) <> 8 Then Exit Function',
 '    Kinds = 9: V = +V: If V <> 3 Or VarType(V) <> 2 Then Exit Function',
 '    Kinds = 42',
 'End Function',
 'Private Function Wide() As Long',
 '    Dim A As Variant',
 '    Dim B As Variant',
 '    Dim X As Variant',
 '    Dim Big As LongLong',
 '    Big = 2000000000',
 '    Big = Big * 2',
 '    A = Big',
 '    B = CLng(5)',
 '    Wide = 1: X = A + B: If VarType(X) <> 20 Or X <> 4000000005# Then Exit Function',
 '    Wide = 2: X = B - A: If VarType(X) <> 20 Or X <> -3999999995# Then Exit Function',
 '    Wide = 3: X = A * B: If VarType(X) <> 20 Or X <> 20000000000# Then Exit Function',
 '    Wide = 4: X = A \ B: If VarType(X) <> 20 Or X <> 800000000 Then Exit Function',
 '    Wide = 5: X = A Mod 7: If VarType(X) <> 20 Or X <> 3 Then Exit Function',
 '    Wide = 6: X = A / B: If VarType(X) <> 5 Or X <> 800000000 Then Exit Function',
 '    Wide = 7: X = A Or B: If VarType(X) <> 20 Or X <> 4000000005# Then Exit Function',
 '    Wide = 42',
 'End Function',
 'Private Function Wider() As Long',
 '    Dim A As Variant',
 '    Dim B As Variant',
 '    Dim X As Variant',
 '    Dim Big As LongLong',
 '    Big = 2000000000',
 '    Big = Big * 2',
 '    A = Big',
 '    B = CLng(5)',
 '    Wider = 1: X = Not A: If VarType(X) <> 20 Or X <> -4000000001# Then Exit Function',
 '    Wider = 2: X = -A: If VarType(X) <> 20 Or X <> -4000000000# Then Exit Function',
 '    Wider = 3: X = A + CSng(1.5): If VarType(X) <> 5 Or X <> 4000000001.5 Then Exit Function',
 '    Wider = 4: If Not (A > B) Or A < B Or A <> A Then Exit Function',
 "    ' A LongLong result that does not fit is error 6; a Long result that does not fit is a Double.",
 '    Wider = 5: If ProductError(A, B) <> 0 Or ProductError(A, A) <> 6 Then Exit Function',
 '    Wider = 6: X = B * CLng(2000000000): If VarType(X) <> 5 Or X <> 10000000000# Then Exit Function',
 '    Wider = 42',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Mixed()',
 '    If Main <> 42 Then Main = 100 + Main: Exit Function',
 '    Main = Kinds()',
 '    If Main <> 42 Then Main = 200 + Main: Exit Function',
 '    Main = Wide()',
 '    If Main <> 42 Then Main = 300 + Main: Exit Function',
 '    Main = Wider()',
 '    If Main <> 42 Then Main = 400 + Main: Exit Function',
 'End Function')
foreach($level in @('0','2')){
 $manifest=New-Project ('mixed-o'+$level) '' $program $level
 $directory=Split-Path $manifest
 $output=Join-Path $directory 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 Require ($result.Exit -eq 0) ('The second program did not build, O'+$level+': '+$result.Error)
 $result=Run $output @() $directory
 Require ($result.Exit -eq 42) ('The second program returned '+$result.Exit+', expected 42, O'+$level+'.')
}

# What an operator on a Variant does not take is refused when the program is built, with the place.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='variant-and-object';Reason='0/8/86';Location='Program.bas:5:';Lines=@('Private Sub F()','    Dim V As Variant','    Dim O As Object','    V = V + O','End Sub')+$main},
 @{Name='variant-and-array';Reason='0/8/13';Location='Program.bas:5:';Lines=@('Private Sub F()','    Dim V As Variant','    Dim A(3) As Long','    V = V + A','End Sub')+$main},
 @{Name='is-between-variants';Reason='0/3/17';Location='Program.bas:5:';Lines=@('Private Sub F()','    Dim V As Variant','    Dim W As Variant','    V = V Is W','End Sub')+$main},
 @{Name='variant-in-a-constant';Reason='0/11/21';Location='Program.bas:3:';Lines=@('Private V As Variant','Private Const Following = V + 1')+$main}
)
$wrong=New-Object 'System.Collections.Generic.List[string]'
foreach($case in $rejected){
 $manifest=New-Project $case.Name '' $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $evidence 180000
 if($result.Exit -ne 1 -or -not $result.Error.Contains('operation/code/reason '+$case.Reason+')') -or -not $result.Error.Contains($case.Location) -or (Test-Path -LiteralPath $output)){
  $wrong.Add($case.Name+': expected '+$case.Reason+' at '+$case.Location+', got exit '+$result.Exit+' '+$result.Error.Trim())
 }
 $script:assertions+=3
}
Require ($wrong.Count -eq 0) ($wrong -join ' | ')
Write-Output "PASS $script:assertions assertions: every operator on every pair of kinds a Variant holds gives what Visual Basic 6 gives, unoptimized and optimized; evidence: $evidence"
