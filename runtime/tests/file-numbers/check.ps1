# Checks the two file primitives that numbered files are built on: the atomic exchange of the token
# bound to a file number, and moving the position of an open file.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube file numbers '+[guid]::NewGuid())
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

# The program returns 42, or the number of its first failing check (100 more in the second part).
$lines=@(
 "' Binds, finds and frees a file number; numbers outside 1 to 512 are refused and leave Found alone.",
 'Private Function Numbers() As Long',
 '    Dim Found As Long',
 '    Found = 7',
 '    Numbers = 1: If FilePrimitives.TryExchangeNumber(0, 0, 5, Found) Then Exit Function',
 '    Numbers = 2: If Found <> 7 Then Exit Function',
 '    Numbers = 3: If FilePrimitives.TryExchangeNumber(513, 0, 5, Found) Then Exit Function',
 '    Numbers = 4: If FilePrimitives.TryExchangeNumber(-1, 0, 5, Found) Then Exit Function',
 '    Numbers = 5: If Not FilePrimitives.TryExchangeNumber(5, 0, 77, Found) Then Exit Function',
 '    Numbers = 6: If Found <> 0 Then Exit Function',
 '    Numbers = 7: If FilePrimitives.TryExchangeNumber(5, 0, 88, Found) Then Exit Function',
 '    Numbers = 8: If Found <> 77 Then Exit Function',
 '    Numbers = 9: If Not FilePrimitives.TryExchangeNumber(5, 77, 77, Found) Then Exit Function',
 '    Numbers = 10: If Not FilePrimitives.TryExchangeNumber(512, 0, 9, Found) Then Exit Function',
 '    Numbers = 11: If Not FilePrimitives.TryExchangeNumber(1, 0, 3, Found) Then Exit Function',
 '    Numbers = 12: If Not FilePrimitives.TryExchangeNumber(5, 77, 0, Found) Then Exit Function',
 '    Numbers = 13: If Found <> 77 Then Exit Function',
 '    Numbers = 14: If Not FilePrimitives.TryExchangeNumber(5, 0, 0, Found) Then Exit Function',
 '    Numbers = 15: If Not FilePrimitives.TryExchangeNumber(512, 9, 0, Found) Then Exit Function',
 '    Numbers = 16: If Not FilePrimitives.TryExchangeNumber(1, 3, 0, Found) Then Exit Function',
 '    Numbers = 0',
 'End Function',
 "' data.bin holds the ten bytes 0123456789.",
 'Private Function Positions() As Long',
 '    Dim Path(0 To 7) As Byte',
 '    Dim Bytes(0 To 3) As Byte',
 '    Dim Token As Long',
 '    Dim Closed As Long',
 '    Dim Length As Long',
 '    Dim Failure As Long',
 '    Dim Position As Long',
 '    Dim Count As Long',
 '    Path(0) = 100: Path(1) = 97: Path(2) = 116: Path(3) = 97',
 '    Path(4) = 46: Path(5) = 98: Path(6) = 105: Path(7) = 110',
 '    Positions = 1: If Not FilePrimitives.TryOpen(Path, 1000, Token, Length, Failure) Then Exit Function',
 '    Positions = 2: If Length <> 10 Then Exit Function',
 '    Positions = 3: If Not FilePrimitives.TryMove(Token, 4, 0, Position, Failure) Then Exit Function',
 '    Positions = 4: If Position <> 4 Then Exit Function',
 '    Positions = 5: If Not FilePrimitives.TryRead(Token, Bytes, 0, 2, Count, Failure) Then Exit Function',
 '    Positions = 6: If Count <> 2 Then Exit Function',
 '    Positions = 7: If Bytes(0) <> 52 Then Exit Function',
 '    Positions = 8: If Bytes(1) <> 53 Then Exit Function',
 '    Positions = 9: If Not FilePrimitives.TryMove(Token, 0, 1, Position, Failure) Then Exit Function',
 '    Positions = 10: If Position <> 6 Then Exit Function',
 '    Positions = 11: If Not FilePrimitives.TryMove(Token, -3, 1, Position, Failure) Then Exit Function',
 '    Positions = 12: If Position <> 3 Then Exit Function',
 '    Positions = 13: If Not FilePrimitives.TryMove(Token, -1, 2, Position, Failure) Then Exit Function',
 '    Positions = 14: If Position <> 9 Then Exit Function',
 '    Positions = 15: If Not FilePrimitives.TryRead(Token, Bytes, 0, 1, Count, Failure) Then Exit Function',
 '    Positions = 16: If Count <> 1 Then Exit Function',
 '    Positions = 17: If Bytes(0) <> 57 Then Exit Function',
 "    ' A position past the end is allowed, as the operating system allows it.",
 '    Positions = 18: If Not FilePrimitives.TryMove(Token, 50, 0, Position, Failure) Then Exit Function',
 '    Positions = 19: If Position <> 50 Then Exit Function',
 '    Position = 77',
 '    Positions = 20: If FilePrimitives.TryMove(Token, 0, 3, Position, Failure) Then Exit Function',
 '    Positions = 21: If Failure <> FileFailures.InvalidRequest Then Exit Function',
 '    Positions = 22: If FilePrimitives.TryMove(Token, -1, 0, Position, Failure) Then Exit Function',
 '    Positions = 23: If Failure <> FileFailures.ReadFailed Then Exit Function',
 '    Positions = 24: If Position <> 77 Then Exit Function',
 '    Positions = 25: If FilePrimitives.TryMove(Token + 1000, 0, 0, Position, Failure) Then Exit Function',
 '    Positions = 26: If Failure <> FileFailures.InvalidToken Then Exit Function',
 '    Closed = Token',
 '    Positions = 27: If Not FilePrimitives.TryClose(Token, Failure) Then Exit Function',
 '    Positions = 28: If FilePrimitives.TryMove(Closed, 0, 0, Position, Failure) Then Exit Function',
 '    Positions = 29: If Failure <> FileFailures.InvalidToken Then Exit Function',
 '    Positions = 0',
 'End Function',
 "' A refused primitive leaves an error number behind; the checks read only the results.",
 'Public Function Main() As Long',
 '    On Error Resume Next',
 '    Main = Numbers()',
 '    If Main <> 0 Then Exit Function',
 '    Main = Positions()',
 '    If Main <> 0 Then Main = Main + 100: Exit Function',
 '    Main = 42',
 'End Function')
foreach($level in @('0','2')){
 $manifest=New-Project ('primitives-o'+$level) $lines $level
 $folder=Split-Path $manifest
 [IO.File]::WriteAllBytes((Join-Path $folder 'data.bin'),[Text.Encoding]::ASCII.GetBytes('0123456789'))
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 0) ('O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() 60000 $folder
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
}
Write-Output "PASS $script:assertions assertions: a file number is bound, found and freed by an atomic exchange and refused outside 1 to 512; the position of an open file is set from the start, from where it is and from the end, and refused for a bad origin, before the start and a token that is not open; evidence: $evidence"
