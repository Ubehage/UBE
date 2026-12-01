# Checks Optional parameters: default values, arguments left out at the end and in the middle of a call,
# ByVal and ByRef, in a module, in another module and in a class; and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube optional '+[guid]::NewGuid())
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

# The second module of every program: procedures with Optional parameters called from another module.
$other=@(
 'Attribute VB_Name = "Other"',
 'Option Explicit',
 'Public Const Base = 40',
 'Public Function Scaled(ByVal Value As Long, Optional ByVal Factor As Long = 2, Optional Offset As Long = Base) As Long',
 '    Scaled = Value * Factor + Offset',
 '    Offset = Offset + 1',
 'End Function',
 'Public Sub Worker(ByRef Cell As Long)',
 '    Cell = Cell + 1',
 'End Sub',
 'Public Sub Idle(Optional ByVal Count As Long = 1)',
 'End Sub')

# The class of every program: methods with Optional parameters.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 'END',
 'Attribute VB_Name = "Thing"',
 'Option Explicit',
 'Public Total As Long',
 'Public Sub Add(Optional ByVal Amount As Long = 1, Optional Times As Long = 1)',
 '    Total = Total + Amount * Times',
 '    Times = 0',
 'End Sub',
 'Public Function Wrapped(Optional Before As String = "<", Optional ByVal After As String = ">") As String',
 '    Wrapped = Before & "x" & After',
 'End Function',
 'Public Function IsAlone(Optional Other As Thing = Nothing) As Boolean',
 '    IsAlone = Other Is Nothing',
 'End Function')

