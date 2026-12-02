# Checks Write # and Input #: the bytes Write # writes, and how Input # divides a file into fields
# for text, numbers and Booleans. The expected values are the ones Visual Basic 6 gave in a probe.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube numbered files fields '+[guid]::NewGuid())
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

# Turns the way the expected bytes are written here into the bytes: _ is a space and | is a carriage
# return and a line feed.
function Expected([string]$Shown){$Shown.Replace('_',' ').Replace('|',"`r`n")}
function Shown([string]$Text){$Text.Replace(' ','_').Replace("`r`n",'|')}

# What Write # writes.
$write=@(
 "' Values of each kind, and what separates them.",
 'Private Sub Values()',
 '    Dim L As Long',
 '    Dim I As Integer',
 '    Dim Y As Byte',
 '    Dim D As Double',
 '    Dim G As Single',
 '    Dim B As Boolean',
 '    Dim S As String',
 '    Dim V As Variant',
 '    L = -5: I = 7: Y = 200: D = 2.5: G = 0.25: B = True: S = "x"',
 '    Write #1, "abc"',
 '    Write #1, L',
 '    Write #1, I; D; G; Y',
 '    Write #1, B, False',
 '    Write #1, S, L, S',
 '    Write #1,',
 '    Write #1, S;',
 '    Write #1, S',
 '    Write #1, S,',
 '    Write #1, S',
 '    Write #1, , S',
 '    Write #1, S; ; S',
 '    Write #1, V; S',
 '    Write #1, "a""b", "c,d", " e "',
 '    Write #1, ""',
 '    Write #1, 0, -0.5, 1 = 2',
 'End Sub',
 "' Spc and Tab in a list, values with nothing between them, and Write # after Print # in one line.",
 'Private Sub Places()',
 '    Dim S As String',
 '    S = "x"',
 '    Write #1, S; Spc(2); S',
 '    Write #1, S; Tab(9); S',
 '    Write #1, S S',
 '    Print #1, "p";',
 '    Write #1, S',
 '    Write #1, S;',
 '    Print #1, "q"',
 'End Sub',
 'Public Function Main() As Long',
 '    Open "written.txt" For Output As #1',
 '    Values',
 '    Places',
 '    Close #1',
 '    Main = 42',
 'End Function')
$written='"abc"|-5|7,2.5,.25,200|#TRUE#,#FALSE#|"x",-5,"x"||"x","x"|"x","x"|,"x"|"x","x"|,"x"|"a""b","c,d","_e_"|""|0,-.5,#FALSE#|'+
 '"x",__"x"|"x",____"x"|"x","x"|p"x"|"x",q|'

