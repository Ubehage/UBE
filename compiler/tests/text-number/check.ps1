# Checks how a text becomes a number when it is given to a Double, a Long, a Boolean, a Single, an
# Integer and a Byte. The expected results are the ones Visual Basic 6 gave in a probe on a machine
# whose decimal sign is a comma and whose sign for grouping digits is a full stop. The texts are
# written here as on that machine; the gate replaces the two signs by those of the machine it runs
# on, so the same numbers are meant everywhere.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube text number '+[guid]::NewGuid())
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

# What Visual Basic 6 made of each text. A row is the text, then the result as a Double, a Long, a
# Boolean, a Single, an Integer and a Byte. E and a number is the error that was raised; T and F
# are True and False; a number is written as Str writes it. In the text, \e is the empty text and
# \u with four hexadecimal digits is that character.
$rows=@(
 '\e|E13|E13|E5|E13|E13|E13'
 '\u0020|E13|E13|E13|E13|E13|E13'
 '1,5|1.5|2|T|1.5|2|2'
 '1.5|15|15|T|15|15|15'
 '1.000,5|1000.5|1000|T|1000.5|1000|E6'
 '1,2,3|E13|E13|E13|E13|E13|E13'
 '1.,5|1.5|2|T|1.5|2|2'
 '1,.5|1.5|2|T|1.5|2|2'
 '1,5.5|1.55|2|T|1.55|2|2'
 '1..5|15|15|T|15|15|15'
 '1.000.000|1000000|1000000|T|1000000|E6|E6'
 '.|E13|E13|E13|E13|E13|E13'
 ',|E13|E13|E13|E13|E13|E13'
 '.5|E13|E13|E13|E13|E13|E13'
 ',5|.5|0|T|.5|0|0'
 '-.5|E13|E13|E13|E13|E13|E13'
 '-,5|-.5|0|T|-.5|0|0'
 '5.|5|5|T|5|5|5'
 '5,|5|5|T|5|5|5'
 '5.,|5|5|T|5|5|5'
 ',.5|E13|E13|E13|E13|E13|E13'
 '1.e3|1000|1000|T|1000|1000|E6'
 '1e3,5|E13|E13|E13|E13|E13|E13'
 '1e3.|E13|E13|E13|E13|E13|E13'
 '1e+|E13|E13|E13|E13|E13|E13'
 '1e|E13|E13|E13|E13|E13|E13'
 'e3|E13|E13|E13|E13|E13|E13'
 '1e 3|E13|E13|E13|E13|E13|E13'
 '1 e3|E13|E13|E13|E13|E13|E13'
 '1e3|1000|1000|T|1000|1000|E6'
 '1E+3|1000|1000|T|1000|1000|E6'
 '1E-3|.001|0|T|.001|0|0'
 '1d3|1000|1000|T|1000|1000|E6'
 '1D3|1000|1000|T|1000|1000|E6'
 '1d-2|.01|0|T|.01|0|0'
 '1e400|E6|E6|E6|E6|E6|E6'
 '1e-400|0|0|F|0|0|0'
 '1,5e2|150|150|T|150|150|150'
 '-5|-5|-5|T|-5|-5|E6'
 '- 5|-5|-5|T|-5|-5|E6'
 '+5|5|5|T|5|5|5'
 '+ 5|5|5|T|5|5|5'
 '5-|-5|-5|T|-5|-5|E6'
 '5 -|-5|-5|T|-5|-5|E6'
 '5+|5|5|T|5|5|5'
 '-5-|E13|E13|E13|E13|E13|E13'
 '--5|E13|E13|E13|E13|E13|E13'
 '+-5|E13|E13|E13|E13|E13|E13'
 '(5)|-5|-5|T|-5|-5|E6'
 '( 5 )|-5|-5|T|-5|-5|E6'
 '(5|E13|E13|E13|E13|E13|E13'
 '5)|E13|E13|E13|E13|E13|E13'
 '(-5)|E13|E13|E13|E13|E13|E13'
 '-(5)|E13|E13|E13|E13|E13|E13'
 '(5)-|E13|E13|E13|E13|E13|E13'
 '(1,5)|-1.5|-2|T|-1.5|-2|E6'
 '(1e3)|-1000|-1000|T|-1000|-1000|E6'
 '1e5-|-100000|-100000|T|-100000|E6|E6'
 '1e-5-|-.00001|0|T|-.00001|0|0'
 '5.-|-5|-5|T|-5|-5|E6'
 '&H10|16|16|T|16|16|16'
 '&h10|16|16|T|16|16|16'
 '&HFFFF|65535|65535|T|65535|-1|E6'
 '&HFFFFFFFF|-1|-1|T|-1|-1|E6'
 '&H7FFFFFFF|2147483647|2147483647|T|2.147484E+09|E6|E6'
 '&H80000000|-2147483648|-2147483648|T|-2.147484E+09|E6|E6'
 '&H|E13|E13|E13|E13|E13|E13'
 '-&H10|E13|E13|E13|E13|E13|E13'
 '&H10-|E13|E13|E13|E13|E13|E13'
 '&H10&|E13|E13|E13|E13|E13|E13'
 '&O17|15|15|T|15|15|15'
 '&o17|15|15|T|15|15|15'
 '&17|15|15|T|15|15|15'
 '&O|E13|E13|E13|E13|E13|E13'
 '&O8|E13|E13|E13|E13|E13|E13'
 '&8|E13|E13|E13|E13|E13|E13'
 '&O177777|65535|65535|T|65535|-1|E6'
 '&O37777777777|-1|-1|T|-1|-1|E6'
 '&H1,5|E13|E13|E13|E13|E13|E13'
 '&H1G|E13|E13|E13|E13|E13|E13'
 '\u0020&H10|16|16|T|16|16|16'
 '&H 10|E13|E13|E13|E13|E13|E13'
 '&H1e|30|30|T|30|30|30'
 '&H8000|32768|32768|T|32768|-32768|E6'
 '&H7FFF|32767|32767|T|32767|32767|E6'
 '&H10000|65536|65536|T|65536|E6|E6'
 '&HFFFF8000|-32768|-32768|T|-32768|-32768|E6'
 '&H0000FFFF|65535|65535|T|65535|-1|E6'
 '&H00FFFFFFFF|-1|-1|T|-1|-1|E6'
 '&HFF|255|255|T|255|255|255'
 '&H0|0|0|F|0|0|0'
 '\u000912|12|12|T|12|12|12'
 '12\u0009|12|12|T|12|12|12'
 '\u00A012|12|12|T|12|12|12'
 '12\u00A0|12|12|T|12|12|12'
 '\u300012|12|12|T|12|12|12'
 '1_0|E13|E13|E13|E13|E13|E13'
 '\uFF11\uFF12|E13|E13|E13|E13|E13|E13'
 'Infinity|E13|E13|E13|E13|E13|E13'
 'NaN|E13|E13|E13|E13|E13|E13'
 'True|E13|E13|T|E13|E13|E13'
 '#TRUE#|E13|E13|T|E13|E13|E13'
 '5!|E13|E13|E13|E13|E13|E13'
 '5#|E13|E13|E13|E13|E13|E13'
 '5&|E13|E13|E13|E13|E13|E13'
 '5%|E13|E13|E13|E13|E13|E13'
 '$5|E13|E13|E13|E13|E13|E13'
 'abc|E13|E13|E13|E13|E13|E13'
 '12abc|E13|E13|E13|E13|E13|E13'
 '0x10|E13|E13|E13|E13|E13|E13'
 '2,5|2.5|2|T|2.5|2|2'
 '0,5|.5|0|T|.5|0|0'
 '3,5|3.5|4|T|3.5|4|4'
 '-0,5|-.5|0|T|-.5|0|0'
 '-2,5|-2.5|-2|T|-2.5|-2|E6'
 '2,5000000000000001|2.5|3|T|2.5|3|3'
 '2,4999999999999999999999|2.5|2|T|2.5|2|2'
 '2147483647,4|2147483647.4|2147483647|T|2.147484E+09|E6|E6'
 '2147483647,5|2147483647.5|E6|T|2.147484E+09|E6|E6'
 '2147483648|2147483648|E6|T|2.147484E+09|E6|E6'
 '-2147483648,5|-2147483648.5|-2147483648|T|-2.147484E+09|E6|E6'
 '-2147483648,51|-2147483648.51|E6|T|-2.147484E+09|E6|E6'
 '32767,5|32767.5|32768|T|32767.5|E6|E6'
 '-32768,5|-32768.5|-32768|T|-32768.5|-32768|E6'
 '255,4|255.4|255|T|255.4|255|255'
 '255,5|255.5|256|T|255.5|256|E6'
 '-0,6|-.6|-1|T|-.6|-1|E6'
 '256|256|256|T|256|256|E6'
 '1e9|1000000000|1000000000|T|1E+09|E6|E6'
 '1e10|10000000000|E6|T|1E+10|E6|E6'
 '25e-1|2.5|2|T|2.5|2|2'
 '99999999999|99999999999|E6|T|1E+11|E6|E6'
 '1e39|1E+39|E6|T|E6|E6|E6'
 '3,4028235e38|3.4028235E+38|E6|T|3.402823E+38|E6|E6'
 '3,4028236e38|3.4028236E+38|E6|T|E6|E6|E6'
 '1e-46|1E-46|0|T|0|0|0'
 '0,1|.1|0|T|.1|0|0'
 '0,3|.3|0|T|.3|0|0'
 '9007199254740993|9.00719925474099E+15|E6|T|9.007199E+15|E6|E6'
 '9007199254740995|9.007199254741E+15|E6|T|9.007199E+15|E6|E6'
 '1,0000000000000002|1|1|T|1|1|1'
 '123456789012345678901234567890|1.23456789012346E+29|E6|T|1.234568E+29|E6|E6'
 '1,7976931348623157e308|1.79769313486232E+308|E6|T|E6|E6|E6'
 '1,7976931348623158e308|1.79769313486232E+308|E6|T|E6|E6|E6'
 '1,7976931348623159e308|E6|E6|E6|E6|E6|E6'
 '4,9e-324|4.94065645841247E-324|0|T|0|0|0'
 '2,4e-324|0|0|F|0|0|0'
 '2,5e-324|4.94065645841247E-324|0|T|0|0|0'
 '000012|12|12|T|12|12|12'
 '0012,50|12.5|12|T|12.5|12|12'
 '-|E13|E13|E13|E13|E13|E13'
 '+|E13|E13|E13|E13|E13|E13'
 '()|E13|E13|E13|E13|E13|E13'
 '-0|0|0|F|0|0|0'
 '0|0|0|F|0|0|0'
 '0,0|0|0|F|0|0|0'
 '0e5|0|0|F|0|0|0'
 '0,0000001|.0000001|0|T|.0000001|0|0'
 'true|E13|E13|T|E13|E13|E13'
 'TRUE|E13|E13|T|E13|E13|E13'
 'tRuE|E13|E13|T|E13|E13|E13'
 '\u0020True|E13|E13|E13|E13|E13|E13'
 'True\u0020|E13|E13|E13|E13|E13|E13'
 '#true#|E13|E13|E13|E13|E13|E13'
 '#TRUE|E13|E13|E13|E13|E13|E13'
 '#FALSE#|E13|E13|F|E13|E13|E13'
 '#False#|E13|E13|E13|E13|E13|E13'
 'False|E13|E13|F|E13|E13|E13'
 'false|E13|E13|F|E13|E13|E13'
 'yes|E13|E13|E13|E13|E13|E13'
 '-1|-1|-1|T|-1|-1|E6'
 '1|1|1|T|1|1|1'
 '1.2.3|123|123|T|123|123|123'
 '1.23,4.5|123.45|123|T|123.45|123|123'
 '1 2|E13|E13|E13|E13|E13|E13'
)

