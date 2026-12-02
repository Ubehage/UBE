# Checks writing files by number: Open ... For Output and For Append, and Print # with its
# semicolons, commas, Spc and Tab. The programs write files and the bytes are compared with the bytes
# Visual Basic 6 wrote in a probe; the errors a program gets while it runs are the ones VB6 gave.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube numbered files writing '+[guid]::NewGuid())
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

# Turns the way the expected bytes are written here into the bytes: _ is a space, | is a carriage
# return and a line feed, { is a carriage return alone and } is a line feed alone.
function Expected([string]$Shown){$Shown.Replace('_',' ').Replace('|',"`r`n").Replace('{',"`r").Replace('}',"`n")}
function Shown([string]$Text){$Text.Replace(' ','_').Replace("`r`n",'|').Replace("`r",'{').Replace("`n",'}')}

# What Print # writes. Each program part is a procedure of a few statements, because a large
# procedure cannot be built unoptimized.
$print=@(
 "' Builds ab, one or two bytes, cd.",
 'Private Function Joined(ByVal First As Long, ByVal Second As Long) As String',
 '    Dim Bytes(0 To 5) As Byte',
 '    Dim Count As Long',
 '    Bytes(0) = 97: Bytes(1) = 98: Bytes(2) = First: Count = 3',
 '    If Second <> 0 Then Bytes(3) = Second: Count = 4',
 '    Bytes(Count) = 99: Bytes(Count + 1) = 100',
 '    Joined = Text.FromUtf8(Bytes, 0, Count + 2)',
 'End Function',
 "' Returns the smaller of two numbers.",
 'Private Function Least(ByVal First As Long, ByVal Second As Long) As Long',
 '    Least = First',
 '    If Second < First Then Least = Second',
 'End Function',
 "' Values of each kind, alone and after one another.",
 'Private Sub Values()',
 '    Dim L As Long',
 '    Dim I As Integer',
 '    Dim Y As Byte',
 '    Dim B As Boolean',
 '    Dim S As String',
 '    Dim V As Variant',
 '    L = -5: I = 7: Y = 200: B = True: S = "x"',
 '    Print #1, "abc"',
 '    Print #1, L',
 '    Print #1, I',
 '    Print #1, L; I; Y',
 '    Print #1, B',
 '    Print #1, S; S',
 '    Print #1, S; L; S',
 '    Print #1, 1; 2; 3',
 '    Print #1, 0',
 '    Print #1, 1 = 1',
 '    Print #1, ""',
 '    Print #1, S; " "; S',
 '    Print #1, S; ; S',
 '    Print #1, S S',
 '    Print #1, S L',
 '    Print #1, V; "!"',
 'End Sub',
 "' Commas go to the next zone of 14 columns, also from one statement to the next.",
 'Private Sub Zones()',
 '    Dim L As Long',
 '    Dim I As Integer',
 '    Dim S As String',
 '    L = -5: I = 7: S = "x"',
 '    Print #1, S, S',
 '    Print #1, L, I',
 '    Print #1,',
 '    Print #1, S;',
 '    Print #1, S',
 '    Print #1, S,',
 '    Print #1, S',
 '    Print #1, "12345678901234"; S, S',
 '    Print #1, "1234567890123", S',
 '    Print #1, "12345678901234", S',
 '    Print #1, , S',
 '    Print #1, S & S, 1 + 2',
 '    Print #1, 1, 2',
 '    Print #1, -1, -2',
 '    Print #1, "a",',
 '    Print #1, "b";',
 '    Print #1, , "c"',
 '    Print #1, "a"; : Print #1, "b"',
 'End Sub',
 "' Spc and Tab, and where a line break inside a text leaves the column.",
 'Private Sub Columns()',
 '    Dim S As String',
 '    Dim N As Long',
 '    S = "x": N = 1',
 '    Print #1, Spc(3); S',
 '    Print #1, S; Tab(5); S',
 '    Print #1, "abcdefgh"; Tab(5); S',
 '    Print #1, Tab(3); S',
 '    Print #1, Tab; S',
 '    Print #1, "a"; Spc(2)',
 '    Print #1, "b"',
 '    Print #1, "a"; Tab(5)',
 '    Print #1, "b"',
 '    Print #1, Joined(13, 10), S',
 '    Print #1, Joined(10, 0), S',
 '    Print #1, Joined(13, 0); Tab(4); S',
 '    Print #1, "abc"; Tab(4); S',
 '    Print #1, "abc"; Tab(3); S',
 '    Print #1, "a"; Tab; "b"; Tab; Tab; "c"',
 '    Print #1, "a"; Spc(-1); "b"',
 '    Print #1, "a"; Tab(0); "b"',
 '    Print #1, "a"; Tab(-3); "b"',
 '    Print #1, "a"; Spc(0); "b"',
 "    ' The number may be any expression, also one with a comma inside parentheses.",
 '    Print #(N), "p"',
 '    Print #Least(1, 4), "q"; Least(7, 2)',
 '    Print #1, ;',
 '    Print #1, "z"',
 'End Sub',
 'Public Function Main() As Long',
 '    Open "print.txt" For Output As #1',
 '    Values',
 '    Zones',
 '    Columns',
 '    Close #1',
 '    Main = 42',
 'End Function')
