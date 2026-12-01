# Checks Property procedures: Get, Let and Set in a class and in a standard module, with and without
# arguments, read and assigned as VB6 does it; a Function read without parentheses; and the forms
# that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube property '+[guid]::NewGuid())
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

# The first lines of every class file. The members start at line 7.
$head=@('VERSION 1.0 CLASS','BEGIN',"  MultiUse = -1  'True",'END','Attribute VB_Name = "Thing"','Option Explicit')

# The class of the accepted programs. A class cannot have an array as a member yet, so Item keeps
# its two elements in two variables.
$class=$head+@(
 'Private mCount As Long',
 'Private mTitle As String',
 'Private mFirst As Long',
 'Private mSecond As Long',
 'Private mChild As Thing',
 'Private mHidden As Long',
 'Public Trace As Long',
 'Public Property Get Count() As Long',
 '    Count = mCount',
 'End Property',
 'Public Property Let Count(ByVal V As Long)',
 '    mCount = V',
 'End Property',
 'Public Property Get Title() As String',
 '    Title = mTitle',
 'End Property',
 "' The value is passed ByRef here; the caller's variable must not change.",
 'Public Property Let Title(V As String)',
 '    mTitle = V',
 '    V = "changed"',
 'End Property',
 'Public Property Get Item(ByVal I As Long) As Long',
 '    If I = 1 Then Item = mFirst',
 '    If I = 2 Then Item = mSecond',
 'End Property',
 'Public Property Let Item(ByVal I As Long, ByVal V As Long)',
 '    If I = 1 Then mFirst = V',
 '    If I = 2 Then mSecond = V',
 'End Property',
 'Public Property Get Child() As Thing',
 '    Set Child = mChild',
 'End Property',
 'Public Property Set Child(V As Thing)',
 '    Set mChild = V',
 'End Property',
 "' Inside a Property Get its name is the value it returns.",
 'Public Property Get Twice() As Long',
 '    Twice = mCount',
 '    Twice = Twice * 2',
 '    If mCount = 0 Then Exit Property',
 '    Twice = Twice + 1',
 'End Property',
 'Public Function Plain() As Long',
 '    Plain = 77',
 'End Function',
 "' The class uses its own properties without an object.",
 'Public Property Let Self(ByVal V As Long)',
 '    mCount = V + 1',
 '    Count = Count + 10',
 'End Property',
 'Public Property Get Opt(Optional ByVal I As Long = 1) As Long',
 '    Opt = Item(I)',
 'End Property',
 'Public Property Let Opt(Optional ByVal I As Long = 1, ByVal V As Long)',
 '    Item(I) = V',
 'End Property',
 'Public Function Note(ByVal N As Long) As Long',
 '    Trace = Trace * 10 + N',
 '    Note = N',
 'End Function',
 "' Inside a Property Let its name is the property: reading calls the Get, assigning calls the Let again.",
 'Public Property Get Climb() As Long',
 '    Climb = mHidden',
 'End Property',
 'Public Property Let Climb(ByVal V As Long)',
 '    mHidden = V',
 '    If Climb < 3 Then Climb = Climb + 1',
 'End Property',
 "' A property with only a Let, and one whose Let only the class may use.",
 'Public Property Let Sink(ByVal V As Long)',
 '    mHidden = V * 2',
 'End Property',
 'Public Property Get Guarded() As Long',
 '    Guarded = mHidden',
 'End Property',
 'Private Property Let Guarded(ByVal V As Long)',
 '    mHidden = V',
 'End Property',
 'Public Sub Guard(ByVal V As Long)',
 '    Guarded = V',
 '    Me.Guarded = Me.Guarded + 1',
 'End Sub',
 'Friend Property Get Near() As Long',
 '    Near = mCount + 1',
 'End Property',
 "' A Property Let may take an object; it is assigned without Set.",
 'Public Property Let Linked(ByVal V As Thing)',
 '    Set mChild = V',
 'End Property')

# The second module of the accepted programs: properties of a standard module.
$other=@(
 'Attribute VB_Name = "Other"',
 'Option Explicit',
 'Private mLevel As Long',
 'Private mSeen As Long',
 'Private mLabel As String',
 'Public Property Get Level() As Long',
 '    Level = mLevel',
 'End Property',
 'Public Property Let Level(ByVal V As Long)',
 '    mLevel = V',
 'End Property',
 'Public Property Let Sink(ByVal V As Long)',
 '    mSeen = V',
 'End Property',
 'Public Function Seen() As Long',
 '    Seen = mSeen',
 'End Function',
 'Public Property Get Label() As String',
 '    Label = mLabel',
 'End Property',
 'Public Property Let Label(ByVal V As String)',
 '    mLabel = V & "!"',
 'End Property',
 'Public Property Get Cell(ByVal Row As Long, ByVal Column As Long) As Long',
 '    Cell = Row * 10 + Column + mLevel',
 'End Property',
 'Public Property Let Cell(ByVal Row As Long, ByVal Column As Long, ByVal V As Long)',
 '    mLevel = Row * 100 + Column * 10 + V',
 'End Property')

