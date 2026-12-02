# Checks how a Single and a Double become text: the digits, where the exponent form begins, the
# rounding of the last digit, and the decimal sign of the system. The expected texts are the ones
# Visual Basic 6 gave in a probe on a machine whose decimal sign is a comma; the comma is replaced
# here by the sign of the machine the gate runs on.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube number text '+[guid]::NewGuid())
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

# The values, each with the source that gives it and the text VB6 made of it. In the source a value
# that must be worked out while the program runs uses the variable Three, which holds 3.
$doubles=@(
 @('0','0'),@('1','1'),@('-1','-1'),@('0.5','0,5'),@('-0.5','-0,5'),@('0.1','0,1'),
 @('1 / Three','0,333333333333333'),@('2 / Three','0,666666666666667'),@('-2 / Three','-0,666666666666667'),
 @('100','100'),@('12345.678','12345,678'),@('0.1 + 0.2','0,3'),@('0.1 * Three','0,3'),
 @('100000000000000#','100000000000000'),@('123456789012345#','123456789012345'),@('999999999999999#','999999999999999'),
 @('1E+15','1E+15'),@('1.23456789012346E+15','1,23456789012346E+15'),@('1E+16','1E+16'),@('1.5E+20','1,5E+20'),@('1E+300','1E+300'),
 @('1.5E+15','1,5E+15'),@('150000000000000#','150000000000000'),
 @('0.001','0,001'),@('0.0001','0,0001'),@('0.00001','0,00001'),@('-0.00001','-0,00001'),@('0.000015','0,000015'),
 @('1.23456789012345E-05','1,23456789012345E-05'),@('1E-300','1E-300'),
 @('123456789.123456789','123456789,123457'),@('0.000123456789012345','1,23456789012345E-04'),
 @('1E+15 / Three','333333333333333'),@('1E+16 / Three','3,33333333333333E+15'),@('1 / (Three * 10)','3,33333333333333E-02'),
 @('0.0123456789012345','1,23456789012345E-02'),@('0.012345678901234','0,012345678901234'),
 @('4.94065645841247E-324','4,94065645841247E-324'),@('1.79769313486231E+308','1,79769313486231E+308'),
 @('9007199254740992#','9,00719925474099E+15'),@('1.005','1,005'),@('99999999999999.9','99999999999999,9'),
 @('0.99999999999999999','1'),
 # A sixteenth digit of five goes up.
 @('1125899906842625#','1,12589990684263E+15'),@('1125899906842635#','1,12589990684264E+15'),
 @('1125899906842645#','1,12589990684265E+15'),@('1125899906842615#','1,12589990684262E+15'),
 @('1000000000000005#','1,00000000000001E+15'),@('1000000000000015#','1,00000000000002E+15'))
$singles=@(
 @('0.1','0,1'),@('1 / Three','0,3333333'),@('0.5','0,5'),@('-0.25','-0,25'),@('123.456','123,456'),
 @('16777216','1,677722E+07'),@('10000000','1E+07'),@('1234567','1234567'),@('12345678','1,234568E+07'),@('100000000','1E+08'),
 @('0.000015','0,000015'),@('0.0001','0,0001'),@('0.00012345','1,2345E-04'),@('3.4E+38','3,4E+38'),
 @('16777215','1,677722E+07'),@('12345675','1,234568E+07'),@('12345685','1,234569E+07'),@('10000005','1,000001E+07'))

