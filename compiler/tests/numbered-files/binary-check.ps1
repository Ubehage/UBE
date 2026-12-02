# Checks Binary and Random files: Open ... For Binary and For Random, Get, Put, the Seek statement
# and the functions Seek and Loc. The programs write files and the bytes are compared with the bytes
# Visual Basic 6 wrote in a probe; positions, ends of file and errors are the ones VB6 gave.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube numbered files binary '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[string]$Folder,[int]$Deadline=60000){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$Folder;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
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
function Hex([string]$Path){(([IO.File]::ReadAllBytes($Path)|ForEach-Object{$_.ToString('X2')}) -join ' ')}

# Helpers shared by the programs: each returns the error number a statement raised, or zero.
$helpers=@(
 "' Reads a Long from Number at Place, or where the file stands when Place is zero and Given is False.",
 "' Returns the error number, or zero.",
 'Private Function GetOn(ByVal Number As Long, ByVal Place As Long, ByVal Given As Boolean) As Long',
 '    Dim L As Long',
 '    On Error GoTo Failed',
 '    If Given Then Get #Number, Place, L',
 '    If Not Given Then Get #Number, , L',
 '    Exit Function',
 'Failed:',
 '    GetOn = Err.Number',
 'End Function',
 "' Writes a Long to Number in the same way. Returns the error number, or zero.",
 'Private Function PutOn(ByVal Number As Long, ByVal Place As Long, ByVal Given As Boolean) As Long',
 '    Dim L As Long',
 '    On Error GoTo Failed',
 '    If Given Then Put #Number, Place, L',
 '    If Not Given Then Put #Number, , L',
 '    Exit Function',
 'Failed:',
 '    PutOn = Err.Number',
 'End Function',
 "' Moves Number to Place. Returns the error number, or zero.",
 'Private Function SeekOn(ByVal Number As Long, ByVal Place As Long) As Long',
 '    On Error GoTo Failed',
 '    Seek #Number, Place',
 '    Exit Function',
 'Failed:',
 '    SeekOn = Err.Number',
 'End Function',
 "' Tells whether Number stands at Wanted by Seek and at Last by Loc.",
 'Private Function Stands(ByVal Number As Long, ByVal Wanted As Long, ByVal Last As Long) As Boolean',
 '    On Error GoTo Failed',
 '    Stands = Seek(Number) = Wanted And Loc(Number) = Last',
 '    Exit Function',
 'Failed:',
 'End Function')

