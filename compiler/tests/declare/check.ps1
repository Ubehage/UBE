# Checks Declare: procedures of a library called with numbers, text, As Any and ByVal at the call site,
# in a module, another module and a class; a missing library and a missing procedure; and the forms that
# are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube declare '+[guid]::NewGuid())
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

# The second module of every program: library procedures that are Public, Public by default, and Private.
$other=@(
 'Attribute VB_Name = "Other"',
 'Option Explicit',
 'Public Declare Function Product Lib "kernel32" Alias "MulDiv" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long',
 'Declare Function Ticks Lib "kernel32" Alias "GetTickCount64" () As LongLong',
 'Private Declare Function Hidden Lib "kernel32" Alias "GetTickCount" () As Long',
 'Public Function Shown() As Boolean',
 '    Shown = Hidden() <> 0',
 'End Function')

# The class of every program: a class may have a Private library procedure.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 'END',
 'Attribute VB_Name = "Thing"',
 'Option Explicit',
 'Private Declare Function MulDiv Lib "kernel32" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long',
 'Private Declare Function lstrlenA Lib "kernel32" (ByVal Text As String) As Long',
 'Private Declare Function CharUpperA Lib "user32" (ByVal Text As String) As LongLong',
 'Public Factor As Long',
 'Public Title As String',
 'Public Function Scaled(ByVal Value As Long) As Long',
 '    Scaled = MulDiv(Value, Factor, 1)',
 'End Function',
 'Public Function Length() As Long',
 '    Length = lstrlenA(Title)',
 'End Function',
 'Public Sub Raise()',
 '    Dim Address As LongLong',
 '    Address = CharUpperA(Title)',
 'End Sub')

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
# The procedures are those of Windows itself (kernel32) and of its C library (msvcrt).
$accepted=[ordered]@{
 'numbers'=@(
  'Private Declare Function GetTickCount Lib "kernel32" () As Long',
  'Private Declare Function MulDiv Lib "kernel32" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long',
  'Private Declare Function QueryPerformanceCounter Lib "kernel32" (C As LongLong) As Long',
  'Private Declare Sub SetLastError Lib "kernel32" (ByVal E As Long)',
  'Private Declare Function GetLastError Lib "kernel32" () As Long',
  'Private Declare Function GetCurrentProcessId Lib "KERNEL32.DLL" () As Long',
  'Private Declare Function sqrt Lib "msvcrt" (ByVal X As Double) As Double',
  'Private Declare Function sqrtf Lib "msvcrt" (ByVal X As Single) As Single',
  'Private Declare Function IsDebuggerPresent Lib "kernel32" () As Boolean',
  'Private Declare Function Tick64 Lib "kernel32" Alias "GetTickCount64" () As LongLong',
  'Private Declare Function Short Lib "kernel32" Alias "MulDiv" (ByVal A As Integer, ByVal B As Byte, ByVal C As Long) As Integer',
  'Private Declare Function Small Lib "kernel32" Alias "MulDiv" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Byte',
  'Private Declare Function Truth Lib "kernel32" Alias "MulDiv" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Boolean',
  'Private Declare Function Pid& Lib "kernel32" Alias "GetCurrentProcessId" ()',
  'Public Function Main() As Long',
  '    Dim Q As LongLong',
  '    Dim L As Long',
  '    Dim D As Double',
  '    Dim S As Single',
  '    Main = 1: If GetTickCount() = 0 Then Exit Function',
  '    Main = 2: If MulDiv(6, 7, 1) <> 42 Then Exit Function',
  '    Main = 3: If MulDiv(-6, 7, 1) <> -42 Then Exit Function',
  '    Main = 4: If QueryPerformanceCounter(Q) = 0 Or Q <= 0 Then Exit Function',
  '    Main = 5: If GetCurrentProcessId() = 0 Then Exit Function',
  '    SetLastError 1234',
  '    Main = 6: If GetLastError() <> 1234 Then Exit Function',
  '    D = sqrt(16)',
  '    Main = 7: If D <> 4 Then Exit Function',
  '    S = sqrtf(9)',
  '    Main = 8: If S <> 3 Then Exit Function',
  '    Main = 9: If IsDebuggerPresent() Then Exit Function',
  '    Main = 10: If Tick64() <= 0 Then Exit Function',
  "    ' An argument for a ByVal parameter is converted to its type, as for any procedure.",
  '    L = 6',
  '    Main = 11: If MulDiv(L, 7.4, 1) <> 42 Then Exit Function',
  "    ' A result is brought to the width of its type.",
  '    Main = 12: If Short(-3, 200, 1) <> -600 Then Exit Function',
  '    Main = 13: If Small(300, 1, 1) <> 44 Then Exit Function',
  '    Main = 14: If Not Truth(2, 1, 1) Or Truth(0, 1, 1) Then Exit Function',
  '    Main = 15: If Truth(2, 1, 1) <> True Then Exit Function',
  '    Main = 16: If Pid() <> GetCurrentProcessId() Then Exit Function',
  "    ' A Function of a library may be called as a statement.",
  '    GetTickCount',
  '    Call MulDiv(1, 2, 3)',
  '    Main = 42',
  'End Function')
 'memory'=@(
  'Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (D As Any, S As Any, ByVal N As LongLong)',
  'Private Declare Sub CopyLong Lib "kernel32" Alias "RtlMoveMemory" (D As Long, S As Long, ByVal N As LongLong)',
  'Private Declare Function GetProcessHeap Lib "kernel32" () As LongLong',
  'Private Declare Function HeapAlloc Lib "kernel32" (ByVal H As LongLong, ByVal F As Long, ByVal N As LongLong) As LongLong',
  'Private Declare Function HeapFree Lib "kernel32" (ByVal H As LongLong, ByVal F As Long, ByVal P As LongLong) As Long',
  'Private Function Passed(ByRef Cell As Long) As Long',
  "    ' A ByRef parameter of this procedure is handed on by its address.",
  '    Dim Q As LongLong',
  '    Q = 31',
  '    CopyMemory Cell, Q, 4',
  '    Passed = Cell',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Q As LongLong',
  '    Dim R As LongLong',
  '    Dim L As Long',
  '    Dim M As Long',
  '    Dim P As LongLong',
  '    Dim I As Integer',
  '    Dim B As Byte',
  '    Dim A(3) As LongLong',
  "    ' A variable is passed by its address. The library writes four bytes of a Long; its sign is restored.",
  '    Q = 2147483647',
  '    Q = Q * 2 + 1',
  '    L = 5',
  '    CopyMemory L, Q, 4',
  '    Main = 1: If L <> -1 Then Exit Function',
  '    Main = 2: If L + 1 <> 0 Then Exit Function',
  '    Q = 65535',
  '    CopyMemory I, Q, 2',
  '    Main = 3: If I <> -1 Then Exit Function',
  '    Q = 255',
  '    CopyMemory B, Q, 1',
  '    Main = 4: If B <> 255 Then Exit Function',
  "    ' ByVal at the call site: the value is passed where the address would be.",
  '    P = HeapAlloc(GetProcessHeap(), 8, 16)',
  '    Main = 5: If P = 0 Then Exit Function',
  '    Q = 123456789012',
  '    CopyMemory ByVal P, Q, 8',
  '    CopyMemory R, ByVal P, 8',
  '    Main = 6: If R <> 123456789012 Then Exit Function',
  "    ' A value that is not a variable is passed as a copy; ByVal also works inside Call.",
  '    Call CopyMemory(ByVal P + 8, (77), 4)',
  '    L = 0',
  '    Call CopyMemory(L, ByVal P + 8, 4)',
  '    Main = 7: If L <> 77 Then Exit Function',
  "    ' ByVal for a ByRef parameter that has a type.",
  '    M = -5',
  '    CopyLong ByVal P, M, 4',
  '    L = 0',
  '    CopyLong L, ByVal P, 4',
  '    Main = 8: If L <> -5 Then Exit Function',
  '    Main = 9: If HeapFree(GetProcessHeap(), 0, P) = 0 Then Exit Function',
  "    ' An element of an array, and a parameter passed on.",
  '    A(1) = 9',
  '    CopyMemory A(2), A(1), 8',
  '    Main = 10: If A(2) <> 9 Then Exit Function',
  '    L = 1',
  '    Main = 11: If Passed(L) <> 31 Or L <> 31 Then Exit Function',
  '    Main = 42',
  'End Function')
 'missing-library'=@(
  'Private Declare Function Missing1 Lib "no-such-library-here" () As Long',
  'Private Declare Function Missing2 Lib "kernel32" Alias "NoSuchProcedureHere" () As Long',
  'Private Declare Sub Missing3 Lib "kernel32" Alias "NoSuchProcedureHere" (ByVal A As Long)',
  'Private Declare Function Never Lib "no-such-library-here" () As Long',
  "' Without a handler the statement that fails is skipped, as for any failing call.",
  'Private Function Unhandled() As Long',
  '    Dim X As Long',
  '    X = 5',
  '    X = Missing1()',
  '    Unhandled = X + Err.Number',
  '    Err.Clear',
  'End Function',
  'Private Function Handled() As Long',
  '    On Error GoTo Failed',
  '    Handled = Missing2()',
  '    Handled = 1',
  '    Exit Function',
  'Failed:',
  '    Handled = Err.Number',
  '    Err.Clear',
  'End Function',
  'Public Function Main() As Long',
  '    Dim X As Long',
  '    On Error Resume Next',
  "    ' The library is loaded at the call: error 53 without it, error 453 without the procedure.",
  '    X = 5',
  '    X = Missing1()',
  '    Main = 1: If Err.Number <> 53 Or X <> 5 Then Exit Function',
  '    Err.Clear',
  '    X = Missing2()',
  '    Main = 2: If Err.Number <> 453 Or X <> 5 Then Exit Function',
  '    Err.Clear',
  '    X = Missing1()',
  '    Main = 3: If Err.Number <> 53 Then Exit Function',
  '    Err.Clear',
  '    Missing3 1',
  '    Main = 4: If Err.Number <> 453 Then Exit Function',
  '    Err.Clear',
  '    Main = 5: If Unhandled() <> 58 Then Exit Function',
  '    Main = 6: If Handled() <> 453 Then Exit Function',
  "    ' A library procedure that is never called is never looked for.",
  '    If X = 6 Then X = Never()',
  '    Main = 7: If Err.Number <> 0 Then Exit Function',
  '    Main = 42',
  'End Function')
 'text'=@(
  'Private Declare Function lstrlenA Lib "kernel32" (ByVal Text As String) As Long',
  'Private Declare Function CharUpperA Lib "user32" (ByVal Text As String) As LongLong',
  'Private Declare Function lstrcpyA Lib "kernel32" (ByVal Target As String, ByVal Source As String) As LongLong',
  'Private Declare Function lstrcmpA Lib "kernel32" (ByVal First As String, ByVal Second As String) As Long',
  'Private Declare Function memcpy Lib "msvcrt" (ByVal Target As String, ByVal Source As String, ByVal Count As LongLong) As LongLong',
  'Private Declare Function LengthOfAny Lib "kernel32" Alias "lstrlenA" (ByRef Text As Any) As Long',
  'Private Declare Function UpperOfAny Lib "user32" Alias "CharUpperA" (ByRef Text As Any) As LongLong',
  'Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (D As Any, S As Any, ByVal N As LongLong)',
  'Private Declare Function GetACP Lib "kernel32" () As Long',
  'Private Declare Function MissingText Lib "no-such-library-here" (ByVal First As String, ByVal Second As String) As Long',
  'Private Type Person',
  '    Age As Long',
  '    Title As String',
  'End Type',
  'Private Const Fixed As String = "constant"',
  'Private Shared As String',
  'Private Function Twice(ByVal Text As String) As String',
  '    Twice = Text & Text',
  'End Function',
  "' A ByRef parameter of this procedure is handed on, and gets the text back.",
  'Private Sub Raise(ByRef Text As String)',
  '    Dim Address As LongLong',
  '    Address = CharUpperA(Text)',
  'End Sub',
  "' The result of a Function is a variable too.",
  'Private Function Raised(ByVal Text As String) As String',
  '    Dim Address As LongLong',
  '    Raised = Text',
  '    Address = CharUpperA(Raised)',
  'End Function',
  'Private Function Failing() As Long',
  '    Dim S As String',
  '    Dim X As Long',
  '    On Error Resume Next',
  '    S = "kept"',
  '    X = 5',
  '    X = MissingText(S, S & "!")',
  '    Failing = 1: If Err.Number <> 53 Or X <> 5 Or S <> "kept" Then Exit Function',
  '    Err.Clear',
  '    Failing = 0',
  'End Function',
  'Private Function Places() As Long',
  '    Dim S As String',
  '    Dim Address As LongLong',
  '    Dim Names(2) As String',
  '    Dim Who As Person',
  '    Dim Item As Thing',
  '    Dim L As Long',
  '    Dim I As Long',
  "    ' An element, a field, a variable of the module, a property and a parameter.",
  '    Names(1) = "one"',
  '    Address = CharUpperA(Names(1))',
  '    Places = 14: If Names(1) <> "ONE" Or Names(0) <> "" Or Names(2) <> "" Then Exit Function',
  '    Who.Age = 30',
  '    Who.Title = "ann"',
  '    Address = CharUpperA(Who.Title)',
  '    Places = 15: If Who.Title <> "ANN" Or Who.Age <> 30 Then Exit Function',
  '    Shared = "shared"',
  '    Address = CharUpperA(Shared)',
  '    Places = 16: If Shared <> "SHARED" Then Exit Function',
  '    S = "passed"',
  '    Raise S',
  '    Places = 17: If S <> "PASSED" Then Exit Function',
  '    Places = 18: If Raised("result") <> "RESULT" Then Exit Function',
  '    Set Item = New Thing',
  '    Item.Title = "thing"',
  '    Places = 19: If Item.Length() <> 5 Then Exit Function',
  '    Item.Raise',
  '    Places = 20: If Item.Title <> "THING" Then Exit Function',
  "    ' A library that is missing: the error is 53, the text is unchanged and its bytes are released.",
  '    Places = 21: If Failing() <> 0 Then Exit Function',
  "    ' Letters outside ASCII go through the code page of the system and come back.",
  '    If GetACP() = 1252 Or GetACP() = 65001 Then',
  ('        S = "bl'+[char]0xE5+'b'+[char]0xE6+'r"'),
  '        L = lstrlenA(S)',
  '        Places = 22: If L <> 6 And L <> 8 Then Exit Function',
  ('        Places = 23: If S <> "bl'+[char]0xE5+'b'+[char]0xE6+'r" Then Exit Function'),
  '    End If',
  "    ' Many calls: every text made on the way is released or collected.",
  '    S = "loop"',
  '    For I = 1 To 20000',
  '        Address = CharUpperA(S)',
  '        Places = 24: If lstrlenA(S & "x") <> 5 Then Exit Function',
  '    Next I',
  '    Places = 25: If S <> "LOOP" Then Exit Function',
  '    Places = 42',
  'End Function',
  'Public Function Main() As Long',
  '    Dim S As String',
  '    Dim Buffer As String',
  '    Dim Blank As String',
  '    Dim Address As LongLong',
  '    Dim L As Long',
  "    ' Text is handed over as bytes that end with zero.",
  '    Main = 1: If lstrlenA("seven") <> 5 Then Exit Function',
  '    S = "hello"',
  '    Main = 2: If lstrlenA(S) <> 5 Or S <> "hello" Then Exit Function',
  '    Main = 3: If lstrlenA(Blank) <> 0 Or lstrlenA("") <> 0 Then Exit Function',
  "    ' What the library writes comes back into the variable.",
  '    Address = CharUpperA(S)',
  '    Main = 4: If S <> "HELLO" Then Exit Function',
  "    ' A value that is not a variable is passed as a copy.",
  '    Main = 5: If lstrlenA(Twice(S)) <> 10 Or lstrlenA(S & "!") <> 6 Or lstrlenA(Fixed) <> 8 Then Exit Function',
  "    ' The text keeps its length, whatever the library writes into it.",
  '    Buffer = "........"',
  '    Address = memcpy(Buffer, "abcdef", 3)',
  '    Main = 6: If Buffer <> "abc....." Then Exit Function',
  '    Address = lstrcpyA(Buffer, "xy")',
  '    Main = 7: If lstrlenA(Buffer) <> 2 Then Exit Function',
  '    Main = 8: If lstrcmpA("abc", "abc") <> 0 Or lstrcmpA("abc", "abd") >= 0 Or lstrcmpA(S, S) <> 0 Then Exit Function',
  "    ' ByVal text for a parameter that is As Any.",
  '    Main = 9: If LengthOfAny(ByVal S) <> 5 Or LengthOfAny(ByVal "four") <> 4 Then Exit Function',
  '    S = "mixed Case"',
  '    Address = UpperOfAny(ByVal S)',
  '    Main = 10: If S <> "MIXED CASE" Then Exit Function',
  '    L = 0',
  '    CopyMemory L, ByVal "A", 1',
  '    Main = 11: If L <> 65 Then Exit Function',
  "    ' A variable in parentheses is a value: nothing comes back.",
  '    S = "keep"',
  '    Address = CharUpperA((S))',
  '    Main = 12: If S <> "keep" Then Exit Function',
  "    ' A number is converted to text, as for any ByVal parameter.",
  '    Main = 13: If lstrlenA(12345) <> 5 Then Exit Function',
  '    Main = Places()',
  'End Function')
 'modules-and-classes'=@(
  'Public Function Main() As Long',
  '    Dim Item As Thing',
  '    Main = 1: If Product(6, 7, 1) <> 42 Then Exit Function',
  '    Main = 2: If Other.Product(3, 4, 1) <> 12 Then Exit Function',
  '    Main = 3: If Ticks() <= 0 Or Other.Ticks() <= 0 Then Exit Function',
  '    Main = 4: If Not Shown() Then Exit Function',
  '    Set Item = New Thing',
  '    Item.Factor = 5',
  '    Main = 5: If Item.Scaled(8) <> 40 Then Exit Function',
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
$tick='Private Declare Function GetTickCount Lib "kernel32" () As Long'
$copy='Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (D As Any, S As Any, ByVal N As LongLong)'
$head=$class[0..5]
$rejected=@(
 @{Name='byval-for-an-ordinary-procedure';Reason='0/3/32';Location='Program.bas:6:';Lines=@('Private Sub Plain(A As Long)','End Sub','Public Function Main() As Long','    Dim X As Long','    Plain ByVal X','End Function')},
 @{Name='byval-for-a-byval-parameter';Reason='0/3/32';Location='Program.bas:4:';Lines=@('Private Declare Sub Sleep Lib "kernel32" (ByVal M As Long)','Public Function Main() As Long','    Sleep ByVal 0','End Function')},
 @{Name='any-in-an-ordinary-procedure';Reason='8/3/4';Location='Program.bas:2:';Lines=@('Private Sub Plain(A As Any)','End Sub')+$main},
 @{Name='any-as-a-result';Reason='8/3/4';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "kernel32" () As Any')+$main},
 @{Name='any-as-a-variable';Reason='8/3/4';Location='Program.bas:2:';Lines=@('Private V As Any')+$main},
 @{Name='public-declare-in-a-class';Reason='8/3/42';Location='Thing.cls:7:';Lines=$main;Class=$head+@('Public Declare Function GetTickCount Lib "kernel32" () As Long')},
 @{Name='plain-declare-in-a-class';Reason='8/3/42';Location='Thing.cls:7:';Lines=$main;Class=$head+@('Declare Function GetTickCount Lib "kernel32" () As Long')},
 @{Name='private-declare-of-another-module';Reason='0/2/12';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Main = Other.Hidden()','End Function')},
 @{Name='declare-without-lib';Reason='8/2/52';Location='Program.bas:2:';Lines=@('Private Declare Function GetTickCount () As Long')+$main},
 @{Name='lib-without-text';Reason='8/2/52';Location='Program.bas:2:';Lines=@('Private Declare Function GetTickCount Lib kernel32 () As Long')+$main},
 @{Name='alias-without-text';Reason='8/2/52';Location='Program.bas:2:';Lines=@('Private Declare Function GetTickCount Lib "kernel32" Alias Ticks () As Long')+$main},
 @{Name='declare-without-sub-or-function';Reason='8/2/53';Location='Program.bas:2:';Lines=@('Private Declare GetTickCount Lib "kernel32" () As Long')+$main},
 @{Name='declare-sub-with-a-type';Reason='8/2/3';Location='Program.bas:2:';Lines=@('Private Declare Sub Sleep Lib "kernel32" (ByVal M As Long) As Long')+$main},
 @{Name='declare-inside-a-procedure';Reason='8/3/4';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Declare Function GetTickCount Lib "kernel32" () As Long','End Function')},
 @{Name='name-used-twice';Reason='0/1/1';Location='Program.bas:3:';Lines=@($tick,$tick)+$main},
 @{Name='name-of-a-sub';Reason='0/1/1';Location='Program.bas:3:';Lines=@($tick,'Private Sub GetTickCount()','End Sub')+$main},
 @{Name='sub-used-as-a-value';Reason='0/3/16';Location='Program.bas:5:';Lines=@('Private Declare Sub Sleep Lib "kernel32" (ByVal M As Long)','Public Function Main() As Long','    Dim X As Long','    X = Sleep(0)','End Function')},
 @{Name='too-few-arguments';Reason='0/10/11';Location='Program.bas:4:';Lines=@('Private Declare Function MulDiv Lib "kernel32" (ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long','Public Function Main() As Long','    Main = MulDiv(1, 2)','End Function')},
 @{Name='variable-of-another-type';Reason='0/10/12';Location='Program.bas:5:';Lines=@('Private Declare Function QueryPerformanceCounter Lib "kernel32" (C As LongLong) As Long','Public Function Main() As Long','    Dim L As Long','    Main = QueryPerformanceCounter(L)','End Function')},
 @{Name='declare-as-the-entry';Reason='0/3/6';Location='Program.bas:2:';Lines=@('Public Declare Function Main Lib "kernel32" Alias "GetTickCount" () As Long')},
 @{Name='declare-without-a-type';Reason='8/2/8';Location='Program.bas:2:';Lines=@('Private Declare Function GetTickCount Lib "kernel32" ()')+$main},
 @{Name='optional-parameter';Reason='8/3/54';Location='Program.bas:2:';Lines=@('Private Declare Function MulDiv Lib "kernel32" (ByVal A As Long, ByVal B As Long, Optional ByVal C As Long = 1) As Long')+$main},
 @{Name='byref-string-parameter';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function lstrlenA Lib "kernel32" (S As String) As Long')+$main},
 @{Name='string-result';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function GetCommandLineA Lib "kernel32" () As String')+$main},
 @{Name='type-parameter';Reason='0/8/93';Location='Program.bas:5:';Lines=@('Private Type Pair','    A As Long','End Type','Private Declare Sub GetSystemTime Lib "kernel32" (T As Pair)')+$main},
 @{Name='array-parameter';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "kernel32" (P() As Long) As Long')+$main},
 @{Name='object-parameter';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "kernel32" (ByVal P As Object) As Long')+$main},
 @{Name='variant-parameter';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "kernel32" (P As Variant) As Long')+$main},
 @{Name='byval-any-parameter';Reason='0/8/93';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "kernel32" (ByVal P As Any) As Long')+$main},
 @{Name='string-for-any';Reason='0/8/93';Location='Program.bas:6:';Lines=@($copy,'Public Function Main() As Long','    Dim S As String','    Dim L As Long','    CopyMemory L, S, 4','End Function')},
 @{Name='text-after-byval-for-a-typed-parameter';Reason='0/8/93';Location='Program.bas:5:';Lines=@('Private Declare Sub CopyLong Lib "kernel32" Alias "RtlMoveMemory" (D As Long, S As Long, ByVal N As LongLong)','Public Function Main() As Long','    Dim L As Long','    CopyLong L, ByVal "abc", 4','End Function')},
 @{Name='element-after-byval';Reason='0/8/93';Location='Program.bas:6:';Lines=@($copy,'Public Function Main() As Long','    Dim L As Long','    Dim A(3) As String','    CopyMemory L, ByVal A(1), 4','End Function')},
 @{Name='array-for-text';Reason='0/3/10';Location='Program.bas:5:';Lines=@('Private Declare Function lstrlenA Lib "kernel32" (ByVal S As String) As Long','Public Function Main() As Long','    Dim A(3) As String','    Main = lstrlenA(A)','End Function')},
 @{Name='array-for-any';Reason='0/8/93';Location='Program.bas:6:';Lines=@($copy,'Public Function Main() As Long','    Dim A(3) As Long','    Dim L As Long','    CopyMemory L, A, 4','End Function')},
 @{Name='procedure-by-number';Reason='0/8/94';Location='Program.bas:2:';Lines=@('Private Declare Function ByNumber Lib "kernel32" Alias "#3" () As Long')+$main},
 @{Name='empty-library-name';Reason='0/8/94';Location='Program.bas:2:';Lines=@('Private Declare Function F Lib "" () As Long')+$main},
 @{Name='thread-of-a-library-procedure';Reason='0/3/17';Location='Program.bas:5:';Lines=@('Private Declare Sub Sleep Lib "kernel32" (ByVal M As Long)','Public Function Main() As Long','    Dim Handle As LongLong','    Handle = CallNew Sleep(1)','End Function')}
)
foreach($case in $rejected){
 $classLines=$class
 if($case.ContainsKey('Class')){$classLines=$case.Class}
 $manifest=New-Project $case.Name $case.Lines '0' $classLines
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: Declare with numbers, text, As Any and ByVal at the call site, in a module, another module and a class; a missing library and procedure; refused forms are located; evidence: $evidence"