# Texts whose result Visual Basic 6 cannot give, because it has no LongLong, or gives differently
# (README.md says where). A row is the text and the result as a LongLong, a Long and a Double.
$wide=@(
 '&HFFFFFFFF|-1|-1|-1'
 '&HFFFFFFFFFF|1099511627775|E6|1099511627775'
 '&HFFFFFFFFFFFFFFFF|-1|E6|-1'
 '&H8000000000000000|-9223372036854775808|E6|-9.22337203685478E+18'
 '&H10000000000000000|E6|E6|E6'
 '9223372036854775807|9223372036854775807|E6|9.22337203685478E+18'
 '9223372036854775807,5|E6|E6|9.22337203685478E+18'
 '-9223372036854775808,5|-9223372036854775808|E6|-9.22337203685478E+18'
 '4294967296|4294967296|E6|4294967296'
)

$format=[Globalization.CultureInfo]::CurrentCulture.NumberFormat
$decimal=$format.NumberDecimalSeparator
$group=$format.NumberGroupSeparator
# The text of a row as it is written on this machine.
function Written([string]$Text){
 if($Text -ceq '\e'){return ''}
 $plain=[regex]::Replace($Text,'\\u([0-9A-F]{4})',{param($m)[string][char][Convert]::ToInt32($m.Groups[1].Value,16)})
 $builder=New-Object Text.StringBuilder
 foreach($c in $plain.ToCharArray()){if($c -eq ','){$null=$builder.Append($decimal)}elseif($c -eq '.'){$null=$builder.Append($group)}else{$null=$builder.Append($c)}}
 $builder.ToString()
}
# A number that Str wrote, as an assignment to a String writes it on this machine.
function Shown([string]$Value){
 if($Value.StartsWith('E')){return $Value}
 ([regex]::Replace($Value,'^(-?)\.','${1}0.')).Replace('.',$decimal)
}