$binary=$helpers+@(
 "' Every kind of value written to a new file, and where the file stands after each.",
 'Private Function Writing() As Long',
 '    Dim I As Integer',
 '    Dim L As Long',
 '    Dim G As Single',
 '    Dim D As Double',
 '    Dim Y As Byte',
 '    Dim B As Boolean',
 '    Dim S As String',
 '    Open "b1.bin" For Binary As #1',
 '    Writing = 1: If LOF(1) <> 0 Or EOF(1) Then Exit Function',
 '    Writing = 2: If Not Stands(1, 1, 0) Then Exit Function',
 '    I = 4660: Put #1, , I',
 '    Writing = 3: If Not Stands(1, 3, 2) Or LOF(1) <> 2 Or EOF(1) Then Exit Function',
 '    L = 305419896: Put #1, , L',
 '    G = 1.5: Put #1, , G',
 '    D = -2.25: Put #1, , D',
 '    Y = 200: Put #1, , Y',
 '    B = True: Put #1, , B',
 '    B = False: Put #1, , B',
 '    S = "abc": Put #1, , S',
 '    S = "": Put #1, , S',
 '    Writing = 4: If Not Stands(1, 27, 26) Or LOF(1) <> 26 Then Exit Function',
 "    ' A place past the end makes the file longer, and a place inside it changes one byte.",
 '    Put #1, 40, Y',
 '    Writing = 5: If Not Stands(1, 41, 40) Or LOF(1) <> 40 Then Exit Function',
 '    Put #1, 2, Y',
 '    Writing = 6: If Not Stands(1, 3, 2) Or LOF(1) <> 40 Then Exit Function',
 '    Close #1',
 '    Writing = 0',
 'End Function',
 "' The same values read back, a place given, and reading over and past the end.",
 'Private Function Reading() As Long',
 '    Dim I As Integer',
 '    Dim L As Long',
 '    Dim G As Single',
 '    Dim D As Double',
 '    Dim Y As Byte',
 '    Dim B As Boolean',
 '    Dim S As String',
 '    Open "b1.bin" For Binary As #1',
 '    Get #1, , I',
 '    Reading = 1: If I <> -14284 Or Not Stands(1, 3, 2) Then Exit Function',
 '    Get #1, , L: Reading = 2: If L <> 305419896 Then Exit Function',
 '    Get #1, , G: Reading = 3: If G <> 1.5 Then Exit Function',
 '    Get #1, , D: Reading = 4: If D <> -2.25 Then Exit Function',
 '    Get #1, , Y: Reading = 5: If Y <> 200 Then Exit Function',
 '    B = False: Get #1, , B: Reading = 6: If Not B Then Exit Function',
 '    B = True: Get #1, , B: Reading = 7: If B Then Exit Function',
 "    ' Text is read as long as the text in the variable is.",
 '    S = "??": Get #1, , S',
 '    Reading = 8: If S <> "ab" Or Seek(1) <> 26 Then Exit Function',
 '    S = "": Get #1, , S',
 '    Reading = 9: If S <> "" Or Seek(1) <> 26 Then Exit Function',
 '    Get #1, 3, I',
 '    Reading = 10: If I <> 22136 Or Not Stands(1, 5, 4) Then Exit Function',
 '    Seek #1, 1',
 '    Reading = 11: If Not Stands(1, 1, 0) Then Exit Function',
 "    ' Two of the four bytes are there: the rest is zero, and the file stands past them all.",
 '    Seek #1, 39: L = -1: Get #1, , L',
 '    Reading = 12: If L <> 51200 Or Not Stands(1, 43, 42) Then Exit Function',
 '    Reading = 13: If Not EOF(1) Or LOF(1) <> 40 Then Exit Function',
 '    Seek #1, 100: L = -1: Get #1, , L',
 '    Reading = 14: If L <> 0 Or Seek(1) <> 104 Or Not EOF(1) Or LOF(1) <> 40 Then Exit Function',
 "    ' At the last byte and just after it the end has not been passed.",
 '    Seek #1, 40: Reading = 15: If EOF(1) Then Exit Function',
 '    Seek #1, 41: Reading = 16: If EOF(1) Then Exit Function',
 '    Reading = 0',
 'End Function',
 "' Number 1 is open on b1.bin: places that do not exist, and statements a Binary file refuses.",
 'Private Function Refusing() As Long',
 '    Dim S As String',
 '    Refusing = 1: If GetOn(1, 0, True) <> 63 Then Exit Function',
 '    Refusing = 2: If SeekOn(1, 0) <> 63 Then Exit Function',
 '    Refusing = 3: If PutOn(1, 0, True) <> 63 Then Exit Function',
 '    Refusing = 4: If GetOn(1, -1, True) <> 63 Then Exit Function',
 '    Refusing = 5: If SeekOn(1, -5) <> 63 Then Exit Function',
 '    Refusing = 6: If PrintOn(1) <> 54 Then Exit Function',
 '    Refusing = 7: If WriteOn(1) <> 54 Then Exit Function',
 "    ' One file may be open on two numbers for Binary, but not for Output as well.",
 '    Refusing = 8: If OpenOn("b1.bin", 7, 0) <> 0 Then Exit Function',
 '    Close #7',
 '    Refusing = 9: If OpenOn("b1.bin", 7, 3) <> 55 Then Exit Function',
 '    Close #1',
 "    ' A file that is not there is made, also for reading only.",
 '    Refusing = 10: If OpenOn("made.bin", 3, 1) <> 0 Then Exit Function',
 '    Refusing = 11: If GetOn(3, 0, False) <> 0 Then Exit Function',
 '    Refusing = 12: If PutOn(3, 0, False) <> 75 Then Exit Function',
 '    Close #3',
 '    Refusing = 13: If OpenOn("only.bin", 4, 2) <> 0 Then Exit Function',
 '    Refusing = 14: If PutOn(4, 0, False) <> 0 Then Exit Function',
 '    Refusing = 15: If GetOn(4, 1, True) <> 75 Then Exit Function',
 '    Close #4',
 '    Refusing = 16: If GetOn(9, 0, False) <> 52 Then Exit Function',
 '    Refusing = 17: If PutOn(9, 0, False) <> 52 Then Exit Function',
 '    Refusing = 18: If SeekOn(9, 1) <> 52 Then Exit Function',
 '    Refusing = 19: If Stands(9, 1, 0) Then Exit Function',
 '    Refusing = 0',
 'End Function',
 "' Opens Path For Binary on Number: Manner 0 plain, 1 Access Read, 2 Access Write, 3 opens it For",
 "' Output instead. Returns the error number, or zero.",
 'Private Function OpenOn(ByVal Path As String, ByVal Number As Long, ByVal Manner As Long) As Long',
 '    On Error GoTo Failed',
 '    If Manner = 0 Then Open Path For Binary As #Number',
 '    If Manner = 1 Then Open Path For Binary Access Read As #Number',
 '    If Manner = 2 Then Open Path For Binary Access Write As #Number',
 '    If Manner = 3 Then Open Path For Output As #Number',
 '    Exit Function',
 'Failed:',
 '    OpenOn = Err.Number',
 'End Function',
 "' Returns the error number of Print # on Number, or zero.",
 'Private Function PrintOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Print #Number, "x"',
 '    Exit Function',
 'Failed:',
 '    PrintOn = Err.Number',
 'End Function',
 "' Returns the error number of Write # on Number, or zero.",
 'Private Function WriteOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Write #Number, "x"',
 '    Exit Function',
 'Failed:',
 '    WriteOn = Err.Number',
 'End Function',
 "' Numbers below zero and numbers that are not whole come back as they were written.",
 'Private Function Back() As Long',
 '    Dim I As Integer',
 '    Dim L As Long',
 '    Dim G As Single',
 '    Dim D As Double',
 '    Open "back.bin" For Binary Access Read Write As #2',
 '    I = -2: L = -70000: G = 0.1: D = 0.1',
 '    Put #2, 1, I: Put #2, , L: Put #2, , G: Put #2, , D',
 '    I = 0: L = 0: G = 0: D = 0',
 '    Get #2, 1, I: Get #2, , L: Get #2, , G: Get #2, , D',
 '    Back = 1: If I <> -2 Then Exit Function',
 '    Back = 2: If L <> -70000 Then Exit Function',
 '    G = G * 10: Back = 3: If G <> 1 Then Exit Function',
 '    Back = 4: If D <> 0.1 Then Exit Function',
 '    Back = 5: If LOF(2) <> 18 Then Exit Function',
 '    Close #2',
 '    Back = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Writing()',
 '    If Main = 0 Then Main = Reading(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = Refusing(): If Main <> 0 Then Main = Main + 200',
 '    If Main = 0 Then Main = Back(): If Main <> 0 Then Main = Main + 300',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')
$b1='34 C8 78 56 34 12 00 00 C0 3F 00 00 00 00 00 00 02 C0 C8 FF FF 00 00 61 62 63 00 00 00 00 00 00 00 00 00 00 00 00 00 C8'

$random=$helpers+@(
 "' Returns the error number of putting a text of Count letters z in record 1 of number 2, or zero.",
 'Private Function TextOf(ByVal Count As Long) As Long',
 '    Dim S As String',
 '    Dim Index As Long',
 '    On Error GoTo Failed',
 '    Do While Index < Count',
 '        S = S & "z"',
 '        Index = Index + 1',
 '    Loop',
 '    Put #2, 1, S',
 '    Exit Function',
 'Failed:',
 '    TextOf = Err.Number',
 'End Function',
 "' Opens Path For Random on number 7 with a record length and closes it. Returns the error number.",
 'Private Function LengthOf(ByVal Path As String, ByVal Length As Long) As Long',
 '    On Error GoTo Failed',
 '    Open Path For Random As #7 Len = Length',
 '    Close #7',
 '    Exit Function',
 'Failed:',
 '    LengthOf = Err.Number',
 'End Function',
 "' Records of ten bytes: where the file stands is counted in records, and a text has its length",
 "' before it.",
 'Private Function Records() As Long',
 '    Dim L As Long',
 '    Dim I As Integer',
 '    Dim S As String',
 '    Open "b2.bin" For Random As #2 Len = 10',
 '    Records = 1: If LOF(2) <> 0 Or EOF(2) Or Not Stands(2, 1, 0) Then Exit Function',
 '    L = 287454020: Put #2, , L',
 '    Records = 2: If Not Stands(2, 2, 1) Or LOF(2) <> 4 Then Exit Function',
 '    S = "abc": Put #2, 3, S',
 '    Records = 3: If Not Stands(2, 4, 3) Or LOF(2) <> 25 Then Exit Function',
 "    ' A text may be two bytes shorter than a record.",
 '    Records = 4: If TextOf(7) <> 0 Then Exit Function',
 '    Records = 5: If TextOf(8) <> 0 Then Exit Function',
 '    Records = 6: If TextOf(9) <> 59 Then Exit Function',
 '    Records = 7: If TextOf(20) <> 59 Then Exit Function',
 '    I = 7: Put #2, 5, I',
 '    Close #2',
 '    Open "b2.bin" For Random As #2 Len = 10',
 '    S = "": Get #2, 3, S',
 '    Records = 8: If S <> "abc" Or Not Stands(2, 4, 3) Then Exit Function',
 '    L = 0: Get #2, 1, L',
 '    Records = 9: If L <> 2054815752 Or EOF(2) Then Exit Function',
 '    L = -1: Get #2, 9, L',
 '    Records = 10: If L <> 0 Or Not EOF(2) Or Seek(2) <> 10 Or LOF(2) <> 42 Then Exit Function',
 '    Seek #2, 2',
 '    Records = 11: If Not Stands(2, 2, 1) Then Exit Function',
 '    Get #2, , I',
 '    Records = 12: If Not Stands(2, 3, 2) Then Exit Function',
 '    Close #2',
 '    Records = 0',
 'End Function',
 "' The length of a record: 128 when none is given, and which lengths are refused.",
 'Private Function Lengths() As Long',
 '    Dim I As Integer',
 '    Open "b5.bin" For Random As #2',
 '    I = 1: Put #2, 2, I',
 '    Lengths = 1: If LOF(2) <> 130 Then Exit Function',
 '    Close #2',
 '    Open "b5.bin" For Random Access Read Write As #2 Len = 5 + 5',
 '    Close #2',
 '    Lengths = 2: If LengthOf("b6.bin", 0) <> 5 Then Exit Function',
 '    Lengths = 3: If LengthOf("b6.bin", 40000) <> 6 Then Exit Function',
 '    Lengths = 4: If LengthOf("b6.bin", 32767) <> 0 Then Exit Function',
 '    Lengths = 5: If LengthOf("b6.bin", 32768) <> 6 Then Exit Function',
 '    Lengths = 0',
 'End Function',
 "' Seek and Loc of files open for Output and Input.",
 'Private Function Lines() As Long',
 '    Dim S As String',
 '    Dim Index As Long',
 '    Open "b7.txt" For Output As #1',
 '    Do While Index < 300',
 '        Print #1, "a";',
 '        Index = Index + 1',
 '    Loop',
 '    Lines = 1: If Not Stands(1, 301, 2) Then Exit Function',
 '    Close #1',
 '    Open "b7.txt" For Input As #1',
 '    Lines = 2: If Not Stands(1, 1, 1) Then Exit Function',
 '    Seek #1, 6',
 '    Lines = 3: If Not Stands(1, 6, 1) Then Exit Function',
 '    Seek #1, 200',
 '    Lines = 4: If Not Stands(1, 200, 2) Then Exit Function',
 '    Line Input #1, S',
 '    Lines = 5: If Text.Length(S) <> 101 Or Not Stands(1, 301, 3) Then Exit Function',
 '    Close #1',
 '    Lines = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Records()',
 '    If Main = 0 Then Main = Lengths(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = Lines(): If Main <> 0 Then Main = Main + 200',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')
$b2='08 00 7A 7A 7A 7A 7A 7A 7A 7A 00 00 00 00 00 00 00 00 00 00 03 00 61 62 63 00 00 00 00 00 00 00 00 00 00 00 00 00 00 00 07 00'

$accepted=[ordered]@{'binary'=$binary;'random'=$random}
foreach($name in $accepted.Keys){
 foreach($level in @('0','2')){
  $manifest=New-Project ($name+'-o'+$level) $accepted[$name] $level
  $folder=Split-Path $manifest
  $output=Join-Path $folder 'Probe.exe'
  $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
  Require ($result.Exit -eq 0) ($name+' O'+$level+' did not build: '+$result.Error)
  $result=Run $output @() $folder
  Require ($result.Exit -eq 42) ($name+' O'+$level+' returned '+$result.Exit+', expected 42.')
  if($name -ceq 'binary'){
   $got=Hex (Join-Path $folder 'b1.bin')
   Require ($got -ceq $b1) ('binary O'+$level+': b1.bin holds '+$got)
   Require (Test-Path -LiteralPath (Join-Path $folder 'made.bin')) ('binary O'+$level+': made.bin was not made.')
  }else{
   $got=Hex (Join-Path $folder 'b2.bin')
   Require ($got -ceq $b2) ('random O'+$level+': b2.bin holds '+$got)
  }
 }
}

# Each rejected program must stop the build with the expected reason and location and leave no output.
$rejected=@(
 @{Name='random-read-only';Reason='8/3/55';Location='Program.bas:3:37';Lines=@('Public Function Main() As Long','    Open "x" For Random Access Read As #1','End Function')},
 @{Name='access-without-a-word';Reason='8/3/55';Location='Program.bas:3:32';Lines=@('Public Function Main() As Long','    Open "x" For Binary Access As #1','End Function')},
 @{Name='binary-with-a-length';Reason='8/2/3';Location='Program.bas:3:31';Lines=@('Public Function Main() As Long','    Open "x" For Binary As #1 Len = 5','End Function')},
 @{Name='get-without-comma';Reason='8/2/1';Location='Program.bas:3:11';Lines=@('Public Function Main() As Long','    Get #1','End Function')},
 @{Name='get-without-variable';Reason='8/2/1';Location='Program.bas:3:14';Lines=@('Public Function Main() As Long','    Get #1, 2','End Function')},
 @{Name='get-into-a-value';Reason='8/3/4';Location='Program.bas:3:15';Lines=@('Public Function Main() As Long','    Get #1, , 5','End Function')},
 @{Name='put-without-value';Reason='8/2/1';Location='Program.bas:3:14';Lines=@('Public Function Main() As Long','    Put #1, 2','End Function')},
 @{Name='seek-without-place';Reason='8/2/1';Location='Program.bas:3:12';Lines=@('Public Function Main() As Long','    Seek #1','End Function')},
 @{Name='get-outside-a-procedure';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('Get #1, , X','Public Function Main() As Long','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines '0'
 $folder=Split-Path $manifest
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: Binary and Random files hold the bytes Visual Basic 6 writes; Get and Put by kind of value, at a place and after one another; Seek and Loc; reading over the end; record lengths; refused places, modes and forms; evidence: $evidence"
