# Checks reading files by number: Open ... For Input As, Close, Line Input #, EOF, LOF and FreeFile,
# where a line ends, the errors a program gets while it runs, what Close lets pass, and the forms that
# are refused. The expected values are the ones Visual Basic 6 gave in a probe.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube numbered files '+[guid]::NewGuid())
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

# The files the programs read. They run with the evidence folder as their current folder.
function Write-Data([string]$Name,[byte[]]$Bytes){[IO.File]::WriteAllBytes((Join-Path $evidence $Name),$Bytes)}
$ascii=[Text.Encoding]::ASCII
Write-Data 'lines.txt' ($ascii.GetBytes("first`r`nsecond`rthird`nstill third`r`n`r`nlast"))
Write-Data 'empty.txt' ([byte[]]@())
Write-Data 'ctrlz.txt' ([byte[]]($ascii.GetBytes("a`r`nb")+@(26)+$ascii.GetBytes("c`r`n")))
Write-Data 'long.txt' ($ascii.GetBytes(('x'*1500)+"`r`nend"))
Write-Data 'edge.txt' ($ascii.GetBytes(('y'*511)+"`r`nz"))
Write-Data 'utf8.txt' ($utf8.GetBytes("bl"+[char]0xE5+"b"+[char]0xE6+"r`r`n"))
Write-Data 'latin1.txt' ([byte[]]@(98,108,229,13,10))
$null=New-Item -ItemType Directory -Path (Join-Path $evidence 'adir')

# Helpers shared by the programs: each returns the error number a statement raised, or zero.
$helpers=@(
 "' Opens Path for reading on Number and leaves it open. Returns the error number, or zero.",
 'Private Function OpenOn(ByVal Path As String, ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Open Path For Input As #Number',
 '    Exit Function',
 'Failed:',
 '    OpenOn = Err.Number',
 'End Function',
 "' Reads a line from Number and throws it away. Returns the error number, or zero.",
 'Private Function ReadOn(ByVal Number As Long) As Long',
 '    Dim Value As String',
 '    On Error GoTo Failed',
 '    Line Input #Number, Value',
 '    Exit Function',
 'Failed:',
 '    ReadOn = Err.Number',
 'End Function',
 "' Closes Number. Returns the error number, or zero.",
 'Private Function CloseOn(ByVal Number As Long) As Long',
 '    On Error GoTo Failed',
 '    Close #Number',
 '    Exit Function',
 'Failed:',
 '    CloseOn = Err.Number',
 'End Function')

