# Checks ReDim and Erase: new bounds, kept and released elements, the errors VB6 raises while the
# program runs, arrays of a module, of another module and of a class; and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube redim '+[guid]::NewGuid())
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

# The second module of every program. Spans finds the bounds of an array without LBound and UBound,
# by reading it: an index outside the array is error 9. tests/array-bounds checks the two words.
$other=@(
 'Attribute VB_Name = "Other"',
 'Option Explicit',
 'Public Items() As Long',
 'Public Names() As String',
 'Public Table(1 To 3) As Long',
 'Public Trace As Long',
 'Public Function Has(A() As Long, ByVal Index As Long) As Boolean',
 '    Dim Value As Long',
 '    On Error GoTo Outside',
 '    Value = A(Index)',
 '    Has = True',
 '    Exit Function',
 'Outside:',
 '    Has = False',
 'End Function',
 "' True when the array has exactly the elements First to Last.",
 'Public Function Spans(A() As Long, ByVal First As Long, ByVal Last As Long) As Boolean',
 '    If Not Has(A, First) Then Exit Function',
 '    If Not Has(A, Last) Then Exit Function',
 '    If Has(A, First - 1) Then Exit Function',
 '    If Has(A, Last + 1) Then Exit Function',
 '    Spans = True',
 'End Function',
 "' True when the array has no elements.",
 'Public Function Unsized(A() As Long) As Boolean',
 '    If Has(A, 0) Then Exit Function',
 '    If Has(A, 1) Then Exit Function',
 '    If Has(A, -1) Then Exit Function',
 '    Unsized = True',
 'End Function',
 'Public Sub Grow(A() As Long, ByVal Last As Long)',
 '    ReDim Preserve A(Last)',
 'End Sub',
 'Public Sub Drop(A() As Long)',
 '    Erase A',
 'End Sub',
 "' Records the order in which bounds are evaluated.",
 'Public Function Mark(ByVal Value As Long) As Long',
 '    Trace = Trace * 10 + Value',
 '    Mark = Value',
 'End Function')

# The class of every program: methods that resize and erase an array handed to them.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 'END',
 'Attribute VB_Name = "Stack"',
 'Option Explicit',
 'Private Used As Long',
 'Public Sub Push(Cells() As Long, ByVal Value As Long)',
 '    ReDim Preserve Cells(Used)',
 '    Cells(Used) = Value',
 '    Used = Used + 1',
 'End Sub',
 'Public Function Total(Cells() As Long) As Long',
 '    Dim Index As Long',
 '    Do While Index < Used',
 '        Total = Total + Cells(Index)',
 '        Index = Index + 1',
 '    Loop',
 'End Function',
 'Public Sub Reset(Cells() As Long)',
 '    Erase Cells',
 '    Used = 0',
 'End Sub')

