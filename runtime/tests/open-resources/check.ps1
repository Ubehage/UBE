# Checks that a program can hold more open files than the 64 entries its resource table starts with:
# the table grows by blocks of 64 for as long as there is memory.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube open resources '+[guid]::NewGuid())
$null=New-Item -ItemType Directory -Path $evidence
$script:assertions=0
$script:serial=0
function Require([bool]$Value,[string]$Message){$script:assertions++;if(-not $Value){throw "$Message Evidence: $evidence"}}
function Quote([string]$Value){'"'+[regex]::Replace([regex]::Replace($Value,'(\\*)"','$1$1\"'),'(\\+)$','$1$1')+'"'}
function Run([string]$File,[string[]]$Arguments,[int]$Deadline=60000,[string]$Directory=$evidence){
 $script:serial++;$prefix=Join-Path $evidence ('process-'+$script:serial)
 $start=@{FilePath=$File;WorkingDirectory=$Directory;WindowStyle='Hidden';PassThru=$true;RedirectStandardOutput=($prefix+'.stdout');RedirectStandardError=($prefix+'.stderr')}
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

# The program returns 42, or the number of its first failing check. data.bin holds the ten bytes
# 0123456789. Every open of it has a position of its own, so a byte read through a token shows
# that the token still names the file it was given for.
$lines=@(
 "' Opens data.bin 600 times and keeps every token.",
 'Private Function OpenAll(ByRef Path() As Byte, ByRef Tokens() As Long) As Boolean',
 '    Dim Index As Long',
 '    Dim Length As Long',
 '    Dim Failure As Long',
 '    For Index = 0 To 599',
 '        If Not FilePrimitives.TryOpen(Path, 1000, Tokens(Index), Length, Failure) Then Exit Function',
 '        If Length <> 10 Then Exit Function',
 '    Next',
 '    OpenAll = True',
 'End Function',
 "' Closes every token; False when one of them is refused.",
 'Private Function CloseAll(ByRef Tokens() As Long) As Boolean',
 '    Dim Index As Long',
 '    Dim Failure As Long',
 '    For Index = 0 To 599',
 '        If Not FilePrimitives.TryClose(Tokens(Index), Failure) Then Exit Function',
 '    Next',
 '    CloseAll = True',
 'End Function',
 "' Moves the open file at Index to Offset and returns the byte read there, or -1.",
 'Private Function ByteAt(ByRef Tokens() As Long, ByVal Index As Long, ByVal Offset As Long) As Long',
 '    Dim Bytes(0 To 0) As Byte',
 '    Dim Position As Long',
 '    Dim Count As Long',
 '    Dim Failure As Long',
 '    ByteAt = -1',
 '    If Not FilePrimitives.TryMove(Tokens(Index), Offset, 0, Position, Failure) Then Exit Function',
 '    If Not FilePrimitives.TryRead(Tokens(Index), Bytes, 0, 1, Count, Failure) Then Exit Function',
 '    If Count <> 1 Then Exit Function',
 '    ByteAt = Bytes(0)',
 'End Function',
 "' Returns 42, or the number of the first check that fails.",
 'Private Function Checks(ByRef Path() As Byte, ByRef Tokens() As Long) As Long',
 '    Dim Index As Long',
 '    Dim Kept As Long',
 '    Dim Failure As Long',
 '    Checks = 1: If Not OpenAll(Path, Tokens) Then Exit Function',
 "    ' Every token is its own: no two of the 600 are equal.",
 '    Checks = 2',
 '    For Index = 1 To 599',
 '        If Tokens(Index) = Tokens(Index - 1) Then Exit Function',
 '    Next',
 "    ' The first, the last of the first 64, the first past them, one in a later block and the last.",
 '    Checks = 3: If ByteAt(Tokens, 0, 1) <> 49 Then Exit Function',
 '    Checks = 4: If ByteAt(Tokens, 63, 2) <> 50 Then Exit Function',
 '    Checks = 5: If ByteAt(Tokens, 64, 3) <> 51 Then Exit Function',
 '    Checks = 6: If ByteAt(Tokens, 300, 4) <> 52 Then Exit Function',
 '    Checks = 7: If ByteAt(Tokens, 599, 5) <> 53 Then Exit Function',
 "    ' A token read before still reads its file after others were read.",
 '    Checks = 8: If ByteAt(Tokens, 64, 4) <> 52 Then Exit Function',
 "    ' A closed token past the first 64 is refused, and its place is used again.",
 '    Kept = Tokens(400)',
 '    Checks = 9: If Not FilePrimitives.TryClose(Tokens(400), Failure) Then Exit Function',
 '    Tokens(400) = Kept',
 '    Checks = 10: If ByteAt(Tokens, 400, 0) <> -1 Then Exit Function',
 "    ' An open is refused unless the variable for its token holds zero.",
 '    Tokens(400) = 0',
 '    Checks = 11: If Not FilePrimitives.TryOpen(Path, 1000, Tokens(400), Index, Failure) Then Exit Function',
 '    Checks = 12: If Tokens(400) = Kept Then Exit Function',
 '    Checks = 13: If ByteAt(Tokens, 400, 9) <> 57 Then Exit Function',
 '    Checks = 14: If Not CloseAll(Tokens) Then Exit Function',
 "    ' Closing left nothing behind: the same 600 open again, and close again.",
 '    Checks = 15: If Not OpenAll(Path, Tokens) Then Exit Function',
 '    Checks = 16: If ByteAt(Tokens, 599, 7) <> 55 Then Exit Function',
 '    Checks = 17: If Not CloseAll(Tokens) Then Exit Function',
 '    Checks = 42',
 'End Function',
 "' A refused primitive leaves an error number behind; the checks read only the results. A program",
 "' that ends with a file open exits with 1, so what a failed check left open is closed here.",
 'Public Function Main() As Long',
 '    Dim Path(0 To 7) As Byte',
 '    Dim Tokens(0 To 599) As Long',
 '    Dim Index As Long',
 '    Dim Failure As Long',
 '    On Error Resume Next',
 '    Path(0) = 100: Path(1) = 97: Path(2) = 116: Path(3) = 97',
 '    Path(4) = 46: Path(5) = 98: Path(6) = 105: Path(7) = 110',
 '    Main = Checks(Path, Tokens)',
 '    For Index = 0 To 599',
 '        If Tokens(Index) <> 0 Then Call FilePrimitives.TryClose(Tokens(Index), Failure)',
 '    Next',
 'End Function')
foreach($level in @('0','2')){
 $manifest=New-Project ('many-o'+$level) $lines $level
 $folder=Split-Path $manifest
 [IO.File]::WriteAllBytes((Join-Path $folder 'data.bin'),[Text.Encoding]::ASCII.GetBytes('0123456789'))
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 0) ('O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() 60000 $folder
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
}
Write-Output "PASS $script:assertions assertions: 600 files are open at once, each token reads its own file, a closed token past the first 64 is refused and its place reused, and all 600 close and open again; evidence: $evidence"