# Each accepted program must build, unoptimized and optimized, and return 42.
# A program returns the number of its first failing check instead, after closing every number:
# a program that ends with a file open exits with 1.
$lines=$helpers+@(
  "' Builds the text third, a line feed, still third.",
  'Private Function ThirdLine() As String',
  '    Dim Bytes(0 To 16) As Byte',
  '    Bytes(0) = 116: Bytes(1) = 104: Bytes(2) = 105: Bytes(3) = 114: Bytes(4) = 100: Bytes(5) = 10',
  '    Bytes(6) = 115: Bytes(7) = 116: Bytes(8) = 105: Bytes(9) = 108: Bytes(10) = 108: Bytes(11) = 32',
  '    Bytes(12) = 116: Bytes(13) = 104: Bytes(14) = 105: Bytes(15) = 114: Bytes(16) = 100',
  '    ThirdLine = Text.FromUtf8(Bytes, 0, 17)',
  'End Function',
  "' A line ends at CR LF or at CR alone; LF alone is part of the line; an empty line is a line; the",
  "' last line needs no end.",
  'Private Function Endings() As Long',
  '    Dim Value As String',
  '    Dim Number As Integer',
  '    Number = FreeFile',
  '    Endings = 1: If Number <> 1 Then Exit Function',
  '    Open "lines.txt" For Input As #Number',
  '    Endings = 2: If LOF(1) <> 39 Then Exit Function',
  '    Endings = 3: If EOF(1) Then Exit Function',
  '    Line Input #1, Value',
  '    Endings = 4: If Value <> "first" Then Exit Function',
  '    Line Input #1, Value',
  '    Endings = 5: If Value <> "second" Then Exit Function',
  '    Line Input #1, Value',
  '    Endings = 6: If Value <> ThirdLine() Then Exit Function',
  '    Line Input #1, Value',
  '    Endings = 7: If Value <> "" Then Exit Function',
  '    Endings = 8: If EOF(1) Then Exit Function',
  '    Line Input #1, Value',
  '    Endings = 9: If Value <> "last" Then Exit Function',
  '    Endings = 10: If Not EOF(1) Then Exit Function',
  '    Endings = 11: If ReadOn(1) <> 62 Then Exit Function',
  "    ' The refused read left the variable and the end of the file as they were.",
  '    Endings = 12: If Not EOF(1) Then Exit Function',
  '    Endings = 13: If LOF(1) <> 39 Then Exit Function',
  '    Close #1',
  '    Endings = 0',
  'End Function',
  "' Ctrl-Z ends the file where it stands; an empty file has no line.",
  'Private Function Ends() As Long',
  '    Dim Value As String',
  '    Open "ctrlz.txt" For Input As #1',
  '    Ends = 1: If LOF(1) <> 8 Then Exit Function',
  '    Line Input #1, Value',
  '    Ends = 2: If Value <> "a" Then Exit Function',
  '    Ends = 3: If EOF(1) Then Exit Function',
  '    Line Input #1, Value',
  '    Ends = 4: If Value <> "b" Then Exit Function',
  '    Ends = 5: If Not EOF(1) Then Exit Function',
  '    Ends = 6: If ReadOn(1) <> 62 Then Exit Function',
  '    Open "empty.txt" For Input As #2',
  '    Ends = 7: If Not EOF(2) Then Exit Function',
  '    Ends = 8: If LOF(2) <> 0 Then Exit Function',
  '    Ends = 9: If ReadOn(2) <> 62 Then Exit Function',
  '    Ends = 0',
  'End Function',
  "' A line longer than one read, a line end split between two reads, and text that is not ASCII.",
  'Private Function Sizes() As Long',
  '    Dim Value As String',
  '    Open "long.txt" For Input As #3',
  '    Line Input #3, Value',
  '    Sizes = 1: If Text.Length(Value) <> 1500 Then Exit Function',
  '    Line Input #3, Value',
  '    Sizes = 2: If Value <> "end" Then Exit Function',
  '    Sizes = 3: If Not EOF(3) Then Exit Function',
  '    Open "edge.txt" For Input As #4',
  '    Line Input #4, Value',
  '    Sizes = 4: If Text.Length(Value) <> 511 Then Exit Function',
  '    Line Input #4, Value',
  '    Sizes = 5: If Value <> "z" Then Exit Function',
  '    Open "utf8.txt" For Input As #5',
  '    Line Input #5, Value',
  '    Sizes = 6: If Text.Length(Value) <> 6 Then Exit Function',
  "    ' Bytes that are not UTF-8 are a type mismatch, and the line can be asked for again.",
  '    Open "latin1.txt" For Input As #6',
  '    Sizes = 7: If ReadOn(6) <> 13 Then Exit Function',
  '    Sizes = 8: If ReadOn(6) <> 13 Then Exit Function',
  '    Sizes = 9: If EOF(6) Then Exit Function',
  '    Sizes = 0',
  'End Function',
  'Public Function Main() As Long',
  '    Main = Endings()',
  '    If Main = 0 Then Main = Ends(): If Main <> 0 Then Main = Main + 100',
  '    If Main = 0 Then Main = Sizes(): If Main <> 0 Then Main = Main + 200',
  '    If Main = 0 Then Main = 42',
  '    Close',
  'End Function')