# Writes a project of the class and two modules into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization,[string[]]$ClassLines=$class){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Stack.cls'),($ClassLines -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Other.bas'),($other -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Stack.cls"','Source = "Other.bas"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead.
# The expected bounds, values and error numbers are the ones VB6 gave the same statements.
$accepted=[ordered]@{
 'bounds-and-elements'=@(
  'Private M() As Long',
  'Private Fixed(1 To 3) As Long',
  'Public Function Main() As Long',
  '    Main = Sizes()',
  '    If Main = 42 Then Main = Others()',
  'End Function',
  'Private Function Sizes() As Long',
  '    Dim L() As Long',
  '    Sizes = 1: If Not Unsized(L) Then Exit Function',
  '    ReDim L(3)',
  '    Sizes = 2: If Not Spans(L, 0, 3) Then Exit Function',
  '    L(0) = 5: L(3) = 8',
  "    ' Preserve keeps the elements that still fit; new ones are zero.",
  '    ReDim Preserve L(5)',
  '    Sizes = 3: If Not Spans(L, 0, 5) Then Exit Function',
  '    Sizes = 4: If L(0) <> 5 Or L(3) <> 8 Or L(5) <> 0 Then Exit Function',
  '    ReDim Preserve L(1)',
  '    Sizes = 5: If Not Spans(L, 0, 1) Or L(0) <> 5 Or L(1) <> 0 Then Exit Function',
  "    ' Without Preserve every element is new.",
  '    ReDim L(2)',
  '    Sizes = 6: If Not Spans(L, 0, 2) Or L(0) <> 0 Then Exit Function',
  '    ReDim L(2 To 5)',
  '    L(2) = 22: L(5) = 55',
  '    ReDim Preserve L(2 To 7)',
  '    Sizes = 7: If Not Spans(L, 2, 7) Then Exit Function',
  '    Sizes = 8: If L(2) <> 22 Or L(5) <> 55 Or L(7) <> 0 Then Exit Function',
  '    ReDim Preserve L(2 To 3)',
  '    Sizes = 9: If Not Spans(L, 2, 3) Or L(2) <> 22 Then Exit Function',
  '    ReDim L(-3 To -1)',
  '    L(-3) = 1: L(-1) = 3',
  '    ReDim Preserve L(-3 To 0)',
  '    Sizes = 10: If Not Spans(L, -3, 0) Or L(-3) <> 1 Or L(-1) <> 3 Then Exit Function',
  '    Erase L',
  '    Sizes = 11: If Not Unsized(L) Then Exit Function',
  "    ' Preserve on an array without elements only gives it its size.",
  '    ReDim Preserve L(1 To 2)',
  '    Sizes = 12: If Not Spans(L, 1, 2) Then Exit Function',
  '    Sizes = 42',
  'End Function',
  'Private Function Others() As Long',
  '    Dim L() As Long',
  '    Dim T() As String',
  '    Dim U() As Long',
  '    Dim V() As Long',
  '    Dim Words(1 To 2) As String',
  "    ' An array passed to a procedure is resized and erased there.",
  '    ReDim L(2)',
  '    L(2) = 6',
  '    Grow L, 4',
  '    Others = 13: If Not Spans(L, 0, 4) Or L(2) <> 6 Then Exit Function',
  '    Drop L',
  '    Others = 14: If Not Unsized(L) Then Exit Function',
  '    ReDim M(1 To 2): M(1) = 7',
  '    Others = 15: If Not Spans(M, 1, 2) Or M(1) <> 7 Then Exit Function',
  "    ' Erase of an array declared with a size keeps the size and empties the elements.",
  '    Fixed(2) = 9',
  '    Erase Fixed',
  '    Others = 16: If Not Spans(Fixed, 1, 3) Or Fixed(2) <> 0 Then Exit Function',
  '    Words(1) = "one": Words(2) = "two"',
  '    Erase Words',
  '    Others = 17: If Words(1) <> "" Or Words(2) <> "" Then Exit Function',
  '    Words(2) = "again"',
  '    Others = 18: If Words(2) <> "again" Then Exit Function',
  '    ReDim T(1): T(0) = "a": T(1) = "b"',
  '    ReDim Preserve T(2)',
  '    Others = 19: If T(0) & T(1) & "[" & T(2) & "]" <> "ab[]" Then Exit Function',
  '    ReDim T(1)',
  '    Others = 20: If T(0) <> "" Then Exit Function',
  "    ' Several arrays in one statement.",
  '    ReDim U(1), V(1 To 2)',
  '    Others = 21: If Not Spans(U, 0, 1) Or Not Spans(V, 1, 2) Then Exit Function',
  '    Erase U, V',
  '    Others = 22: If Not Unsized(U) Or Not Unsized(V) Then Exit Function',
  '    Others = 42',
  'End Function')
 'refused-while-running'=@(
  "' Runs one ReDim on an array of 1 To 4 that holds 11 and 44. Returns the error number;",
  "' After tells what the array is afterwards.",
  'Private Function Try(ByVal Which As Long, ByRef After As Long) As Long',
  '    Dim A() As Long',
  '    Dim N As Long',
  '    Dim Number As Long',
  '    ReDim A(1 To 4)',
  '    A(1) = 11: A(4) = 44',
  '    On Error Resume Next',
  '    Err.Clear',
  '    If Which = 1 Then ReDim A(-1)',
  '    If Which = 2 Then ReDim A(5 To 3)',
  '    If Which = 3 Then ReDim Preserve A(2 To 6)',
  '    If Which = 4 Then ReDim Preserve A(0 To 4)',
  '    If Which = 5 Then ReDim A(0 To -1)',
  '    If Which = 6 Then ReDim A(2.5)',
  '    If Which = 7 Then ReDim A(3.5)',
  '    If Which = 8 Then ReDim Preserve A(1 To 2)',
  '    If Which = 9 Then N = 3: ReDim A(N To N)',
  '    If Which = 10 Then ReDim A(2 To 1)',
  '    If Which = 11 Then ReDim Preserve A(1 To 0)',
  '    If Which = 12 Then ReDim A(-1 To 2147483647)',
  '    If Which = 13 Then ReDim Preserve A(-1 To 2147483647)',
  '    Number = Err.Number',
  '    On Error GoTo 0',
  '    After = 0',
  '    If Unsized(A) Then After = 1',
  '    If Spans(A, 1, 4) Then',
  '        If A(1) = 11 And A(4) = 44 Then After = 2',
  '    End If',
  '    If Spans(A, 0, 2) Then After = 3',
  '    If Spans(A, 0, 4) Then After = 4',
  '    If Spans(A, 1, 2) Then',
  '        If A(1) = 11 Then After = 5',
  '    End If',
  '    If Spans(A, 3, 3) Then After = 6',
  '    Try = Number',
  'End Function',
  'Public Function Main() As Long',
  '    Dim After As Long',
  "    ' Fewer than one element is error 9. Without Preserve the array has lost its elements by then.",
  '    Main = 1: If Try(1, After) <> 9 Or After <> 1 Then Exit Function',
  '    Main = 2: If Try(2, After) <> 9 Or After <> 1 Then Exit Function',
  '    Main = 5: If Try(5, After) <> 9 Or After <> 1 Then Exit Function',
  '    Main = 10: If Try(10, After) <> 9 Or After <> 1 Then Exit Function',
  "    ' With Preserve the lower bound must stay; a refused statement leaves the array as it was.",
  '    Main = 3: If Try(3, After) <> 9 Or After <> 2 Then Exit Function',
  '    Main = 4: If Try(4, After) <> 9 Or After <> 2 Then Exit Function',
  '    Main = 11: If Try(11, After) <> 9 Or After <> 2 Then Exit Function',
  "    ' A bound is rounded to a Long as VB6 rounds: 2.5 is 2 and 3.5 is 4.",
  '    Main = 6: If Try(6, After) <> 0 Or After <> 3 Then Exit Function',
  '    Main = 7: If Try(7, After) <> 0 Or After <> 4 Then Exit Function',
  '    Main = 8: If Try(8, After) <> 0 Or After <> 5 Then Exit Function',
  '    Main = 9: If Try(9, After) <> 0 Or After <> 6 Then Exit Function',
  "    ' More elements than a Long can count is error 7.",
  '    Main = 12: If Try(12, After) <> 7 Or After <> 1 Then Exit Function',
  "    ' With Preserve the lower bound is checked first, so this one is error 9 and nothing changes.",
  '    Main = 13: If Try(13, After) <> 9 Or After <> 2 Then Exit Function',
  '    Main = 42',
  'End Function')
 'modules-and-classes'=@(
  'Private Type Pair',
  '    Left As Long',
  '    Right As String',
  'End Type',
  'Public Function Main() As Long',
  '    Main = Owners()',
  '    If Main = 42 Then Main = Forms()',
  'End Function',
  'Private Function Owners() As Long',
  '    Dim Item As Stack',
  '    Dim Held() As Long',
  '    Dim Items2() As Stack',
  '    Dim Pairs() As Pair',
  '    Dim A() As Long',
  '    Dim Texts() As String',
  '    Dim Round As Long',
  "    ' Arrays of another module, named bare and with the module.",
  '    ReDim Items(1 To 3)',
  '    Items(3) = 30',
  '    ReDim Preserve Other.Items(1 To 5)',
  '    Owners = 1: If Not Spans(Items, 1, 5) Or Other.Items(3) <> 30 Then Exit Function',
  '    ReDim Names(2)',
  '    Names(2) = "n"',
  '    Erase Other.Names, Other.Items',
  '    Owners = 2: If Not Unsized(Items) Then Exit Function',
  '    Table(2) = 4',
  '    Erase Table',
  '    Owners = 3: If Not Spans(Table, 1, 3) Or Table(2) <> 0 Then Exit Function',
  "    ' An array resized by the methods of an object.",
  '    Set Item = New Stack',
  '    For Round = 1 To 100',
  '        Item.Push Held, Round',
  '    Next',
  '    Owners = 4: If Item.Total(Held) <> 5050 Or Not Spans(Held, 0, 99) Then Exit Function',
  '    Item.Reset Held',
  '    Item.Push Held, 7',
  '    Owners = 5: If Item.Total(Held) <> 7 Or Not Spans(Held, 0, 0) Then Exit Function',
  "    ' The type of the elements may be written again.",
  '    ReDim A(5) As Long',
  '    ReDim Texts(1 To 2) As String',
  '    ReDim Items2(1) As Stack',
  '    ReDim Pairs(1 To 2) As Pair',
  '    Owners = 6: If Not Spans(A, 0, 5) Then Exit Function',
  "    ' Elements that are objects and values of a Type.",
  '    Set Items2(1) = Item',
  '    ReDim Preserve Items2(3)',
  '    Owners = 7: If Items2(1).Total(Held) <> 7 Or Not Items2(3) Is Nothing Then Exit Function',
  '    Pairs(2).Left = 5: Pairs(2).Right = "r"',
  '    ReDim Preserve Pairs(1 To 4)',
  '    Owners = 8: If Pairs(2).Left <> 5 Or Pairs(2).Right <> "r" Or Pairs(4).Right <> "" Then Exit Function',
  '    Erase Pairs, Items2',
  '    Owners = 42',
  'End Function',
  'Private Function Forms() As Long',
  '    Dim A() As Long',
  '    Dim B() As Long',
  '    Dim Preserve() As Long',
  '    Dim Texts() As String',
  '    Dim Round As Long',
  '    Round = 1',
  '    ReDim A(5)',
  "    ' Preserve is an ordinary name everywhere else.",
  '    ReDim Preserve(3)',
  '    Preserve(3) = 9',
  '    ReDim Preserve Preserve(4)',
  '    Forms = 9: If Not Spans(Preserve, 0, 4) Or Preserve(3) <> 9 Then Exit Function',
  "    ' A bound may read the array that is resized, and bounds are evaluated in the order written.",
  '    A(0) = 2',
  '    ReDim A(A(0))',
  '    Forms = 10: If Not Spans(A, 0, 2) Then Exit Function',
  '    ReDim A(Mark(1) To Mark(2)), B(Mark(3) To Mark(4))',
  '    Forms = 11: If Trace <> 1234 Or Not Spans(B, 3, 4) Then Exit Function',
  "    ' In a single-line If, and after a colon.",
  '    If Round > 0 Then ReDim A(7) Else ReDim A(8)',
  '    Forms = 12: If Not Spans(A, 0, 7) Then Exit Function',
  '    If Round > 0 Then Erase A: ReDim B(1)',
  '    Forms = 13: If Not Unsized(A) Or Not Spans(B, 0, 1) Then Exit Function',
  "    ' Many times over: what is released does not pile up.",
  '    For Round = 1 To 20000',
  '        ReDim A(1 To 500)',
  '        ReDim Texts(3)',
  '        Texts(Round And 3) = "text"',
  '        ReDim Preserve Texts(6)',
  '    Next',
  '    Forms = 14: If Not Spans(A, 1, 500) Then Exit Function',
  '    Forms = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 foreach($level in @('0','2')){
  $manifest=New-Project ($name+'-o'+$level) $accepted[$name] $level
  $output=Join-Path (Split-Path $manifest) 'Probe.exe'
  $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
  Require ($result.Exit -eq 0) ($name+' O'+$level+' did not build: '+$result.Error)
  $result=Run $output @()
  Require ($result.Exit -eq 42) ($name+' O'+$level+' returned '+$result.Exit+', expected 42.')
 }
}

