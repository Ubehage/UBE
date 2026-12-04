# Checks LBound and UBound: the bounds of arrays declared with a size, resized and handed to a
# procedure, the errors VB6 raises while the program runs, and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube array bounds '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$evidence;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
 if($Arguments.Count -gt 0){$start.ArgumentList=(($Arguments|ForEach-Object{Quote $_}) -join ' ')}
 $p=Start-Process @start
 try{$null=$p.Handle;if(-not $p.WaitForExit($Deadline)){$p.Kill();$null=$p.WaitForExit(5000);throw "Deadline: $prefix"};$p.Refresh();return [pscustomobject]@{Exit=$p.ExitCode;Out=[IO.File]::ReadAllText($prefix+'.stdout',$utf8);Error=[IO.File]::ReadAllText($prefix+'.stderr',$utf8)}}finally{$p.Dispose()}
}

# Writes a project of one module into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# The accepted program must build, unoptimized and optimized, and return 42. Each of its functions
# returns the number of its first failing check instead, which Main adds to a hundred or two.
# The expected bounds and error numbers are what Visual Basic 6 gives for the same statements.
$program=@(
 'Option Explicit',
 'Private Type Pair',
 '    First As Long',
 '    Second As String',
 'End Type',
 'Private Fixed(2 To 9) As Long',
 'Private Loose() As String',
 "' The number of the error UBound raises for the array, or zero.",
 'Private Function UpperError(A() As Long) As Long',
 '    Dim Value As Long',
 '    On Error GoTo Failed',
 '    Value = UBound(A)',
 '    Exit Function',
 'Failed:',
 '    UpperError = Err.Number',
 'End Function',
 'Private Function LowerError(A() As Long) As Long',
 '    Dim Value As Long',
 '    On Error GoTo Failed',
 '    Value = LBound(A)',
 '    Exit Function',
 'Failed:',
 '    LowerError = Err.Number',
 'End Function',
 "' The number of the error UBound raises for that dimension of the array, or zero.",
 'Private Function DimensionError(A() As Long, ByVal Dimension As Long) As Long',
 '    Dim Value As Long',
 '    On Error GoTo Failed',
 '    Value = UBound(A, Dimension) + LBound(A, Dimension)',
 '    Exit Function',
 'Failed:',
 '    DimensionError = Err.Number',
 'End Function',
 'Private Function Count(A() As Long) As Long',
 '    Count = UBound(A) - LBound(A) + 1',
 'End Function',
 'Private Function Sum(A() As Long) As Long',
 '    Dim Index As Long',
 '    For Index = LBound(A) To UBound(A)',
 '        Sum = Sum + A(Index)',
 '    Next',
 'End Function',
 'Private Function Sized() As Long',
 '    Dim A(5) As Long',
 '    Dim B(3 To 7) As Long',
 '    Dim C(-2 To 2) As Double',
 '    Dim T(1 To 4) As String',
 '    Dim P(0 To 1) As Pair',
 '    Dim Y(10) As Byte',
 '    Dim Kind As Variant',
 '    Sized = 1: If LBound(A) <> 0 Or UBound(A) <> 5 Then Exit Function',
 '    Sized = 2: If LBound(B) <> 3 Or UBound(B) <> 7 Then Exit Function',
 '    Sized = 3: If LBound(C) <> -2 Or UBound(C) <> 2 Then Exit Function',
 '    Sized = 4: If LBound(T) <> 1 Or UBound(T) <> 4 Then Exit Function',
 '    Sized = 5: If LBound(P) <> 0 Or UBound(P) <> 1 Then Exit Function',
 '    Sized = 6: If ubound(Y) <> 10 Or LBOUND(Y) <> 0 Then Exit Function',
 '    Sized = 7: If LBound(Fixed) <> 2 Or UBound(Fixed) <> 9 Then Exit Function',
 '    Sized = 8: If UBound(A, 1) <> 5 Or LBound(B, 1) <> 3 Then Exit Function',
 '    Sized = 9: If Count(B) <> 5 Or Count(Fixed) <> 8 Then Exit Function',
 '    B(3) = 1: B(7) = 41',
 '    Sized = 10: If Sum(B) <> 42 Then Exit Function',
 "    ' The result is a Long.",
 '    Kind = UBound(A)',
 '    Sized = 11: If VarType(Kind) <> 3 Then Exit Function',
 '    Kind = LBound(Y)',
 '    Sized = 12: If VarType(Kind) <> 3 Then Exit Function',
 "    ' A program can use the two words wherever a value stands.",
 '    Sized = 13: If B(UBound(B)) <> 41 Or B(LBound(B)) <> 1 Then Exit Function',
 '    Sized = 14: If UBound(A) * 2 + LBound(B) <> 13 Then Exit Function',
 '    Sized = 15: If DimensionError(A, 1) <> 0 Then Exit Function',
 '    Sized = 16: If DimensionError(A, 2) <> 9 Or DimensionError(A, 0) <> 9 Or DimensionError(A, -1) <> 9 Then Exit Function',
 '    Sized = 42',
 'End Function',
 'Private Function Resized() As Long',
 '    Dim A() As Long',
 '    Dim Round As Long',
 "    ' An array that was never given a size has no bounds.",
 '    Resized = 1: If UpperError(A) <> 9 Or LowerError(A) <> 9 Then Exit Function',
 '    ReDim A(4)',
 '    Resized = 2: If LBound(A) <> 0 Or UBound(A) <> 4 Then Exit Function',
 '    ReDim A(10 To 20)',
 '    Resized = 3: If LBound(A) <> 10 Or UBound(A) <> 20 Then Exit Function',
 '    ReDim Preserve A(10 To 25)',
 '    Resized = 4: If LBound(A) <> 10 Or UBound(A) <> 25 Then Exit Function',
 '    Erase A',
 '    Resized = 5: If UpperError(A) <> 9 Or LowerError(A) <> 9 Then Exit Function',
 '    ReDim Loose(1 To 3)',
 '    Resized = 6: If LBound(Loose) <> 1 Or UBound(Loose) <> 3 Then Exit Function',
 "    ' The usual way to let an array grow.",
 '    ReDim A(0)',
 '    For Round = 1 To 100',
 '        ReDim Preserve A(UBound(A) + 1)',
 '        A(UBound(A)) = Round',
 '    Next',
 '    Resized = 7: If UBound(A) <> 100 Or A(100) <> 100 Or Sum(A) <> 5050 Then Exit Function',
 '    ReDim Preserve A(LBound(A) To UBound(A) * 2)',
 '    Resized = 8: If UBound(A) <> 200 Or Count(A) <> 201 Then Exit Function',
 '    Resized = 9: If DimensionError(A, 2) <> 9 Then Exit Function',
 '    Erase A',
 '    Resized = 10: If DimensionError(A, 1) <> 9 Then Exit Function',
 '    Resized = 42',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Sized()',
 '    If Main <> 42 Then Main = 100 + Main: Exit Function',
 '    Main = Resized()',
 '    If Main <> 42 Then Main = 200 + Main: Exit Function',
 'End Function')