$printed='abc|-5_|_7_|-5__7__200_|True|xx|x-5_x|_1__2__3_|_0_|True||x_x|xx|xx|x-5_|!|'+
 'x_____________x|-5_____________7_||xx|x_____________x|12345678901234x_____________x|1234567890123_x|12345678901234______________x|______________x|xx_____________3_|_1_____________2_|-1____________-2_|a_____________b_____________c|ab|'+
 '___x|x___x|abcdefgh|____x|__x|______________x|a__|b|a___|b|ab|cd____________x|ab}cd__________x|ab{cd_x|abcx|abc|__x|a_____________b___________________________c|ab|a|b|a|b|ab|p|q_2_|z|'

# What the modes do to a file, and the errors of a number used against its mode.
$helpers=@(
 "' Opens Path on Number for reading (Purpose 0), Output (1) or Append (2). Returns the error number, or zero.",
 'Private Function OpenOn(ByVal Path As String, ByVal Number As Long, ByVal Purpose As Long) As Long',
 '    On Error GoTo Failed',
 '    If Purpose = 0 Then Open Path For Input As #Number',
 '    If Purpose = 1 Then Open Path For Output As #Number',
 '    If Purpose = 2 Then Open Path For Append As #Number',
 '    Exit Function',
 'Failed:',
 '    OpenOn = Err.Number',
 'End Function',
 "' Prints x and a line end to Number. Returns the error number, or zero.",
 'Private Function PrintOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Print #Number, "x"',
 '    Exit Function',
 'Failed:',
 '    PrintOn = Err.Number',
 'End Function',
 "' Prints nothing to Number. Returns the error number, or zero.",
 'Private Function PrintNothingOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Print #Number, ;',
 '    Exit Function',
 'Failed:',
 '    PrintNothingOn = Err.Number',
 'End Function',
 "' Reads a line from Number and throws it away. Returns the error number, or zero.",
 'Private Function ReadOn(ByVal Number As Long) As Long',
 '    Dim Value As String',
 '    On Error GoTo Failed',
 '    Line Input #Number, Value',
 '    Exit Function',
 'Failed:',
 '    ReadOn = Err.Number',
 'End Function')