$lines=New-Object 'System.Collections.Generic.List[string]'
foreach($kind in @(@('AsDouble','Double'),@('AsLong','Long'),@('AsSingle','Single'),@('AsInteger','Integer'),@('AsByte','Byte'),@('AsLongLong','LongLong'))){
 $lines.Add("' Gives a text to a "+$kind[1]+' and writes the number, or E and the number of the error.')
 $lines.Add('Private Sub '+$kind[0]+'(ByVal Written As String)')
 $lines.Add('    Dim Value As '+$kind[1])
 $lines.Add('    Dim Shown As String')
 $lines.Add('    On Error GoTo Failed')
 $lines.Add('    Value = Written')
 $lines.Add('    Shown = Value')
 $lines.Add('    Print #1, Shown')
 $lines.Add('    Exit Sub')
 $lines.Add('Failed:')
 $lines.Add('    Shown = Err.Number')
 $lines.Add('    Print #1, "E" & Shown')
 $lines.Add('End Sub')
}
$lines.Add("' Gives a text to a Boolean and writes T or F, or E and the number of the error.")
$lines.Add('Private Sub AsBoolean(ByVal Written As String)')
$lines.Add('    Dim Value As Boolean')
$lines.Add('    Dim Shown As String')
$lines.Add('    On Error GoTo Failed')
$lines.Add('    Value = Written')
$lines.Add('    Shown = "F"')
$lines.Add('    If Value Then Shown = "T"')
$lines.Add('    Print #1, Shown')
$lines.Add('    Exit Sub')
$lines.Add('Failed:')
$lines.Add('    Shown = Err.Number')
$lines.Add('    Print #1, "E" & Shown')
$lines.Add('End Sub')
$lines.Add("' Gives one text to each kind of variable Visual Basic 6 has.")
$lines.Add('Private Sub T(ByVal Written As String)')
foreach($name in @('AsDouble','AsLong','AsBoolean','AsSingle','AsInteger','AsByte')){$lines.Add('    '+$name+' Written')}
$lines.Add('End Sub')
$lines.Add("' Gives one text to a LongLong, a Long and a Double.")
$lines.Add('Private Sub W(ByVal Written As String)')
foreach($name in @('AsLongLong','AsLong','AsDouble')){$lines.Add('    '+$name+' Written')}
$lines.Add('End Sub')
$lines.Add("' Doubles a number; the caller gives it a text.")
$lines.Add('Private Function Twice(ByVal Value As Long) As Long')
$lines.Add('    Twice = Value * 2')
$lines.Add('End Function')