# Writes a project of the class and two modules into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Thing.cls'),($class -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Other.bas'),($other -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Thing.cls"','Source = "Other.bas"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead.
# The expected values are the ones VB6 gave the same procedures. A literal passed to a ByRef parameter
# is written in parentheses because the compiler does not accept it bare yet.
$accepted=[ordered]@{
 'defaults'=@(
  'Private Const Limit = 7',
  'Public Enum Colour',
  '    Red = 4',
  'End Enum',
  'Private Function Sum(ByVal A As Long, Optional ByVal B As Long = 10, Optional C As Long = 2 + 3, Optional D As Long) As Long',
  '    Sum = A + B + C + D',
  'End Function',
  'Private Function Text(Optional S As String = "ab" & "cd", Optional ByVal T As String, Optional U$ = "u") As String',
  '    Text = "[" & S & "|" & T & "|" & U & "]"',
  'End Function',
  "' Each default is converted to the type of its parameter, as a constant is.",
  'Private Function Kinds(Optional A As Long = Limit, Optional B As Colour = Red, Optional C As Long = 2.5, Optional D As String = 5, Optional E As Boolean = True, Optional F As Double = -1.5, Optional G As Long = -Limit) As Long',
  '    Kinds = 1: If A <> 7 Then Exit Function',
  '    Kinds = 2: If B <> 4 Then Exit Function',
  '    Kinds = 3: If C <> 2 Then Exit Function',
  '    Kinds = 4: If D <> "5" Then Exit Function',
  '    Kinds = 5: If Not E Then Exit Function',
  '    Kinds = 6: If F * 2 <> -3 Then Exit Function',
  '    Kinds = 7: If G <> -7 Then Exit Function',
  '    Kinds = 0',
  'End Function',
  "' As in VB6, Optional may also follow ByVal, and a name in a default is the module's, not the procedure's.",
  'Private Function Order(ByVal Optional A As Long = 3, Optional B As Long = Limit) As Long',
  '    Dim Limit As Long',
  '    Limit = 500',
  '    Order = A + B',
  'End Function',
  'Private Sub Three(A As Long, Optional B As Long = 5, Optional C As Long = 6)',
  '    A = A * 100 + B * 10 + C',
  'End Sub',
  'Public Function Main() As Long',
  '    Dim X As Long',
  '    Main = 1: If Sum(1) <> 16 Then Exit Function',
  '    Main = 2: If Sum(1, 2) <> 8 Then Exit Function',
  '    Main = 3: If Sum(1, 2, (3)) <> 6 Then Exit Function',
  '    Main = 4: If Sum(1, , (3)) <> 14 Then Exit Function',
  '    Main = 5: If Sum(1, , , (4)) <> 20 Then Exit Function',
  '    Main = 6: If Sum(Sum(1), , (Sum(1, 0))) <> 32 Then Exit Function',
  '    Main = 7: If Text() <> "[abcd||u]" Then Exit Function',
  '    Main = 8: If Text(("x")) <> "[x||u]" Then Exit Function',
  '    Main = 9: If Text(, "t") <> "[abcd|t|u]" Then Exit Function',
  '    Main = 10: If Text(, , ("z")) <> "[abcd||z]" Then Exit Function',
  '    Main = 11: If Kinds() <> 0 Then Exit Function',
  '    Main = 12: If Order() <> 10 Or Order(1) <> 8 Then Exit Function',
  '    X = 1: Three X',
  '    Main = 13: If X <> 156 Then Exit Function',
  '    X = 1: Three X, , (9)',
  '    Main = 14: If X <> 159 Then Exit Function',
  '    X = 1: Call Three(X, (2))',
  '    Main = 15: If X <> 126 Then Exit Function',
  '    Main = 42',
  'End Function')
 'by-reference'=@(
  "' A ByRef argument that is given is written through; one that is left out is the procedure's own value,",
  "' new at each call.",
  'Private Function Bump(Optional Count As Long = 10, Optional Label As String = "a", Optional Plain As Long) As Long',
  '    Count = Count + 1',
  '    Label = Label & "!"',
  '    Plain = Plain + 3',
  '    Bump = Count + Plain',
  '    If Label <> "a!" Then Bump = Bump + 1000',
  'End Function',
  "' Hands its own Optional ByRef parameter on, given or left out.",
  'Private Function Relay(Optional Cell As Long = 20) As Long',
  '    Worker Cell',
  '    Worker Cell',
  '    Relay = Cell',
  'End Function',
  "' Each call that leaves Mark out has a Mark of its own.",
  'Private Function Chain(ByVal Count As Long, Optional Mark As Long = 5) As Long',
  '    Dim Total As Long',
  '    Mark = Mark + Count',
  '    If Count > 0 Then Total = Chain(Count - 1)',
  '    Chain = Total + Mark',
  'End Function',
  'Public Function Main() As Long',
  '    Dim X As Long',
  '    Dim Y As Long',
  '    Dim W As String',
  '    Dim Round As Long',
  '    Main = 1: If Bump() <> 14 Then Exit Function',
  '    Main = 2: If Bump() <> 14 Then Exit Function',
  '    X = 7: Y = 8: W = "a"',
  '    Main = 3: If Bump(X, W, Y) <> 19 Then Exit Function',
  '    Main = 4: If X <> 8 Or Y <> 11 Or W <> "a!" Then Exit Function',
  '    Main = 5: If Bump(X) <> 12 Or X <> 9 Then Exit Function',
  '    Main = 6: If Bump(, , Y) <> 25 Or Y <> 14 Then Exit Function',
  '    Main = 7: If Relay() <> 22 Then Exit Function',
  '    X = 1',
  '    Main = 8: If Relay(X) <> 3 Or X <> 3 Then Exit Function',
  '    Main = 9: If Chain(2) <> 18 Then Exit Function',
  '    For Round = 1 To 2000',
  '        X = Bump()',
  '    Next',
  '    Main = 10: If X <> 14 Then Exit Function',
  '    Main = 42',
  'End Function')
 'modules-and-classes'=@(
  'Private Function Fallback(Optional Item As Thing, Optional Loose As Object = Nothing) As Long',
  '    If Item Is Nothing Then Fallback = 1',
  '    If Loose Is Nothing Then Fallback = Fallback + 2',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Item As Thing',
  '    Dim Twice As Long',
  '    Dim Mark As String',
  '    Dim Shift As Long',
  "    ' A procedure of another module.",
  '    Main = 1: If Scaled(1) <> 42 Then Exit Function',
  '    Main = 2: If Other.Scaled(1, 3) <> 43 Then Exit Function',
  '    Shift = 5',
  '    Main = 3: If Scaled(1, , Shift) <> 7 Or Shift <> 6 Then Exit Function',
  '    Idle',
  '    Idle 3',
  "    ' Methods of a class.",
  '    Set Item = New Thing',
  '    Item.Add',
  '    Main = 4: If Item.Total <> 1 Then Exit Function',
  '    Item.Add 5',
  '    Main = 5: If Item.Total <> 6 Then Exit Function',
  '    Twice = 2',
  '    Item.Add 5, Twice',
  '    Main = 6: If Item.Total <> 16 Or Twice <> 0 Then Exit Function',
  '    Twice = 3',
  '    Item.Add , Twice',
  '    Main = 7: If Item.Total <> 19 Then Exit Function',
  '    Main = 8: If Item.Wrapped() <> "<x>" Then Exit Function',
  '    Mark = "("',
  '    Main = 9: If Item.Wrapped(Mark, ")") <> "(x)" Then Exit Function',
  '    Main = 10: If Item.Wrapped(, "]") <> "<x]" Then Exit Function',
  "    ' Objects.",
  '    Main = 11: If Not Item.IsAlone() Then Exit Function',
  '    Main = 12: If Item.IsAlone(Item) Then Exit Function',
  '    Main = 13: If Fallback() <> 3 Then Exit Function',
  '    Main = 14: If Fallback(Item) <> 2 Then Exit Function',
  '    Main = 42',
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
# VB6 refuses the first group too. The second group is VB6 that the compiler does not accept yet, and the
# third concerns starting a thread, which VB6 does not have.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='required-after-optional';Reason='8/2/49';Location='Program.bas:2:';Lines=@('Private Sub F(Optional A As Long, B As Long)','End Sub')+$main},
 @{Name='default-without-optional';Reason='8/2/1';Location='Program.bas:2:';Lines=@('Private Sub F(A As Long = 5)','End Sub')+$main},
 @{Name='default-is-a-parameter';Reason='0/2/10';Location='Program.bas:2:';Lines=@('Private Sub F(A As Long, Optional B As Long = A)','End Sub')+$main},
 @{Name='default-is-a-variable';Reason='0/11/21';Location='Program.bas:3:';Lines=@('Private V As Long','Private Sub F(Optional B As Long = V)','End Sub')+$main},
 @{Name='default-is-a-later-constant';Reason='0/11/22';Location='Program.bas:2:';Lines=@('Private Sub F(Optional A As Long = Later)','End Sub','Private Const Later = 7')+$main},
 @{Name='default-of-wrong-type';Reason='0/11/10';Location='Program.bas:2:';Lines=@('Private Sub F(Optional B As Long = "abc")','End Sub')+$main},
 @{Name='default-too-large';Reason='0/11/10';Location='Program.bas:2:';Lines=@('Private Sub F(Optional B As Integer = 70000)','End Sub')+$main},
 @{Name='nothing-as-a-number';Reason='0/3/22';Location='Program.bas:2:';Lines=@('Private Sub F(Optional B As Long = Nothing)','End Sub')+$main},
 @{Name='optional-array';Reason='0/3/25';Location='Program.bas:2:';Lines=@('Private Sub F(Optional A() As Long)','End Sub')+$main},
 @{Name='optional-type-value';Reason='0/3/25';Location='Program.bas:5:';Lines=@('Private Type Pair','    A As Long','End Type','Private Sub F(Optional P As Pair)','End Sub')+$main},
 @{Name='required-left-out';Reason='0/10/11';Location='Program.bas:5:';Lines=@('Private Sub F(A As Long, Optional B As Long)','End Sub','Public Function Main() As Long','    F , (2)','End Function')},
 @{Name='required-missing-at-end';Reason='0/10/11';Location='Program.bas:5:';Lines=@('Private Sub F(A As Long, B As Long, Optional C As Long)','End Sub','Public Function Main() As Long','    F (1)','End Function')},
 @{Name='too-many-arguments';Reason='0/10/11';Location='Program.bas:5:';Lines=@('Private Sub F(A As Long, Optional B As Long = 4)','End Sub','Public Function Main() As Long','    F (1), (2), (3)','End Function')},
 @{Name='comma-at-end';Reason='8/2/11';Location='Program.bas:6:';Lines=@('Private Function F(A As Long, Optional B As Long = 4) As Long','End Function','Public Function Main() As Long','    Dim X As Long','    Main = F(X, )','End Function')},
 @{Name='comma-at-end-of-statement';Reason='8/2/11';Location='Program.bas:6:';Lines=@('Private Sub F(A As Long, Optional B As Long = 4)','End Sub','Public Function Main() As Long','    Dim X As Long','    F X,','End Function')},
 @{Name='optional-variant';Reason='0/8/90';Location='Program.bas:2:';Lines=@('Private Sub F(Optional A As Variant)','End Sub')+$main},
 @{Name='parameter-array';Reason='8/3/50';Location='Program.bas:2:';Lines=@('Private Sub F(ParamArray A() As Variant)','End Sub')+$main},
 @{Name='default-is-a-library-call';Reason='0/11/27';Location='Program.bas:2:';Lines=@('Private Sub F(Optional B As Long = Len("abc"))','End Sub')+$main},
 @{Name='default-from-another-module';Reason='0/8/12';Location='Program.bas:2:';Lines=@('Private Sub F(Optional B As Long = Base)','End Sub')+$main},
 @{Name='thread-of-optional';Reason='0/8/91';Location='Program.bas:4:';Lines=@('Public Function Main() As Long','    Dim Handle As LongLong','    Handle = CallNew Idle()','End Function')},
 @{Name='optional-handed-to-a-thread';Reason='0/8/92';Location='Program.bas:2:';Lines=@('Private Sub F(Optional Cell As Long = 1)','    Dim Handle As LongLong','    Handle = CallNew Worker(Cell)','End Sub')+$main}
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
Write-Output "PASS $script:assertions assertions: Optional parameters with and without a default, ByVal and ByRef; arguments left out at the end and in the middle of a call; in a module, another module and a class; refused forms are located; evidence: $evidence"
