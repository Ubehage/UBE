# Checks VB6 type-declaration characters on names and constants written without a type.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube type characters '+[guid]::NewGuid())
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

# Writes a one-module project into its own folder and returns the manifest path.
function New-Project([string]$Name,[string[]]$Lines){
 $directory=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $directory
 [IO.File]::WriteAllText((Join-Path $directory 'Program.bas'),((@('Attribute VB_Name = "Program"')+$Lines) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $directory 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"','Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 return $manifest
}

# Each accepted program must build and return 42.
$accepted=[ordered]@{
 'variables'=@(
  'Public Function Main() As Long',
  '    Dim s$',
  '    Dim n%, l&, f!, d#',
  '    s$ = "abc"',
  '    n = 40: l& = 2',
  '    f! = 1.5: d# = f * 2',
  '    If s = "abc" And d = 3 Then Main = n% + l',
  'End Function')
 'procedures-and-arrays'=@(
  'Private Total&',
  'Private Function Sum&(ByRef v%(), ByVal n&)',
  '    Dim i&',
  '    For i& = 0 To n - 1',
  '        Sum = Sum& + v%(i)',
  '    Next i&',
  'End Function',
  'Public Function Main() As Long',
  '    Dim a%(3)',
  '    a%(0) = 10: a(1) = 12: a%(2) = 20',
  '    Total& = Sum&(a, 3)',
  '    Main = Total',
  'End Function')
 'character-on-as-declared-names'=@(
  'Private Type Pair',
  '    Count As Long',
  '    Label As String',
  'End Type',
  'Private Function Twice(ByVal v As Long) As Long',
  '    Twice = v * 2',
  'End Function',
  'Public Function Main() As Long',
  '    Dim p As Pair',
  '    p.Count& = 21',
  '    p.Label$ = "x"',
  '    If p.Label$ = "x" Then Main = Twice&(p.Count&)',
  'End Function')
 'constants-without-a-type'=@(
  'Private Const MAX = 40',
  'Private Const Twice = MAX * 2',
  'Const Title = "ab"',
  'Const Flag = True',
  'Const Ratio = 1.5',
  'Const Small% = 3',
  'Const Word$ = "abc"',
  'Private Function Pass(ByVal v As Long) As Long',
  '    Pass = v',
  'End Function',
  'Public Function Main() As Long',
  '    Const Two = 2',
  '    Dim d As Double',
  '    Dim s As String',
  '    s = Title & "c"',
  '    d = Ratio * 2',
  '    If Flag And s = "abc" And s = Word$ Then Main = Pass(MAX) + Two + d + Twice + Small - 86',
  'End Function')
 'ampersand-with-spaces-joins-text'=@(
  'Public Function Main() As Long',
  '    Dim a As String, b As String',
  '    a = "x": b = "y"',
  '    If a & b = "xy" And a &b = "xy" Then Main = 42',
  'End Function')
}
foreach($name in $accepted.Keys){
 $manifest=New-Project $name $accepted[$name]
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 0) ($name+' did not build: '+$result.Error)
 $result=Run $output @()
 Require ($result.Exit -eq 42) ($name+' returned '+$result.Exit+', expected 42.')
}

# Each rejected program must stop the build with a located message and leave no output.
$rejected=@(
 @{Name='character-disagrees-with-type';Reason='0/3/24';Location='Program.bas:4:5';Lines=@('Public Function Main() As Long','    Dim s As String','    s% = 3','    Main = 42','End Function')},
 @{Name='character-and-as';Reason='8/2/44';Location='Program.bas:3:12';Lines=@('Public Function Main() As Long','    Dim s$ As String','    Main = 42','End Function')},
 @{Name='function-character-and-as';Reason='8/2/44';Location='Program.bas:2:';Lines=@('Private Function F&() As Long','End Function','Public Function Main() As Long','    Main = 42','End Function')},
 @{Name='currency-character';Reason='8/3/45';Location='Program.bas:3:10';Lines=@('Public Function Main() As Long','    Dim c@','    Main = 42','End Function')},
 @{Name='variable-without-type';Reason='8/2/8';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Dim x','    Main = 42','End Function')},
 @{Name='constant-value-not-constant';Reason='0/11/27';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Const Bad = Nothing','    Main = 42','End Function')},
 @{Name='character-on-sub-call';Reason='0/3/24';Location='Program.bas:6:9';Lines=@('Private Sub Work()','End Sub','Public Function Main() As Long','    Dim n As Long','    n = Work&()','    Main = 42','End Function')}
)
foreach($case in $rejected){
 $manifest=New-Project $case.Name $case.Lines
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'.')
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: type-declaration characters and constants without a type build and run; disagreeing, doubled and unsupported forms are rejected with a location; evidence: $evidence"