# A procedure holds twelve texts at most, because a large procedure cannot be built unoptimized.
$calls=New-Object 'System.Collections.Generic.List[string]'
$expected=New-Object 'System.Collections.Generic.List[string]'
$sources=New-Object 'System.Collections.Generic.List[string]'
function Add-Parts([string[]]$Table,[string]$Letter,[string[]]$Kinds){
 for($first=0;$first -lt $Table.Count;$first+=12){
  $name=$Letter+'Part'+([int]($first/12)+1)
  $lines.Add("' Some of the texts.")
  $lines.Add('Private Sub '+$name+'()')
  for($index=$first;$index -lt [Math]::Min($first+12,$Table.Count);$index++){
   $fields=$Table[$index].Split('|')
   $lines.Add('    '+$Letter+' "'+(Written $fields[0])+'"')
   for($kind=0;$kind -lt $Kinds.Count;$kind++){
    $value=$fields[$kind+1]
    if($Kinds[$kind] -eq 'Double' -or $Kinds[$kind] -eq 'Single'){$value=Shown $value}
    $expected.Add($value);$sources.Add('['+$fields[0]+'] as a '+$Kinds[$kind])
   }
  }
  $lines.Add('End Sub')
  $calls.Add('    '+$name)
 }
}
Add-Parts $rows 'T' @('Double','Long','Boolean','Single','Integer','Byte')
Add-Parts $wide 'W' @('LongLong','Long','Double')