$modes=$helpers+@(
 "' Output empties a file, Append writes after what it holds, and both make a file that is not there.",
 'Private Function Filling() As Long',
 '    Open "replaced.txt" For Output As #1: Print #1, "one": Close #1',
 '    Open "replaced.txt" For Output As #1: Print #1, "2": Close #1',
 '    Open "replaced.txt" For Append As #1: Print #1, "three";: Close #1',
 '    Open "replaced.txt" For Append As #5',
 '    Filling = 1: If LOF(5) <> 8 Then Exit Function',
 '    Filling = 2: If Not EOF(5) Then Exit Function',
 '    Print #5, "four"',
 '    Filling = 3: If LOF(5) <> 14 Then Exit Function',
 '    Close #5',
 '    Open "appended.txt" For Append As #1',
 '    Filling = 4: If LOF(1) <> 0 Then Exit Function',
 '    Print #1, "new": Close #1',
 '    Open "empty.txt" For Output As #1: Close #1',
 "    ' The column starts again when a number is opened again.",
 '    Open "column.txt" For Output As #1: Print #1, "abc";: Close #1',
 '    Open "column.txt" For Append As #1: Print #1, , "d": Close #1',
 '    Filling = 0',
 'End Function',
 "' One file cannot be open twice when one of the two writes.",
 'Private Function Sharing() As Long',
 '    Open "shared.txt" For Output As #5',
 '    Sharing = 1: If OpenOn("shared.txt", 7, 1) <> 55 Then Exit Function',
 '    Sharing = 2: If OpenOn("shared.txt", 7, 2) <> 55 Then Exit Function',
 '    Sharing = 3: If OpenOn("shared.txt", 7, 0) <> 55 Then Exit Function',
 '    Sharing = 4: If ReadOn(5) <> 54 Then Exit Function',
 '    Sharing = 5: If Not EOF(5) Then Exit Function',
 '    Print #5, "abcd";',
 '    Sharing = 6: If LOF(5) <> 4 Then Exit Function',
 '    Close #5',
 '    Open "shared.txt" For Input As #6',
 '    Sharing = 7: If PrintOn(6) <> 54 Then Exit Function',
 '    Sharing = 8: If PrintNothingOn(6) <> 54 Then Exit Function',
 '    Sharing = 9: If OpenOn("shared.txt", 7, 1) <> 55 Then Exit Function',
 '    Sharing = 10: If OpenOn("shared.txt", 7, 2) <> 55 Then Exit Function',
 "    ' The refused Output did not empty the file.",
 '    Sharing = 11: If LOF(6) <> 4 Then Exit Function',
 '    Close #6',
 '    Sharing = 0',
 'End Function',
 "' Numbers that are not open, and paths that cannot be written.",
 'Private Function Refusing() As Long',
 '    Refusing = 1: If PrintOn(9) <> 52 Then Exit Function',
 '    Refusing = 2: If PrintOn(0) <> 52 Then Exit Function',
 '    Refusing = 3: If PrintOn(600) <> 52 Then Exit Function',
 '    Refusing = 4: If PrintNothingOn(9) <> 52 Then Exit Function',
 '    Refusing = 5: If OpenOn("nofolder\a.txt", 1, 1) <> 76 Then Exit Function',
 '    Refusing = 6: If OpenOn("nofolder\a.txt", 1, 2) <> 76 Then Exit Function',
 '    Refusing = 7: If OpenOn("adir", 1, 1) <> 75 Then Exit Function',
 '    Refusing = 8: If OpenOn("adir", 1, 2) <> 75 Then Exit Function',
 '    Refusing = 9: If OpenOn("", 1, 1) <> 75 Then Exit Function',
 '    Refusing = 10: If OpenOn("", 1, 2) <> 75 Then Exit Function',
 "    ' A refused Open leaves the number free, and the number is looked at before the path.",
 '    Refusing = 11: If FreeFile <> 1 Then Exit Function',
 '    Refusing = 12: If OpenOn("nofolder\a.txt", 0, 1) <> 52 Then Exit Function',
 '    Refusing = 13: If OpenOn("free.txt", 513, 2) <> 52 Then Exit Function',
 '    Refusing = 14: If OpenOn("free.txt", 512, 1) <> 0 Then Exit Function',
 '    Refusing = 15: If OpenOn("nofolder\a.txt", 512, 2) <> 55 Then Exit Function',
 '    Close',
 '    Refusing = 0',
 'End Function',
 'Public Function Main() As Long',
 '    Main = Filling()',
 '    If Main = 0 Then Main = Sharing(): If Main <> 0 Then Main = Main + 100',
 '    If Main = 0 Then Main = Refusing(): If Main <> 0 Then Main = Main + 200',
 '    If Main = 0 Then Main = 42',
 '    Close',
 'End Function')