# The program writes one line for each value. A procedure holds twelve values at most, because a
# large procedure cannot be built unoptimized.
$lines=New-Object 'System.Collections.Generic.List[string]'
$lines.Add("' Writes a Double as the text an assignment to a String makes of it.")
$lines.Add('Private Sub D(ByVal Value As Double)')
$lines.Add('    Dim S As String')
$lines.Add('    S = Value')
$lines.Add('    Print #1, S')
$lines.Add('End Sub')
$lines.Add("' Writes a Single in the same way.")
$lines.Add('Private Sub G(ByVal Value As Single)')
$lines.Add('    Dim S As String')
$lines.Add('    S = Value')
$lines.Add('    Print #1, S')
$lines.Add('End Sub')
$calls=New-Object 'System.Collections.Generic.List[string]'
function Add-Parts([object[]]$Values,[string]$Letter,[string]$Kind){
 for($first=0;$first -lt $Values.Count;$first+=12){
  $name=$Letter+'Part'+([int]($first/12)+1)
  $lines.Add("' Some of the values.")
  $lines.Add('Private Sub '+$name+'()')
  $lines.Add('    Dim Three As '+$Kind)
  $lines.Add('    Three = 3')
  for($index=$first;$index -lt [Math]::Min($first+12,$Values.Count);$index++){$lines.Add('    '+$Letter+' '+$Values[$index][0])}
  $lines.Add('End Sub')
  $calls.Add('    '+$name)
 }
}
Add-Parts $doubles 'D' 'Double'
Add-Parts $singles 'G' 'Single'
$lines.Add("' The other places a number becomes text: joined to a text, in a Variant, printed, and written")
$lines.Add("' with Write #, which uses a full stop and no zero before it whatever the system's sign is.")
$lines.Add('Private Sub Places()')
$lines.Add('    Dim S As String')
$lines.Add('    Dim V As Variant')
$lines.Add('    Dim Half As Double')
$lines.Add('    Dim Quarter As Single')
$lines.Add('    Half = 0.5: Quarter = -0.25')
$lines.Add('    S = "a" & Half & "b" & Quarter')
$lines.Add('    Print #1, S')
$lines.Add('    V = 0.1 + 0.2: S = V')
$lines.Add('    Print #1, S')
$lines.Add('    V = Quarter: S = V')
$lines.Add('    Print #1, S')
$lines.Add('    Print #1, Half; Quarter; 1E+20')
$lines.Add('    Write #1, Half, Quarter, 1E+20, 1 / 3, 0.1')
$lines.Add('End Sub')
$lines.Add('Public Function Main() As Long')
$lines.Add('    Open "texts.txt" For Output As #1')
foreach($call in $calls){$lines.Add($call)}
$lines.Add('    Places')
$lines.Add('    Close #1')
$lines.Add('    Main = 42')
$lines.Add('End Function')

$sign=[Globalization.CultureInfo]::CurrentCulture.NumberFormat.NumberDecimalSeparator
$expected=New-Object 'System.Collections.Generic.List[string]'
foreach($value in ($doubles+$singles)){$expected.Add($value[1].Replace(',',$sign))}
$expected.Add(('a0,5b-0,25').Replace(',',$sign))
$expected.Add(('0,3').Replace(',',$sign))
$expected.Add(('-0,25').Replace(',',$sign))
$expected.Add((' 0,5 -0,25  1E+20 ').Replace(',',$sign))
$expected.Add('.5,-.25,1E+20,.333333333333333,.1')

foreach($level in @('0','2')){
 $folder=Join-Path $evidence ('texts-o'+$level);$null=New-Item -ItemType Directory -Path $folder
 [IO.File]::WriteAllText((Join-Path $folder 'Program.bas'),((@('Attribute VB_Name = "Program"')+$lines.ToArray()) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $folder 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$level+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 0) ('O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() $folder
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
 $got=[IO.File]::ReadAllLines((Join-Path $folder 'texts.txt'),$utf8)
 Require ($got.Count -eq $expected.Count) ('O'+$level+': '+$got.Count+' lines, expected '+$expected.Count+'.')
 $sources=@($doubles+$singles|ForEach-Object{$_[0]})+@('joined','Variant of a Double','Variant of a Single','Print #','Write #')
 for($index=0;$index -lt $expected.Count;$index++){
  Require ($got[$index] -ceq $expected[$index]) ('O'+$level+': '+$sources[$index]+' gave ['+$got[$index]+'], expected ['+$expected[$index]+'].')
 }
}
Write-Output "PASS $script:assertions assertions: a Double and a Single become the text Visual Basic 6 makes of them, with the decimal sign of the system ($sign): at most 15 and 7 digits, the last one rounded up from a half, and the exponent form where VB6 uses it; joined, in a Variant, with Print # and with Write #; evidence: $evidence"