$errors=$helpers+@(
  "' Returns the error number EOF raises for Number, or zero.",
  'Private Function EndOn(ByVal Number As Long) As Long',
  '    Dim Value As Boolean',
  '    On Error GoTo Failed',
  '    Value = EOF(Number)',
  '    Exit Function',
  'Failed:',
  '    EndOn = Err.Number',
  'End Function',
  "' Returns the error number LOF raises for Number, or zero.",
  'Private Function LengthOn(ByVal Number As Long) As Long',
  '    Dim Value As Long',
  '    On Error GoTo Failed',
  '    Value = LOF(Number)',
  '    Exit Function',
  'Failed:',
  '    LengthOn = Err.Number',
  'End Function',
  "' What cannot be opened, and that a refused Open leaves the number free.",
  'Private Function Opening() As Long',
  '    Opening = 1: If OpenOn("missing.txt", 1) <> 53 Then Exit Function',
  '    Opening = 2: If OpenOn("nodir\missing.txt", 1) <> 76 Then Exit Function',
  '    Opening = 3: If OpenOn("adir", 1) <> 75 Then Exit Function',
  '    Opening = 4: If OpenOn("", 1) <> 75 Then Exit Function',
  '    Opening = 5: If FreeFile <> 1 Then Exit Function',
  '    Opening = 6: If OpenOn("lines.txt", 1) <> 0 Then Exit Function',
  '    Opening = 7: If OpenOn("lines.txt", 1) <> 55 Then Exit Function',
  '    Opening = 8: If OpenOn("empty.txt", 1) <> 55 Then Exit Function',
  '    Opening = 9: If OpenOn("lines.txt", 0) <> 52 Then Exit Function',
  '    Opening = 10: If OpenOn("lines.txt", -1) <> 52 Then Exit Function',
  '    Opening = 11: If OpenOn("lines.txt", 513) <> 52 Then Exit Function',
  '    Opening = 12: If OpenOn("lines.txt", 40000) <> 6 Then Exit Function',
  "    ' The number is looked at before the path.",
  '    Opening = 13: If OpenOn("missing.txt", 1) <> 55 Then Exit Function',
  '    Opening = 14: If OpenOn("missing.txt", 0) <> 52 Then Exit Function',
  '    Opening = 0',
  'End Function',
  "' Number 1 is open; 2 is not.",
  'Private Function Using() As Long',
  '    Using = 1: If ReadOn(2) <> 52 Then Exit Function',
  '    Using = 2: If EndOn(2) <> 52 Then Exit Function',
  '    Using = 3: If LengthOn(2) <> 52 Then Exit Function',
  '    Using = 4: If ReadOn(0) <> 52 Then Exit Function',
  '    Using = 5: If EndOn(0) <> 52 Then Exit Function',
  '    Using = 6: If LengthOn(-1) <> 52 Then Exit Function',
  '    Using = 7: If ReadOn(513) <> 52 Then Exit Function',
  '    Using = 14: If ReadOn(40000) <> 6 Then Exit Function',
  '    Using = 15: If EndOn(40000) <> 6 Then Exit Function',
  '    Using = 16: If OpenOn("missing.txt", 512) <> 53 Then Exit Function',
  '    Using = 8: If EndOn(1) <> 0 Then Exit Function',
  '    Using = 9: If LengthOn(1) <> 0 Then Exit Function',
  '    Using = 10: If OpenOn("empty.txt", 2) <> 0 Then Exit Function',
  '    Using = 11: If ReadOn(2) <> 62 Then Exit Function',
  '    Using = 12: If ReadOn(2) <> 62 Then Exit Function',
  "    ' A closed number is not open any more.",
  '    Close #2',
  '    Using = 13: If ReadOn(2) <> 52 Then Exit Function',
  '    Using = 0',
  'End Function',
  'Public Function Main() As Long',
  '    Main = Opening()',
  '    If Main = 0 Then Main = Using(): If Main <> 0 Then Main = Main + 100',
  '    If Main = 0 Then Main = 42',
  '    Close',
  'End Function')