foreach($level in @('0','2')){
 $manifest=New-Project ('bounds-o'+$level) $program $level
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 0) ('The program did not build, O'+$level+': '+$result.Error)
 $result=Run $output @()
 Require ($result.Exit -eq 42) ('The program returned '+$result.Exit+', expected 42, O'+$level+'.')
}

# An array of another module, written with the name of that module, has bounds too.
$directory=Join-Path $evidence 'other-module';$null=New-Item -ItemType Directory -Path $directory
[IO.File]::WriteAllText((Join-Path $directory 'Store.bas'),(@('Attribute VB_Name = "Store"','Option Explicit','Public Items(4 To 6) As Long','Public Names() As String') -join "`r`n")+"`r`n",$utf8)
[IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),(@(
 'Attribute VB_Name = "Program"',
 'Option Explicit',
 'Public Function Main() As Long',
 '    Main = 1: If LBound(Store.Items) <> 4 Or UBound(Store.Items) <> 6 Then Exit Function',
 '    ReDim Store.Names(2 To 8)',
 '    Main = 2: If LBound(Store.Names) <> 2 Or UBound(Store.Names, 1) <> 8 Then Exit Function',
 '    Main = 3: If UBound(Items) <> 6 Or LBound(Names) <> 2 Then Exit Function',
 '    Main = 42',
 'End Function') -join "`r`n")+"`r`n",$utf8)
$manifest=Join-Path $directory 'Probe.UBE'
[IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"','Optimization = "0"','Source = "Store.bas"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
$output=Join-Path $directory 'Probe.exe'
$result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
Require ($result.Exit -eq 0) ('The program of two modules did not build: '+$result.Error)
$result=Run $output @()
Require ($result.Exit -eq 42) ('The program of two modules returned '+$result.Exit+', expected 42.')

# Each rejected program must stop the build with a located message and leave no output.
# VB6 refuses every one of them too.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='bound-of-a-number';Reason='0/3/26';Location='Program.bas:4:';Lines=@('Private Function F() As Long','    Dim A As Long','    F = UBound(A)','End Function')+$main},
 @{Name='bound-of-a-written-number';Reason='0/3/26';Location='Program.bas:3:';Lines=@('Private Function F() As Long','    F = LBound(5)','End Function')+$main},
 @{Name='bound-of-an-element';Reason='0/3/26';Location='Program.bas:4:';Lines=@('Private Function F() As Long','    Dim A(3) As Long','    F = UBound(A(1))','End Function')+$main},
 @{Name='bound-of-nothing';Reason='8/2/11';Location='Program.bas:3:';Lines=@('Private Function F() As Long','    F = UBound()','End Function')+$main},
 @{Name='bound-without-parentheses';Reason='8/2/1';Location='Program.bas:4:';Lines=@('Private Function F() As Long','    Dim A(3) As Long','    F = UBound A','End Function')+$main},
 @{Name='bound-with-three-values';Reason='8/2/1';Location='Program.bas:4:';Lines=@('Private Function F() As Long','    Dim A(3) As Long','    F = UBound(A, 1, 2)','End Function')+$main},
 @{Name='bound-in-a-constant';Reason='0/11/27';Location='Program.bas:3:';Lines=@('Private A(3) As Long','Private Const Last = UBound(A)')+$main},
 @{Name='variable-named-ubound';Reason='8/3/4';Location='Program.bas:3:';Lines=@('Private Sub F()','    Dim UBound As Long','End Sub')+$main},
 @{Name='procedure-named-lbound';Reason='8/3/4';Location='Program.bas:2:';Lines=@('Private Sub LBound()','End Sub')+$main}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0'
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: LBound and UBound of arrays declared with a size, resized, erased and handed to a procedure, with and without the number of the dimension, unoptimized and optimized; the errors raised while running; refused forms are located; evidence: $evidence"