# The files Input # reads. Each program runs in its own folder, so they are written there.
$ascii=[Text.Encoding]::ASCII
$data=[ordered]@{
 'w2.txt'=$ascii.GetBytes("abc,def`r`n`"q,r`",  s t  ,u`r`n12, 34 ,-5,  6 7`r`nlast")
 'w3.txt'=$ascii.GetBytes("1.5,2,5,#TRUE#,#FALSE#,True,0,7,x`r`n 12abc,&H10,1e2,`"34`",,`r`n99999999999,3.5,-2.5,4.5")
 'w4.txt'=[byte[]]($ascii.GetBytes("`"a`"`"b`",`"c`r`nd`",e`nf`rg,  `"h`"  ,i`r`n`r`nj")+@(26)+$ascii.GetBytes('k'))
 'w5.txt'=$ascii.GetBytes("a,b`r`n")
 'w6.txt'=$ascii.GetBytes('a,')
 'w7.txt'=$ascii.GetBytes("  `r`nx`ty z`r`n 5`t6 7")
 'w8.txt'=$ascii.GetBytes("#NULL#,#2001-02-03#,`"x`"y,z")
 'empty.txt'=[byte[]]@()
}

$helpers=@(
 "' Reads one field of text from Number. Gives ! and the error number when that fails.",
 'Private Function TextOf(ByVal Number As Long) As String',
 '    Dim S As String',
 '    On Error GoTo Failed',
 '    Input #Number, S',
 '    TextOf = S',
 '    Exit Function',
 'Failed:',
 '    TextOf = "!" & Err.Number',
 'End Function',
 "' Reads one whole number from Number. Gives -1000 less the error number when that fails, and -2000",
 "' less the error number when the variable was changed all the same.",
 'Private Function LongOf(ByVal Number As Long) As Long',
 '    Dim L As Long',
 '    On Error GoTo Failed',
 '    L = -99',
 '    Input #Number, L',
 '    LongOf = L',
 '    Exit Function',
 'Failed:',
 '    LongOf = -1000 - Err.Number',
 '    If L <> -99 Then LongOf = -2000 - Err.Number',
 'End Function',
 "' Reads one number from Number and tells whether it is Wanted.",
 'Private Function DoubleIs(ByVal Number As Long, ByVal Wanted As Double) As Boolean',
 '    Dim D As Double',
 '    On Error GoTo Failed',
 '    D = -99',
 '    Input #Number, D',
 '    DoubleIs = D = Wanted',
 '    Exit Function',
 'Failed:',
 'End Function',
 "' Reads one Boolean from Number: 1 for True, 0 for False, and the error number below zero.",
 'Private Function TruthOf(ByVal Number As Long) As Long',
 '    Dim B As Boolean',
 '    On Error GoTo Failed',
 '    Input #Number, B',
 '    If B Then TruthOf = 1',
 '    Exit Function',
 'Failed:',
 '    TruthOf = -Err.Number',
 'End Function',
 "' Builds a text from up to five bytes; a zero ends it.",
 'Private Function Made(ByVal A As Long, ByVal B As Long, ByVal C As Long, ByVal D As Long, ByVal E As Long) As String',
 '    Dim Bytes(0 To 4) As Byte',
 '    Dim Count As Long',
 '    Bytes(0) = A: Count = 1',
 '    If B <> 0 Then Bytes(1) = B: Count = 2',
 '    If C <> 0 Then Bytes(2) = C: Count = 3',
 '    If D <> 0 Then Bytes(3) = D: Count = 4',
 '    If E <> 0 Then Bytes(4) = E: Count = 5',
 '    Made = Text.FromUtf8(Bytes, 0, Count)',
 'End Function')
$texts=$helpers+@(
 "' Fields of text: a comma or a line end divides them, spaces around them are not part of them, and",
 "' quotation marks hold a comma.",
 'Private Function Plain() As Long',
 '    Open "w2.txt" For Input As #3',
 '    Plain = 1: If TextOf(3) <> "abc" Then Exit Function',
 '    Plain = 2: If TextOf(3) <> "def" Then Exit Function',
 '    Plain = 3: If TextOf(3) <> "q,r" Then Exit Function',
 '    Plain = 4: If TextOf(3) <> "s t" Then Exit Function',
 '    Plain = 5: If TextOf(3) <> "u" Then Exit Function',
 '    Plain = 6: If TextOf(3) <> "12" Then Exit Function',
 '    Plain = 7: If TextOf(3) <> "34" Then Exit Function',
 '    Plain = 8: If TextOf(3) <> "-5" Then Exit Function',
 '    Plain = 9: If TextOf(3) <> "6 7" Then Exit Function',
 '    Plain = 10: If EOF(3) Then Exit Function',
 '    Plain = 11: If TextOf(3) <> "last" Then Exit Function',
 '    Plain = 12: If TextOf(3) <> "!62" Then Exit Function',
 '    Plain = 13: If Not EOF(3) Then Exit Function',
 '    Plain = 14: If TextOf(3) <> "!62" Then Exit Function',
 '    Close #3',
 '    Plain = 0',
 'End Function',
 "' Quotation marks: two texts with nothing between them, a line end inside, a line feed alone, a",
 "' carriage return alone, an empty line, and Ctrl-Z as the end of the file.",
 'Private Function Marks() As Long',
 '    Open "w4.txt" For Input As #3',
 '    Marks = 1: If TextOf(3) <> "a" Then Exit Function',
 '    Marks = 2: If TextOf(3) <> "b" Then Exit Function',
 '    Marks = 3: If TextOf(3) <> Made(99, 13, 10, 100, 0) Then Exit Function',
 '    Marks = 4: If TextOf(3) <> Made(101, 10, 102, 0, 0) Then Exit Function',
 '    Marks = 5: If TextOf(3) <> "g" Then Exit Function',
 '    Marks = 6: If TextOf(3) <> "h" Then Exit Function',
 '    Marks = 7: If TextOf(3) <> "i" Then Exit Function',
 '    Marks = 8: If TextOf(3) <> "" Then Exit Function',
 '    Marks = 9: If TextOf(3) <> "j" Then Exit Function',
 '    Marks = 10: If Not EOF(3) Then Exit Function',
 '    Marks = 11: If TextOf(3) <> "!62" Then Exit Function',
 '    Close #3',
 '    Open "w8.txt" For Input As #3',
 '    Marks = 12: If TextOf(3) <> "#NULL#" Then Exit Function',
 '    Marks = 13: If TextOf(3) <> "#2001-02-03#" Then Exit Function',
 '    Marks = 14: If TextOf(3) <> "x" Then Exit Function',
 '    Marks = 15: If TextOf(3) <> "y" Then Exit Function',
 '    Marks = 16: If TextOf(3) <> "z" Then Exit Function',
 '    Close #3',
 '    Marks = 0',
 'End Function',
 "' Where a file ends: after a line end, after a comma, and with nothing in it. A line of spaces is",
 "' an empty text, and a tab is part of a text.",
 'Private Function Ends() As Long',
 '    Open "w5.txt" For Input As #3',
 '    Ends = 1: If TextOf(3) <> "a" Then Exit Function',
 '    Ends = 2: If TextOf(3) <> "b" Then Exit Function',
 '    Ends = 3: If Not EOF(3) Then Exit Function',
 '    Ends = 4: If TextOf(3) <> "!62" Then Exit Function',
 '    Close #3',
 '    Open "w6.txt" For Input As #3',
 '    Ends = 5: If TextOf(3) <> "a" Then Exit Function',
 '    Ends = 6: If Not EOF(3) Then Exit Function',
 '    Ends = 7: If TextOf(3) <> "!62" Then Exit Function',
 '    Close #3',
 '    Open "empty.txt" For Input As #3',
 '    Ends = 8: If TextOf(3) <> "!62" Then Exit Function',
 '    Ends = 9: If LongOf(3) <> -1062 Then Exit Function',
 '    Close #3',
 '    Open "w7.txt" For Input As #3',
 '    Ends = 10: If TextOf(3) <> "" Then Exit Function',
 '    Ends = 11: If TextOf(3) <> Made(120, 9, 121, 32, 122) Then Exit Function',
 '    Ends = 12: If TextOf(3) <> Made(53, 9, 54, 32, 55) Then Exit Function',
 '    Ends = 13: If TextOf(3) <> "!62" Then Exit Function',
 '    Close #3',
 '    Ends = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Plain()',
 '    If Main = 0 Then Main = Marks(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = Ends(): If Main <> 0 Then Main = Main + 200',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')
$numbers=$helpers+@(
 "' Fields of numbers: a comma, a space, a tab or a line end divides them, and a field that is no",
 "' number is zero.",
 'Private Function Whole() As Long',
 '    Dim Index As Long',
 '    Open "w2.txt" For Input As #3',
 '    Do While Index < 7',
 '        Whole = 1 + Index: If LongOf(3) <> 0 Then Exit Function',
 '        Index = Index + 1',
 '    Loop',
 '    Whole = 8: If LongOf(3) <> 12 Then Exit Function',
 '    Whole = 9: If LongOf(3) <> 34 Then Exit Function',
 '    Whole = 10: If LongOf(3) <> -5 Then Exit Function',
 '    Whole = 11: If LongOf(3) <> 6 Then Exit Function',
 '    Whole = 12: If EOF(3) Then Exit Function',
 '    Whole = 13: If LongOf(3) <> 7 Then Exit Function',
 '    Close #3',
 '    Open "w7.txt" For Input As #3',
 '    Whole = 14: If LongOf(3) <> 0 Then Exit Function',
 '    Whole = 15: If LongOf(3) <> 0 Then Exit Function',
 '    Whole = 16: If LongOf(3) <> 0 Then Exit Function',
 '    Whole = 17: If LongOf(3) <> 0 Then Exit Function',
 '    Whole = 18: If LongOf(3) <> 5 Then Exit Function',
 '    Whole = 19: If LongOf(3) <> 6 Then Exit Function',
 '    Close #3',
 '    Whole = 0',
 'End Function',
 "' Numbers that are not whole, and what is not a number.",
 'Private Function Parts() As Long',
 '    Open "w3.txt" For Input As #3',
 '    Parts = 1: If Not DoubleIs(3, 1.5) Then Exit Function',
 '    Parts = 2: If Not DoubleIs(3, 2) Then Exit Function',
 '    Parts = 3: If Not DoubleIs(3, 5) Then Exit Function',
 '    Parts = 4: If Not DoubleIs(3, 0) Then Exit Function',
 '    Parts = 5: If Not DoubleIs(3, 0) Then Exit Function',
 '    Parts = 6: If Not DoubleIs(3, 0) Then Exit Function',
 '    Parts = 7: If Not DoubleIs(3, 0) Then Exit Function',
 '    Parts = 8: If Not DoubleIs(3, 7) Then Exit Function',
 '    Parts = 9: If Not DoubleIs(3, 0) Then Exit Function',
 '    Close #3',
 '    Parts = 0',
 'End Function',
 "' A Boolean: #TRUE# and #FALSE#, a number is error 6, and any other word is False.",
 'Private Function Truths() As Long',
 '    Open "w3.txt" For Input As #3',
 '    Truths = 1: If TruthOf(3) <> -6 Then Exit Function',
 '    Truths = 2: If TruthOf(3) <> -6 Then Exit Function',
 '    Truths = 3: If TruthOf(3) <> -6 Then Exit Function',
 '    Truths = 4: If TruthOf(3) <> 1 Then Exit Function',
 '    Truths = 5: If TruthOf(3) <> 0 Then Exit Function',
 '    Truths = 6: If TruthOf(3) <> 0 Then Exit Function',
 '    Truths = 7: If TruthOf(3) <> -6 Then Exit Function',
 '    Truths = 8: If TruthOf(3) <> -6 Then Exit Function',
 '    Truths = 9: If TruthOf(3) <> 0 Then Exit Function',
 '    Close #3',
 '    Truths = 0',
 'End Function',
 "' One file read into variables of several kinds: what a number starts with, hexadecimal, an",
 "' exponent, an empty field, a number too large for the variable, and rounding to the even number.",
 'Private Function Mixed() As Long',
 '    Open "w3.txt" For Input As #3',
 '    Mixed = 1: If Not DoubleIs(3, 1.5) Then Exit Function',
 '    Mixed = 2: If Not DoubleIs(3, 2) Then Exit Function',
 '    Mixed = 3: If LongOf(3) <> 5 Then Exit Function',
 '    Mixed = 4: If TruthOf(3) <> 1 Then Exit Function',
 '    Mixed = 5: If TruthOf(3) <> 0 Then Exit Function',
 '    Mixed = 6: If TruthOf(3) <> 0 Then Exit Function',
 '    Mixed = 7: If TruthOf(3) <> -6 Then Exit Function',
 '    Mixed = 8: If LongOf(3) <> 7 Then Exit Function',
 '    Mixed = 9: If LongOf(3) <> 0 Then Exit Function',
 '    Mixed = 10: If LongOf(3) <> 12 Then Exit Function',
 '    Mixed = 11: If LongOf(3) <> 16 Then Exit Function',
 '    Mixed = 12: If LongOf(3) <> 100 Then Exit Function',
 '    Mixed = 13: If LongOf(3) <> 0 Then Exit Function',
 '    Mixed = 14: If TextOf(3) <> "" Then Exit Function',
 '    Mixed = 15: If LongOf(3) <> 0 Then Exit Function',
 "    ' The field that does not fit is passed all the same, and the variable is left as it was.",
 '    Mixed = 16: If LongOf(3) <> -1006 Then Exit Function',
 '    Mixed = 17: If LongOf(3) <> 4 Then Exit Function',
 '    Mixed = 18: If LongOf(3) <> -2 Then Exit Function',
 '    Mixed = 19: If LongOf(3) <> 4 Then Exit Function',
 '    Close #3',
 '    Mixed = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Whole()',
 '    If Main = 0 Then Main = Parts(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = Truths(): If Main <> 0 Then Main = Main + 200',
 '    If Main = 0 Then Main = Mixed(): If Main <> 0 Then Main = Main + 300',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')
$uses=$helpers+@(
 "' Returns the error number of Write # on Number, or zero.",
 'Private Function WriteOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Write #Number, "x"',
 '    Exit Function',
 'Failed:',
 '    WriteOn = Err.Number',
 'End Function',
 "' Several variables in one statement, an element of an array, and a number used against its mode.",
 'Private Function Several() As Long',
 '    Dim A As String',
 '    Dim C As String',
 '    Dim L As Long',
 '    Dim Many(0 To 2) As Long',
 '    Dim I As Integer',
 '    Dim Y As Byte',
 '    Dim G As Single',
 '    Open "w2.txt" For Input As #6',
 '    Input #6, A, L, C',
 '    Several = 1: If A <> "abc" Then Exit Function',
 '    Several = 2: If L <> 0 Then Exit Function',
 '    Several = 3: If C <> "q,r" Then Exit Function',
 '    Input #6, A, A, Many(1), Many(2), I, Y',
 '    Several = 4: If Many(1) <> 12 Or Many(2) <> 34 Or Many(0) <> 0 Then Exit Function',
 '    Several = 5: If I <> -5 Or Y <> 6 Then Exit Function',
 '    Several = 6: If WriteOn(6) <> 54 Then Exit Function',
 '    Close #6',
 '    Open "out.txt" For Output As #5',
 '    Several = 7: If TextOf(5) <> "!54" Then Exit Function',
 '    Several = 8: If LongOf(5) <> -1054 Then Exit Function',
 '    Close #5',
 '    Several = 9: If WriteOn(9) <> 52 Then Exit Function',
 '    Several = 10: If TextOf(9) <> "!52" Then Exit Function',
 '    Several = 11: If LongOf(0) <> -1052 Then Exit Function',
 '    Several = 0',
 'End Function',
 "' What Write # writes, Input # reads back as it was.",
 'Private Function Back() As Long',
 '    Dim S As String',
 '    Dim T As String',
 '    Dim L As Long',
 '    Dim D As Double',
 '    Dim B As Boolean',
 '    Dim F As Boolean',
 '    Open "back.txt" For Output As #1',
 '    Write #1, "a, b", -12, 0.125, True, False, ""',
 '    Write #1, " kept "',
 '    Close #1',
 '    B = False: F = True: L = 1: D = 1: S = "s"',
 '    Open "back.txt" For Input As #1',
 '    Input #1, S, L, D, B, F, T',
 '    Back = 1: If S <> "a, b" Then Exit Function',
 '    Back = 2: If L <> -12 Then Exit Function',
 '    Back = 3: If D <> 0.125 Then Exit Function',
 '    Back = 4: If Not B Then Exit Function',
 '    Back = 5: If F Then Exit Function',
 '    Back = 6: If T <> "" Then Exit Function',
 '    Input #1, S',
 '    Back = 7: If S <> " kept " Then Exit Function',
 '    Back = 8: If Not EOF(1) Then Exit Function',
 '    Close #1',
 '    Back = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Several()',
 '    If Main = 0 Then Main = Back(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')

$accepted=[ordered]@{'write'=$write;'texts'=$texts;'numbers'=$numbers;'uses'=$uses}
foreach($name in $accepted.Keys){
 foreach($level in @('0','2')){
  $manifest=New-Project ($name+'-o'+$level) $accepted[$name] $level
  $folder=Split-Path $manifest
  foreach($file in $data.Keys){[IO.File]::WriteAllBytes((Join-Path $folder $file),$data[$file])}
  $output=Join-Path $folder 'Probe.exe'
  $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
  Require ($result.Exit -eq 0) ($name+' O'+$level+' did not build: '+$result.Error)
  $result=Run $output @() $folder
  Require ($result.Exit -eq 42) ($name+' O'+$level+' returned '+$result.Exit+', expected 42.')
  if($name -ceq 'write'){
   $got=[IO.File]::ReadAllText((Join-Path $folder 'written.txt'),$utf8)
   if($got -cne (Expected $written)){
    $have=(Shown $got).Split('|');$want=$written.Split('|')
    for($index=0;$index -lt [Math]::Max($have.Count,$want.Count);$index++){if($index -ge $have.Count -or $index -ge $want.Count -or $have[$index] -cne $want[$index]){break}}
    Require $false ('write O'+$level+': line '+($index+1)+' differs. Expected ['+$(if($index -lt $want.Count){$want[$index]})+'], got ['+$(if($index -lt $have.Count){$have[$index]})+'].')
   }
   Require $true 'written bytes'
  }
  if($name -ceq 'uses'){
   $got=[IO.File]::ReadAllText((Join-Path $folder 'back.txt'),$utf8)
   Require ($got -ceq (Expected '"a,_b",-12,.125,#TRUE#,#FALSE#,""|"_kept_"|')) ('uses O'+$level+': back.txt holds ['+(Shown $got)+'].')
  }
 }
}

# Each rejected program must stop the build with the expected reason and location and leave no output.
$rejected=@(
 @{Name='write-without-comma';Reason='8/2/1';Location='Program.bas:3:13';Lines=@('Public Function Main() As Long','    Write #1','End Function')},
 @{Name='write-without-sign';Reason='8/2/1';Location='Program.bas:3:11';Lines=@('Public Function Main() As Long','    Write 1, "x"','End Function')},
 @{Name='input-without-sign';Reason='8/2/1';Location='Program.bas:4:11';Lines=@('Public Function Main() As Long','    Dim S As String','    Input 1, S','End Function')},
 @{Name='input-without-variable';Reason='8/2/1';Location='Program.bas:3:13';Lines=@('Public Function Main() As Long','    Input #1','End Function')},
 @{Name='input-into-a-value';Reason='8/3/4';Location='Program.bas:3:15';Lines=@('Public Function Main() As Long','    Input #1, "x"','End Function')},
 @{Name='input-into-an-array';Reason='0/10/12';Location='Program.bas:4:15';Lines=@('Public Function Main() As Long','    Dim A(0 To 1) As Long','    Input #1, A','End Function')},
 @{Name='input-comma-without-variable';Reason='8/2/4';Location='Program.bas:4:17';Lines=@('Public Function Main() As Long','    Dim S As String','    Input #1, S,','End Function')},
 @{Name='input-outside-a-procedure';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('Input #1, S','Public Function Main() As Long','End Function')}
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
Write-Output "PASS $script:assertions assertions: Write # writes the bytes Visual Basic 6 writes; Input # divides a file into fields of text, numbers and Booleans as VB6 does; where a file ends; what was written is read back; a number used against its mode; refused forms are located; evidence: $evidence"