$numbers=$helpers+@(
  "' What Close lets pass, the number without #, a number that is rounded, and FreeFile.",
  'Private Function Closing() As Long',
  '    Dim Yes As Boolean',
  '    Yes = True',
  '    Closing = 1: If FreeFile <> 1 Then Exit Function',
  '    Closing = 2: If CloseOn(5) <> 0 Then Exit Function',
  '    Closing = 3: If CloseOn(0) <> 0 Then Exit Function',
  '    Closing = 4: If CloseOn(512) <> 0 Then Exit Function',
  '    Closing = 5: If CloseOn(-3) <> 52 Then Exit Function',
  '    Closing = 19: If CloseOn(513) <> 52 Then Exit Function',
  '    Closing = 20: If CloseOn(40000) <> 6 Then Exit Function',
  '    Open "lines.txt" For Input As 1',
  '    Open "lines.txt" For Input As #3',
  '    Closing = 6: If FreeFile <> 2 Then Exit Function',
  '    Open "empty.txt" For Input As #1.5',
  '    Closing = 7: If FreeFile <> 4 Then Exit Function',
  '    Closing = 8: If LOF(2) <> 0 Then Exit Function',
  '    Close 1',
  '    Closing = 9: If FreeFile <> 1 Then Exit Function',
  '    Close #2, #3',
  '    Closing = 10: If ReadOn(2) <> 52 Then Exit Function',
  '    Closing = 11: If ReadOn(3) <> 52 Then Exit Function',
  '    Closing = 12: If CloseOn(3) <> 0 Then Exit Function',
  '    Open "lines.txt" For Input As #1: Open "lines.txt" For Input As #2',
  '    Open "lines.txt" For Input As #512',
  '    Closing = 13: If LOF(512) <> 39 Then Exit Function',
  '    Close #1: Close #2',
  '    Closing = 14: If FreeFile <> 1 Then Exit Function',
  '    Open "lines.txt" For Input As #1',
  '    Open "lines.txt" For Input As #2',
  '    If Yes Then Close #1',
  '    If Not Yes Then Close #2',
  '    Closing = 15: If FreeFile <> 1 Then Exit Function',
  '    Closing = 16: If LOF(2) <> 39 Then Exit Function',
  "    ' Close alone closes every number.",
  '    Close',
  '    Closing = 17: If ReadOn(2) <> 52 Then Exit Function',
  '    Closing = 18: If ReadOn(512) <> 52 Then Exit Function',
  '    Close',
  '    Closing = 0',
  'End Function',
  "' One file open on two numbers is read by each from its own place.",
  'Private Function Places() As Long',
  '    Dim Value As String',
  '    Open "lines.txt" For Input As #1',
  '    Open "lines.txt" For Input As #2',
  '    Line Input #1, Value',
  '    Line Input #1, Value',
  '    Places = 1: If Value <> "second" Then Exit Function',
  '    Line Input #2, Value',
  '    Places = 2: If Value <> "first" Then Exit Function',
  "    ' A number that was closed and opened again starts at the beginning.",
  '    Close #1',
  '    Open "lines.txt" For Input As #1',
  '    Line Input #1, Value',
  '    Places = 3: If Value <> "first" Then Exit Function',
  "    ' The number may be any expression.",
  '    Line Input #1 + 1, Value',
  '    Places = 4: If Value <> "second" Then Exit Function',
  '    Places = 0',
  'End Function',
  'Public Function Main() As Long',
  '    Main = Closing()',
  '    If Main = 0 Then Main = Places(): If Main <> 0 Then Main = Main + 100',
  '    If Main = 0 Then Main = 42',
  '    Close',
  'End Function')
$accepted=[ordered]@{'lines'=$lines;'errors'=$errors;'numbers'=$numbers}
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

# Each rejected program must stop the build with the expected reason and location and leave no output.
$rejected=@(
 @{Name='unknown-mode';Reason='8/3/55';Location='Program.bas:3:18';Lines=@('Public Function Main() As Long','    Open "x" For Reading As #1','End Function')},
 @{Name='no-mode';Reason='8/2/1';Location='Program.bas:3:14';Lines=@('Public Function Main() As Long','    Open "x" As #1','End Function')},
 @{Name='no-number';Reason='8/2/1';Location='Program.bas:3:23';Lines=@('Public Function Main() As Long','    Open "x" For Input','End Function')},
 @{Name='no-path';Reason='8/3/11';Location='Program.bas:3:10';Lines=@('Public Function Main() As Long','    Open For Input As #1','End Function')},
 @{Name='line-input-without-sign';Reason='8/2/1';Location='Program.bas:4:16';Lines=@('Public Function Main() As Long','    Dim S As String','    Line Input 1, S','End Function')},
 @{Name='line-input-without-variable';Reason='8/2/1';Location='Program.bas:3:18';Lines=@('Public Function Main() As Long','    Line Input #1','End Function')},
 @{Name='line-input-into-a-value';Reason='0/10/12';Location='Program.bas:3:20';Lines=@('Public Function Main() As Long','    Line Input #1, "x"','End Function')},
 @{Name='line-input-into-a-number';Reason='0/10/12';Location='Program.bas:4:20';Lines=@('Public Function Main() As Long','    Dim N As Long','    Line Input #1, N','End Function')},
 @{Name='close-comma-without-number';Reason='8/2/11';Location='Program.bas:3:14';Lines=@('Public Function Main() As Long','    Close #1,','End Function')},
 @{Name='outside-a-procedure';Reason='8/3/37';Location='Program.bas:2:1';Lines=@('Close #1','Public Function Main() As Long','End Function')},
 @{Name='free-file-with-a-range';Reason='0/10/11';Location='Program.bas:3:12';Lines=@('Public Function Main() As Long','    Main = FreeFile(1)','End Function')}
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
Write-Output "PASS $script:assertions assertions: Open For Input, Line Input #, EOF, LOF, FreeFile and Close read files by number as Visual Basic 6 does; where a line and a file end; the errors a program gets; what Close lets pass; refused forms are located; evidence: $evidence"