# Writes a project of the class and two modules into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines,[string]$Optimization,[string[]]$ClassLines=$class){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Thing.cls'),($ClassLines -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Other.bas'),($other -join "`r`n")+"`r`n",$utf8)
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Optimization+'"'),'Source = "Thing.cls"','Source = "Other.bas"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead.
# The expected values are the ones VB6 gave the same statements.
$accepted=[ordered]@{
 'properties-of-an-object'=@(
  'Private Sub Bump(V As Long)',
  '    V = V + 1',
  'End Sub',
  'Public Function Main() As Long',
  '    Main = Numbers()',
  '    If Main = 42 Then Main = Arguments()',
  'End Function',
  'Private Function Numbers() As Long',
  '    Dim T As Thing',
  '    Dim N As String',
  '    Dim X As Long',
  '    Set T = New Thing',
  '    T.Count = 5',
  '    Numbers = 1: If T.Count <> 5 Or T.Twice <> 11 Then Exit Function',
  '    T.Count = T.Count + 1',
  '    Numbers = 2: If T.Count <> 6 Then Exit Function',
  "    ' The assigned value is passed as a value of its own, also to a ByRef parameter.",
  '    N = "abc"',
  '    T.Title = N',
  '    Numbers = 3: If T.Title <> "abc" Or N <> "abc" Then Exit Function',
  '    T.Title = T.Title & "d"',
  '    Numbers = 4: If T.Title <> "abcd" Then Exit Function',
  "    ' A Function is read without parentheses too.",
  '    X = T.Plain',
  '    Numbers = 5: If X <> 77 Or T.Plain + 1 <> 78 Then Exit Function',
  "    ' A property passed to a ByRef parameter is a value: the property keeps what it had.",
  '    Bump (T.Count)',
  '    Numbers = 6: If T.Count <> 6 Then Exit Function',
  '    T.Self = 1',
  '    Numbers = 7: If T.Count <> 12 Then Exit Function',
  '    With T',
  '        .Count = 50',
  '        Numbers = 8: If .Count <> 50 Then Exit Function',
  '        .Count = .Count + .Plain',
  '    End With',
  '    Numbers = 9: If T.Count <> 127 Then Exit Function',
  '    T.Climb = 1',
  '    Numbers = 10: If T.Climb <> 3 Then Exit Function',
  '    T.Sink = 4',
  '    Numbers = 11: If T.Guarded <> 8 Then Exit Function',
  '    T.Guard 20',
  '    Numbers = 12: If T.Guarded <> 21 Or T.Near <> 128 Then Exit Function',
  '    Numbers = 42',
  'End Function',
  'Private Function Arguments() As Long',
  '    Dim T As Thing',
  '    Set T = New Thing',
  '    T.Item(2) = 9',
  '    Arguments = 20: If T.Item(2) <> 9 Or T.Item(1) <> 0 Then Exit Function',
  "    ' The arguments of the property are evaluated before the assigned value.",
  '    T.Item(T.Note(1)) = T.Note(2)',
  '    Arguments = 21: If T.Trace <> 12 Or T.Item(1) <> 2 Then Exit Function',
  '    T.Item(2) = T.Item(1) + T.Item(2)',
  '    Arguments = 22: If T.Item(2) <> 11 Then Exit Function',
  "    ' An Optional argument of a property may be left out; the assigned value is always the last.",
  '    T.Opt = 8',
  '    T.Opt(2) = 7',
  '    Arguments = 23: If T.Opt <> 8 Or T.Opt(2) <> 7 Or T.Opt() <> 8 Then Exit Function',
  '    Arguments = 42',
  'End Function')
 'objects-in-properties'=@(
  'Public Function Main() As Long',
  '    Dim T As Thing',
  '    Dim U As Thing',
  '    Dim W As Thing',
  '    Set T = New Thing',
  '    Set U = New Thing',
  '    Set W = New Thing',
  '    Main = 1: If Not T.Child Is Nothing Then Exit Function',
  '    Set T.Child = U',
  '    Main = 2: If Not T.Child Is U Then Exit Function',
  "    ' A property that returns an object is used as the object.",
  '    T.Child.Count = 4',
  '    Main = 3: If U.Count <> 4 Or T.Child.Count <> 4 Then Exit Function',
  '    Set T.Child.Child = W',
  '    T.Child.Child.Item(1) = 6',
  '    Main = 4: If W.Item(1) <> 6 Or T.Child.Child.Item(1) <> 6 Then Exit Function',
  '    Main = 5: If T.Child.Child.Plain <> 77 Then Exit Function',
  '    Set T.Child = Nothing',
  '    Main = 6: If Not T.Child Is Nothing Then Exit Function',
  "    ' A Property Let that takes an object is assigned without Set.",
  '    T.Linked = W',
  '    Main = 7: If Not T.Child Is W Then Exit Function',
  '    With T.Child',
  '        .Count = 3',
  '    End With',
  '    Main = 8: If W.Count <> 3 Then Exit Function',
  '    Main = 42',
  'End Function')
 'properties-of-a-module'=@(
  'Private mTotal As Long',
  'Public Property Get Total() As Long',
  '    Total = mTotal',
  'End Property',
  'Public Property Let Total(ByVal V As Long)',
  '    mTotal = V',
  'End Property',
  'Private Function Half() As Long',
  '    Half = Total \ 2',
  'End Function',
  'Public Function Main() As Long',
  '    Dim X As Long',
  '    Total = 3',
  '    Total = Total + 4',
  '    Main = 1: If Total <> 7 Or Program.Total <> 7 Then Exit Function',
  '    Program.Total = 9',
  '    Main = 2: If Total <> 9 Then Exit Function',
  "    ' A Function of the module is read without parentheses.",
  '    X = Half',
  '    Main = 3: If X <> 4 Or Half + Half <> 8 Then Exit Function',
  "    ' Properties of another module, with and without its name.",
  '    Level = 5',
  '    Other.Level = Other.Level + Level',
  '    Main = 4: If Level <> 10 Or Other.Level <> 10 Then Exit Function',
  '    Sink = 6',
  '    Main = 5: If Seen <> 6 Or Other.Seen <> 6 Then Exit Function',
  '    Other.Sink = 7',
  '    Main = 6: If Other.Seen() <> 7 Then Exit Function',
  '    Label = "top"',
  '    Main = 7: If Label <> "top!" Or Other.Label & "?" <> "top!?" Then Exit Function',
  '    Level = 1',
  '    Main = 8: If Cell(2, 3) <> 24 Or Other.Cell(4, 5) <> 46 Then Exit Function',
  '    Cell(1, 2) = 3',
  '    Main = 9: If Level <> 123 Then Exit Function',
  '    Other.Cell(2, 0) = 0',
  '    Main = 10: If Other.Level <> 200 Then Exit Function',
  '    Main = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 foreach($level in '0','2'){
  $manifest=New-Project ($name+'-O'+$level) $accepted[$name] $level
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
$get=@('Public Property Get P() As Long','End Property')
$let=@('Public Property Let P(ByVal V As Long)','End Property')
$indexed=@('Public Property Get P(ByVal I As Long) As Long','End Property')
function Use([string]$Statement){@('Public Function Main() As Long','    Dim T As Thing','    Dim U As Thing','    Dim X As Long','    Set T = New Thing',('    '+$Statement),'    Main = 42','End Function')}
$rejected=@(
 @{Name='let-of-another-type';Reason='0/3/30';Location='Thing.cls:9:';Class=$get+@('Public Property Let P(ByVal V As String)','End Property');Lines=$main},
 @{Name='let-with-another-passing-mode';Reason='0/3/30';Location='Thing.cls:9:';Class=$indexed+@('Public Property Let P(I As Long, ByVal V As Long)','End Property');Lines=$main},
 @{Name='let-with-another-parameter-name';Reason='0/3/30';Location='Thing.cls:9:';Class=$indexed+@('Public Property Let P(ByVal J As Long, ByVal V As Long)','End Property');Lines=$main},
 @{Name='let-with-fewer-parameters';Reason='0/3/30';Location='Thing.cls:9:';Class=$indexed+$let;Lines=$main},
 @{Name='let-with-more-parameters';Reason='0/3/30';Location='Thing.cls:9:';Class=$get+@('Public Property Let P(ByVal I As Long, ByVal V As Long)','End Property');Lines=$main},
 @{Name='let-with-another-argument-type';Reason='0/3/30';Location='Thing.cls:9:';Class=$indexed+@('Public Property Let P(ByVal I As String, ByVal V As Long)','End Property');Lines=$main},
 @{Name='set-of-a-number';Reason='0/3/30';Location='Thing.cls:7:';Class=@('Public Property Set P(ByVal V As Long)','End Property');Lines=$main},
 @{Name='let-without-a-value';Reason='0/3/29';Location='Thing.cls:7:';Class=@('Public Property Let P()','End Property');Lines=$main},
 @{Name='let-with-an-optional-value';Reason='0/3/29';Location='Thing.cls:7:';Class=@('Public Property Let P(Optional ByVal V As Long)','End Property');Lines=$main},
 @{Name='let-with-two-values-after-optional';Reason='8/2/49';Location='Thing.cls:7:';Class=@('Public Property Let P(Optional ByVal I As Long, ByVal J As Long, ByVal V As Long)','End Property');Lines=$main},
 @{Name='assignment-to-a-read-only-property';Reason='0/3/21';Location='Program.bas:7:';Class=$get;Lines=(Use 'T.P = 1')},
 @{Name='read-of-a-write-only-property';Reason='0/2/11';Location='Program.bas:7:';Class=$let;Lines=(Use 'X = T.P')},
 @{Name='set-of-a-property-with-only-let';Reason='0/3/31';Location='Program.bas:7:';Class=@('Public Property Let P(ByVal V As Thing)','End Property');Lines=(Use 'Set T.P = U')},
 @{Name='let-of-a-property-with-only-set';Reason='0/3/31';Location='Program.bas:7:';Class=@('Public Property Set P(ByVal V As Thing)','End Property');Lines=(Use 'T.P = U')},
 @{Name='let-used-as-a-sub';Reason='0/3/31';Location='Program.bas:7:';Class=$get+$let;Lines=(Use 'T.P 5')},
 @{Name='get-used-as-a-statement';Reason='0/3/31';Location='Program.bas:7:';Class=$get;Lines=(Use 'T.P')},
 @{Name='let-that-is-private';Reason='0/2/12';Location='Program.bas:7:';Class=$get+@('Private Property Let P(ByVal V As Long)','End Property');Lines=(Use 'T.P = 1')},
 @{Name='assignment-with-a-missing-argument';Reason='0/10/11';Location='Program.bas:7:';Class=$indexed+@('Public Property Let P(ByVal I As Long, ByVal V As Long)','End Property');Lines=(Use 'T.P = 1')},
 @{Name='assignment-with-too-many-arguments';Reason='0/10/11';Location='Program.bas:7:';Class=$get+$let;Lines=(Use 'T.P(1) = 2')},
 @{Name='function-that-needs-an-argument';Reason='0/10/11';Location='Program.bas:7:';Class=@('Public Function F(ByVal A As Long) As Long','End Function');Lines=(Use 'X = T.F')},
 @{Name='property-and-sub-of-one-name';Reason='0/1/1';Location='Thing.cls:9:';Class=$get+@('Public Sub P()','End Sub');Lines=$main},
 @{Name='let-and-sub-of-one-name';Reason='0/1/1';Location='Thing.cls:7:';Class=$let+@('Public Sub P()','End Sub');Lines=$main},
 @{Name='let-and-variable-of-one-name';Reason='0/1/1';Location='Thing.cls:8:';Class=@('Public P As Long')+$let;Lines=$main},
 @{Name='two-gets-of-one-name';Reason='0/1/1';Location='Thing.cls:9:';Class=$get+$get;Lines=$main},
 @{Name='two-lets-of-one-name';Reason='0/1/1';Location='Thing.cls:9:';Class=$let+$let;Lines=$main},
 @{Name='exit-sub-in-a-property';Reason='8/2/19';Location='Thing.cls:8:';Class=@('Public Property Let P(ByVal V As Long)','    Exit Sub','End Property');Lines=$main},
 @{Name='exit-property-in-a-sub';Reason='8/2/19';Location='Thing.cls:8:';Class=@('Public Sub P()','    Exit Property','End Sub');Lines=$main},
 @{Name='end-sub-for-a-property';Reason='8/2/1';Location='Thing.cls:8:';Class=@('Public Property Let P(ByVal V As Long)','End Sub');Lines=$main},
 @{Name='property-without-get-let-or-set';Reason='8/2/51';Location='Thing.cls:7:';Class=@('Public Property P() As Long','End Property');Lines=$main},
 @{Name='property-in-a-module-of-another-type';Reason='0/3/30';Location='Program.bas:4:';Class=@();Lines=@('Public Property Get P() As Long','End Property','Public Property Let P(ByVal V As Boolean)','End Property')+$main},
 @{Name='required-after-optional-in-a-function';Reason='8/2/49';Location='Program.bas:2:';Class=@();Lines=@('Private Function F(Optional ByVal A As Long, ByVal B As Long) As Long','End Function')+$main},
 @{Name='property-get-without-a-type';Reason='8/2/8';Location='Thing.cls:7:';Class=@('Public Property Get P()','End Property');Lines=$main}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0' ($head+$case.Class)
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: Property Get, Let and Set of a class and of a module, with arguments and Optional arguments, objects in properties, a Function read without parentheses; refused forms are located; evidence: $evidence"