$files=[ordered]@{'replaced.txt'='2|threefour|';'appended.txt'='new|';'empty.txt'='';'column.txt'='abc______________d|';'shared.txt'='abcd';'free.txt'=''}

foreach($level in @('0','2')){
 $manifest=New-Project ('print-o'+$level) $print $level
 $folder=Split-Path $manifest
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 0) ('print O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() $folder
 Require ($result.Exit -eq 42) ('print O'+$level+' returned '+$result.Exit+', expected 42.')
 $written=[IO.File]::ReadAllText((Join-Path $folder 'print.txt'),$utf8)
 if($written -cne (Expected $printed)){
  $got=(Shown $written).Split('|');$want=$printed.Split('|')
  for($index=0;$index -lt [Math]::Max($got.Count,$want.Count);$index++){if($index -ge $got.Count -or $index -ge $want.Count -or $got[$index] -cne $want[$index]){break}}
  Require $false ('print O'+$level+': line '+($index+1)+' differs. Expected ['+$(if($index -lt $want.Count){$want[$index]})+'], got ['+$(if($index -lt $got.Count){$got[$index]})+'].')
 }
 Require $true 'print bytes'

 $manifest=New-Project ('modes-o'+$level) $modes $level
 $folder=Split-Path $manifest
 $null=New-Item -ItemType Directory -Path (Join-Path $folder 'adir')
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 0) ('modes O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() $folder
 Require ($result.Exit -eq 42) ('modes O'+$level+' returned '+$result.Exit+', expected 42.')
 foreach($name in $files.Keys){
  $path=Join-Path $folder $name
  Require (Test-Path -LiteralPath $path) ('modes O'+$level+': '+$name+' was not written.')
  $written=[IO.File]::ReadAllText($path,$utf8)
  Require ($written -ceq (Expected $files[$name])) ('modes O'+$level+': '+$name+' holds ['+(Shown $written)+'], expected ['+$files[$name]+'].')
 }
 Require (-not (Test-Path -LiteralPath (Join-Path $folder 'nofolder'))) ('modes O'+$level+': a folder was made.')
}

# Each rejected program must stop the build with the expected reason and location and leave no output.
$rejected=@(
 @{Name='print-without-comma';Reason='8/2/1';Location='Program.bas:3:13';Lines=@('Public Function Main() As Long','    Print #1','End Function')},
 @{Name='print-without-sign';Reason='8/2/1';Location='Program.bas:3:11';Lines=@('Public Function Main() As Long','    Print 1, "x"','End Function')},
 @{Name='print-without-number';Reason='8/2/11';Location='Program.bas:3:12';Lines=@('Public Function Main() As Long','    Print #, "x"','End Function')},
 @{Name='print-open-spc';Reason='8/2/11';Location='Program.bas:3:19';Lines=@('Public Function Main() As Long','    Print #1, Spc(','End Function')},
 @{Name='print-unclosed-tab';Reason='8/2/1';Location='Program.bas:3:20';Lines=@('Public Function Main() As Long','    Print #1, Tab(3; "x"','End Function')},
 @{Name='print-an-array';Reason='0/10/12';Location='Program.bas:4:15';Lines=@('Public Function Main() As Long','    Dim A(0 To 1) As Long','    Print #1, A','End Function')},
 @{Name='print-outside-a-procedure';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('Print #1, "x"','Public Function Main() As Long','End Function')},
 @{Name='append-without-number';Reason='8/2/1';Location='Program.bas:3:24';Lines=@('Public Function Main() As Long','    Open "x" For Append','End Function')}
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
Write-Output "PASS $script:assertions assertions: Open For Output and For Append and Print # write the bytes Visual Basic 6 writes; zones, Spc and Tab; what the modes do to a file; the errors of a number used against its mode and of a file open twice; refused forms are located; evidence: $evidence"