# Each rejected program must stop the build with a located message and leave no output.
# VB6 refuses the first group too. The second group is VB6 that the compiler does not accept yet.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$member=@('VERSION 1.0 CLASS','BEGIN',"  MultiUse = -1  'True",'END','Attribute VB_Name = "Stack"','Option Explicit','Private Cells() As Long','Public Sub Reset()','    Erase Cells','End Sub')
$rejected=@(
 @{Name='redim-of-a-sized-array';Reason='0/3/27';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A(3) As Long','    ReDim A(5)','End Sub')+$main},
 @{Name='redim-of-a-sized-module-array';Reason='0/3/27';Location='Program.bas:4:';Lines=@('Private A(3) As Long','Private Sub F()','    ReDim A(5)','End Sub')+$main},
 @{Name='redim-with-another-type';Reason='0/3/28';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    ReDim A(5) As Integer','End Sub')+$main},
 @{Name='redim-of-a-number';Reason='0/3/26';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A As Long','    ReDim A(5)','End Sub')+$main},
 @{Name='redim-without-bounds';Reason='8/2/1';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    ReDim A()','End Sub')+$main},
 @{Name='redim-without-parentheses';Reason='8/2/1';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    ReDim A','End Sub')+$main},
 @{Name='erase-of-a-number';Reason='0/3/26';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A As Long','    Erase A','End Sub')+$main},
 @{Name='erase-of-an-element';Reason='8/2/3';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    Erase A(1)','End Sub')+$main},
 @{Name='erase-of-nothing';Reason='8/2/2';Location='Program.bas:3:';Lines=@('Private Sub F()','    Erase','End Sub')+$main},
 @{Name='redim-preserve-of-an-unknown-name';Reason='0/2/10';Location='Program.bas:3:';Lines=@('Private Sub F()','    ReDim Preserve Fresh(1 To 3) As Long','End Sub')+$main},
 @{Name='redim-with-an-unknown-type';Reason='0/2/1';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    ReDim A(5) As Missing','End Sub')+$main},
 @{Name='redim-of-an-unknown-name';Reason='0/2/10';Location='Program.bas:3:';Lines=@('Private Sub F()','    ReDim Fresh(1 To 3) As Long','End Sub')+$main},
 @{Name='redim-with-two-dimensions';Reason='8/3/14';Location='Program.bas:4:';Lines=@('Private Sub F()','    Dim A() As Long','    ReDim A(1, 2)','End Sub')+$main},
 @{Name='array-of-an-object';Reason='0/8/11';Location='Stack.cls:7:';Class=$member;Lines=$main}
)
foreach($case in $rejected){
 $classLines=$class;if($case.ContainsKey('Class')){$classLines=$case.Class}
 $manifest=New-Project $case.Name $case.Lines '0' $classLines
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: ReDim with and without Preserve, Erase, the bounds and elements afterwards, the errors raised while running; arrays of a module, another module and a class; refused forms are located; evidence: $evidence"
