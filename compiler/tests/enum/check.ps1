# Checks Enum: member values, written and following; members found by bare name, through the Enum,
# through the module and from another module; an Enum as a declared type; and the forms that are refused.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube enum '+[guid]::NewGuid())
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

# The second module of every program: a Public and a Private Enum.
$other=@(
 'Attribute VB_Name = "Other"',
 'Option Explicit',
 'Public Enum Size',
 '    Small = 1',
 '    Large',
 'End Enum',
 'Private Enum Secret',
 '    Hidden = 7',
 'End Enum',
 'Enum Unmarked',
 '    Ajar = 30',
 'End Enum',
 'Public Function Reveal() As Long',
 '    Dim Kept As Secret',
 '    Kept = Hidden',
 '    Reveal = Kept + Secret.Hidden',
 'End Function',
 'Public Function Grow(ByVal Value As Size) As Size',
 '    Grow = Value + 1',
 'End Function')

# The class of every program: an Enum declared in a module as the type of a field, a parameter and a result.
$class=@(
 'VERSION 1.0 CLASS',
 'BEGIN',
 "  MultiUse = -1  'True",
 'END',
 'Attribute VB_Name = "Thing"',
 'Option Explicit',
 'Public Fit As Size',
 'Public Function Larger(ByVal Than As Size) As Boolean',
 '    Larger = Fit > Than',
 'End Function',
 'Public Function Biggest() As Size',
 '    Biggest = Large',
 'End Function')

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
$accepted=[ordered]@{
 'values'=@(
  "' The values are the ones VB6 gives the same Enum.",
  'Public Enum Colour',
  '    Red',
  '    Green',
  '    Blue = 10',
  '    Cyan',
  '    Dark = -3',
  '    Darker',
  '    Twice = Blue * 2',
  '    Rounded = 2.5',
  '    RoundedUp = 3.5',
  '    Same = Blue',
  '    FromText = "5"',
  '    AfterText',
  '    Mask = 255',
  '    Biggest = 2147483647',
  "    ' As in VB6, the member after the largest Long is the smallest Long.",
  '    Wrapped',
  '    AfterWrapped',
  'End Enum',
  'Public Function Main() As Long',
  '    Main = 1: If Red <> 0 Then Exit Function',
  '    Main = 2: If Green <> 1 Then Exit Function',
  '    Main = 3: If Blue <> 10 Then Exit Function',
  '    Main = 4: If Cyan <> 11 Then Exit Function',
  '    Main = 5: If Dark <> -3 Then Exit Function',
  '    Main = 6: If Darker <> -2 Then Exit Function',
  '    Main = 7: If Twice <> 20 Then Exit Function',
  '    Main = 8: If Rounded <> 2 Then Exit Function',
  '    Main = 9: If RoundedUp <> 4 Then Exit Function',
  '    Main = 10: If Same <> 10 Then Exit Function',
  '    Main = 11: If FromText <> 5 Then Exit Function',
  '    Main = 12: If AfterText <> 6 Then Exit Function',
  '    Main = 13: If Mask <> 255 Then Exit Function',
  '    Main = 14: If Wrapped >= 0 Then Exit Function',
  '    Main = 15: If Wrapped + 1 <> -2147483647 Then Exit Function',
  '    Main = 16: If AfterWrapped <> -2147483647 Then Exit Function',
  '    Main = 42',
  'End Function')
 'names'=@(
  'Public Enum Colour',
  '    Red = 4',
  '    Green',
  'End Enum',
  'Private Enum Paint',
  '    Matt = 20',
  '    Gloss',
  'End Enum',
  "' A local name hides a member; the member is still reached through its Enum.",
  'Private Function Hides() As Long',
  '    Dim Red As Long',
  '    Red = 100',
  '    Hides = Red + Colour.Red',
  'End Function',
  'Public Function Main() As Long',
  '    Main = 1: If Colour.Green <> 5 Then Exit Function',
  '    Main = 2: If Program.Green <> 5 Then Exit Function',
  '    Main = 3: If Program.Colour.Green <> 5 Then Exit Function',
  '    Main = 4: If Paint.Gloss + Gloss <> 42 Then Exit Function',
  '    Main = 5: If Hides() <> 104 Then Exit Function',
  "    ' Members of an Enum in another module.",
  '    Main = 6: If Large <> 2 Then Exit Function',
  '    Main = 7: If Size.Large <> 2 Then Exit Function',
  '    Main = 8: If Other.Large <> 2 Then Exit Function',
  '    Main = 9: If Other.Size.Small <> 1 Then Exit Function',
  '    Main = 10: If Ajar <> 30 Then Exit Function',
  '    Main = 11: If Unmarked.Ajar <> 30 Then Exit Function',
  '    Main = 12: If Reveal() <> 14 Then Exit Function',
  '    Main = 42',
  'End Function')
 'declared-type'=@(
  'Public Enum Colour',
  '    Red',
  '    Green',
  '    Blue = 10',
  'End Enum',
  'Private Type Pixel',
  '    Shade As Colour',
  '    Level As Long',
  'End Type',
  'Private Const Plain = Blue',
  'Private Const Wide As Long = Blue + Green',
  'Private Kept As Colour',
  'Private Function Pick(ByVal Value As Colour) As Colour',
  '    Pick = Value + 1',
  'End Function',
  'Private Sub Change(ByRef Value As Colour)',
  '    Value = Green',
  'End Sub',
  'Private Function Label(ByVal Value As Colour) As String',
  '    Select Case Value',
  '    Case Red',
  '        Label = "red"',
  '    Case Green, Blue',
  '        Label = "other"',
  '    Case Else',
  '        Label = "none"',
  '    End Select',
  'End Function',
  'Public Function Main() As Long',
  '    Dim Chosen As Colour',
  '    Dim Number As Long',
  '    Dim Dot As Pixel',
  '    Dim Items(Red To Green) As Colour',
  '    Dim Fits As Other.Size',
  '    Dim Item As Thing',
  "    ' As in VB6, a variable declared as an Enum is a Long and holds any Long.",
  '    Chosen = 99999',
  '    Main = 1: If Chosen <> 99999 Then Exit Function',
  '    Chosen = Blue',
  '    Number = Chosen',
  '    Main = 2: If Number <> 10 Then Exit Function',
  '    Main = 3: If Pick(Blue) <> 11 Then Exit Function',
  '    Change Chosen',
  '    Main = 4: If Chosen <> Green Then Exit Function',
  '    Main = 5: If Label(Red) <> "red" Or Label(Blue) <> "other" Or Label(7) <> "none" Then Exit Function',
  '    Dot.Shade = Blue',
  '    Main = 6: If Dot.Shade + Dot.Level <> 10 Then Exit Function',
  '    Items(Green) = Blue',
  '    Main = 7: If Items(1) <> 10 Or Items(Red) <> 0 Then Exit Function',
  '    Main = 8: If Plain <> 10 Or Wide <> 11 Then Exit Function',
  '    Kept = Green',
  '    Main = 9: If Kept <> 1 Then Exit Function',
  '    Fits = Grow(Small)',
  '    Main = 10: If Fits <> Large Then Exit Function',
  '    Set Item = New Thing',
  '    Item.Fit = Large',
  '    Main = 11: If Not Item.Larger(Small) Then Exit Function',
  '    Main = 12: If Item.Biggest() <> 2 Then Exit Function',
  '    For Chosen = Red To Green',
  '        Number = Number + Chosen',
  '    Next',
  '    Main = 13: If Number <> 11 Then Exit Function',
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
# VB6 refuses them too, except the last two, which are VB6 that the compiler does not accept yet.
$main=@('Public Function Main() As Long','    Main = 42','End Function')
$rejected=@(
 @{Name='empty-enum';Reason='8/2/48';Location='Program.bas:3:';Lines=@('Public Enum Colour','End Enum')+$main},
 @{Name='missing-end-enum';Reason='8/2/47';Location='Program.bas:';Lines=@('Public Enum Colour','    Red')},
 @{Name='member-with-type';Reason='8/2/3';Location='Program.bas:3:';Lines=@('Public Enum Colour','    Red As Long','End Enum')+$main},
 @{Name='enum-in-procedure';Reason='8/3/4';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Enum Colour','        Red','    End Enum','End Function')},
 @{Name='friend-enum';Reason='8/2/1';Location='Program.bas:2:';Lines=@('Friend Enum Colour','    Red','End Enum')+$main},
 @{Name='constant-declared-as-enum';Reason='0/3/5';Location='Program.bas:5:';Lines=@('Public Enum Colour','    Red','End Enum','Private Const Chosen As Colour = 0')+$main},
 @{Name='value-too-large';Reason='0/11/10';Location='Program.bas:3:';Lines=@('Public Enum Colour','    Big = 3000000000','End Enum')+$main},
 @{Name='later-member';Reason='0/11/22';Location='Program.bas:3:';Lines=@('Public Enum Colour','    First = Second + 1','    Second = 7','End Enum')+$main},
 @{Name='later-constant';Reason='0/11/22';Location='Program.bas:3:';Lines=@('Public Enum Colour','    First = Later','End Enum','Private Const Later = 7')+$main},
 @{Name='member-and-constant';Reason='0/1/1';Location='Program.bas:5:';Lines=@('Public Enum Colour','    Red','End Enum','Private Const Red = 5')+$main},
 @{Name='enum-as-value';Reason='0/3/18';Location='Program.bas:7:';Lines=@('Public Enum Colour','    Red','End Enum','Public Function Main() As Long','    Dim Number As Long','    Number = Colour','End Function')},
 @{Name='assignment-to-member';Reason='0/3/21';Location='Program.bas:6:';Lines=@('Public Enum Colour','    Red','End Enum','Public Function Main() As Long','    Red = 3','End Function')},
 @{Name='unknown-member';Reason='0/2/11';Location='Program.bas:6:';Lines=@('Public Enum Colour','    Red','End Enum','Public Function Main() As Long','    Main = Colour.Missing','End Function')},
 @{Name='member-of-another-enum';Reason='0/2/11';Location='Program.bas:9:';Lines=@('Public Enum Colour','    Red','End Enum','Public Enum Paint','    Matt','End Enum','Public Function Main() As Long','    Main = Colour.Matt','End Function')},
 @{Name='private-enum-of-another-module';Reason='0/2/10';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Main = Secret.Hidden','End Function')},
 @{Name='private-member-of-another-module';Reason='0/2/10';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Main = Hidden','End Function')},
 @{Name='private-enum-as-type';Reason='0/2/1';Location='Program.bas:3:';Lines=@('Public Function Main() As Long','    Dim Kept As Secret','End Function')},
 @{Name='new-of-enum';Reason='0/3/20';Location='Program.bas:7:';Lines=@('Public Enum Colour','    Red','End Enum','Public Function Main() As Long','    Dim Item As Object','    Set Item = New Colour','End Function')},
 @{Name='two-members-on-a-line';Reason='8/2/3';Location='Program.bas:3:';Lines=@('Public Enum Colour','    Red: Green','End Enum')+$main},
 @{Name='same-member-in-two-enums';Reason='0/1/1';Location='Program.bas:6:';Lines=@('Public Enum Colour','    Red','End Enum','Public Enum Paint','    Red = 5','End Enum')+$main},
 @{Name='enum-in-class';Reason='8/3/42';Location='Thing.cls:7:';Lines=$main;Class=@('VERSION 1.0 CLASS','BEGIN',"  MultiUse = -1  'True",'END','Attribute VB_Name = "Thing"','Option Explicit','Public Enum Colour','    Red','End Enum')}
)
foreach($case in $rejected){
 if($case.ContainsKey('Class')){$manifest=New-Project $case.Name $case.Lines '0' $case.Class}else{$manifest=New-Project $case.Name $case.Lines '0'}
 $output=Join-Path (Split-Path $manifest) 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) 180000
 Require ($result.Exit -eq 1) ($case.Name+': expected exit 1, got '+$result.Exit+'. '+$result.Error)
 Require ($result.Error.Contains('operation/code/reason '+$case.Reason+')')) ($case.Name+': expected reason '+$case.Reason+': '+$result.Error)
 Require ($result.Error.Contains($case.Location)) ($case.Name+': expected location '+$case.Location+': '+$result.Error)
 Require (-not (Test-Path -LiteralPath $output)) ($case.Name+': an output file was written.')
}
Write-Output "PASS $script:assertions assertions: Enum member values, written and following; members by bare name, through the Enum, through the module and from another module; an Enum as a declared type; refused forms are located; evidence: $evidence"