# The other places a text becomes a number: a text written in the program itself, which is read
# when the program runs and not when it is built; a text in a Variant; and a text given to a
# procedure that takes a number.
$lines.Add("' The other places a text becomes a number.")
$lines.Add('Private Sub Places()')
$lines.Add('    Dim D As Double')
$lines.Add('    Dim L As Long')
$lines.Add('    Dim B As Boolean')
$lines.Add('    Dim V As Variant')
$lines.Add('    Dim S As String')
$lines.Add('    On Error GoTo Failed')
$lines.Add('    D = "'+(Written '1.000,5')+'"')
$lines.Add('    S = D')
$lines.Add('    Print #1, S')
$lines.Add('    L = "&HFF"')
$lines.Add('    S = L')
$lines.Add('    Print #1, S')
$lines.Add('    B = "tRuE"')
$lines.Add('    S = "F"')
$lines.Add('    If B Then S = "T"')
$lines.Add('    Print #1, S')
$lines.Add('    V = "'+(Written '2,5')+'"')
$lines.Add('    L = V')
$lines.Add('    S = L')
$lines.Add('    Print #1, S')
$lines.Add('    S = Twice("21")')
$lines.Add('    Print #1, S')
$lines.Add('    L = 7')
$lines.Add('    L = "abc"')
$lines.Add('    Print #1, "not reached"')
$lines.Add('    Exit Sub')
$lines.Add('Failed:')
$lines.Add('    S = Err.Number')
$lines.Add('    Print #1, "E" & S')
$lines.Add('    S = L')
$lines.Add('    Print #1, S')
$lines.Add('End Sub')
foreach($value in @((Shown '1000.5'),'255','T','2','42','E13','7')){$expected.Add($value)}
foreach($source in @('a Double from a text in the program','a Long from a text in the program','a Boolean from a text in the program','a Long from a text in a Variant','a text given to a Long parameter','a text in the program that is no number','the Long that kept its value')){$sources.Add($source)}
$lines.Add('Public Function Main() As Long')
$lines.Add('    Open "numbers.txt" For Output As #1')
foreach($call in $calls){$lines.Add($call)}
$lines.Add('    Places')
$lines.Add('    Close #1')
$lines.Add('    Main = 42')
$lines.Add('End Function')

foreach($level in @('0','2')){
 $folder=Join-Path $evidence ('numbers-o'+$level);$null=New-Item -ItemType Directory -Path $folder
 [IO.File]::WriteAllText((Join-Path $folder 'Program.bas'),((@('Attribute VB_Name = "Program"')+$lines.ToArray()) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $folder 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$level+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 0) ('O'+$level+' did not build: '+$result.Error)
 $result=Run $output @() $folder
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
 $got=[IO.File]::ReadAllLines((Join-Path $folder 'numbers.txt'),$utf8)
 Require ($got.Count -eq $expected.Count) ('O'+$level+': '+$got.Count+' lines, expected '+$expected.Count+'.')
 for($index=0;$index -lt $expected.Count;$index++){
  Require ($got[$index] -ceq $expected[$index]) ('O'+$level+': '+$sources[$index]+' gave ['+$got[$index]+'], expected ['+$expected[$index]+'].')
 }
}
Write-Output "PASS $script:assertions assertions: $($rows.Count) texts become a Double, a Long, a Boolean, a Single, an Integer and a Byte as Visual Basic 6 makes them, with the decimal sign ($decimal) and the grouping sign ($group) of the system: signs before, after and as parentheses, exponents, &H and &O, rounding to the even whole number, and the errors 13, 6 and 5; $($wide.Count) more as a LongLong; a text in the program is read when the program runs; evidence: $evidence"
