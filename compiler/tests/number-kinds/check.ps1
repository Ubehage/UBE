# Checks the kind of a number written in a program and the kind of the result of each operator on
# each kind of number. The expected results are the ones Visual Basic 6 gave in a probe that
# assigned the same expressions to a Variant and reported its kind and value.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube number kinds '+[guid]::NewGuid())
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

# The variables every expression may use, and the values they hold.
$variables=@('b As Byte','c As Byte','i As Integer','j As Integer','m As Integer','l As Long','n As Long','s As Single','d As Double','big As Double','f As Boolean','g As Boolean','w As LongLong','x As LongLong','t As String','u As String')
$values='b = 200: c = 100: i = 30000: j = 7: m = -32768: l = 100000: n = -2147483647 - 1: s = 2.5: d = 7.5: big = 3000000000#: f = True: g = False: w = 5000000000&&: x = 9223372036854775807&&: t = "12": u = "5"'

# What Visual Basic 6 made of each expression: the kind of the result, a bar and the value as Str
# writes it without its leading space, or E and the number of the error. A Boolean is -1 or 0.
$rows=@(
 '0 => Integer|0',
 '1 => Integer|1',
 '32767 => Integer|32767',
 '32768 => Long|32768',
 '-32768 => Long|-32768',
 '-32769 => Long|-32769',
 '2147483647 => Long|2147483647',
 '2147483648 => Double|2147483648',
 '-2147483648 => Double|-2147483648',
 '-2147483649 => Double|-2147483649',
 '1% => Integer|1',
 '1& => Long|1',
 '1! => Single|1',
 '1# => Double|1',
 '1.5 => Double|1.5',
 '1E3 => Double|1000',
 '&HFF => Integer|255',
 '&H7FFF => Integer|32767',
 '&H8000 => Integer|-32768',
 '&HFFFF => Integer|-1',
 '&H0000FFFF => Integer|-1',
 '&H10000 => Long|65536',
 '&H80000000 => Long|-2147483648',
 '&HFFFFFFFF => Long|-1',
 '&HFFFF& => Long|65535',
 '&HFF% => Integer|255',
 '&HFFFFFFFF& => Long|-1',
 '&O17 => Integer|15',
 '&O177777 => Integer|-1',
 '&O200000 => Long|65536',
 '&O37777777777 => Long|-1',
 '&O17& => Long|15',
 '-32768 - 1 => Long|-32769',
 '30000 + 30000& => Long|60000',
 '10 / 4 => Double|2.5',
 '2 ^ 3 => Double|8',
 '7.5 \ 2 => Long|4',
 '7.5 Mod 2 => Long|0',
 '8.5 \ 2 => Long|4',
 '1 = 1 => Boolean|-1',
 '1 And 3 => Integer|1',
 '1& And 3 => Long|1',
 'Not 1 => Integer|-2',
 'Not 1& => Long|-2',
 '-1 => Integer|-1',
 '- 1& => Long|-1',
 'b / c => Double|2',
 'Not b => Byte|55',
 'b And c => Byte|64',
 'b Or c => Byte|236',
 'b + l => Long|100200',
 'b And i => Integer|0',
 'b = c => Boolean|0',
 'i + l => Long|130000',
 'i + s => Single|30002.5',
 'i + d => Double|30007.5',
 'l + s => Double|100002.5',
 'l * s => Double|250000',
 'l + d => Double|100007.5',
 's + s => Single|5',
 's + d => Double|10',
 's * 2 => Single|5',
 's / s => Single|1',
 's / i => Single|8.333333E-05',
 's / j => Single|.3571429',
 's / l => Double|.000025',
 's / b => Single|.0125',
 's / d => Double|.333333333333333',
 'i / j => Double|4285.71428571429',
 'b / b => Double|1',
 'l / l => Double|1',
 's ^ 2 => Double|6.25',
 'j ^ 2 => Double|49',
 's \ 2 => Long|1',
 'd \ 2 => Long|4',
 'd Mod 2 => Long|0',
 's Mod 2 => Long|0',
 'big \ 2 => E6',
 'l \ j => Long|14285',
 'j \ l => Long|0',
 'l Mod j => Long|5',
 '-n => E6',
 'Not i => Integer|-30001',
 'Not l => Long|-100001',
 'i And l => Long|1056',
 'l ^ 2 => Double|10000000000',
 '2 ^ 0.5 => Double|1.4142135623731',
 '0 / 1 => Double|0'
)

# What Visual Basic 6 made of a Boolean and of a text beside a number, of Xor, Eqv and Imp, of And, Or
# and Not on a value with a fraction, and of an octal number written without O. Asked on 2026-12-04
# with t = "12" and u = "5".
$mixed=@(
 '&17 => Integer|15',
 '&7 => Integer|7',
 '&0 => Integer|0',
 '&177777 => Integer|-1',
 '&200000 => Long|65536',
 '&17& => Long|15',
 '&17% => Integer|15',
 '+f => Boolean|-1',
 'f / g => E11',
 'f / 2 => Double|-.5',
 'f ^ 2 => Double|1',
 'f + l => Long|99999',
 'f + s => Single|1.5',
 'f + d => Double|6.5',
 'f And i => Integer|30000',
 'f And b => Integer|200',
 'f Or b => Integer|-1',
 'f Or 1& => Long|-1',
 'f And g => Boolean|0',
 'f Or g => Boolean|-1',
 'f And 1.5 => Long|2',
 'f < g => Boolean|-1',
 'f > g => Boolean|0',
 'f = 1 => Boolean|0',
 'f = -1 => Boolean|-1',
 'f < i => Boolean|-1',
 'f = g => Boolean|0',
 'b Xor c => Byte|172',
 'i Xor l => Long|127888',
 'i Xor j => Integer|30007',
 'f Xor g => Boolean|-1',
 'f Xor f => Boolean|0',
 'f Xor 1 => Integer|-2',
 '1 Xor 3 => Integer|2',
 'f Eqv g => Boolean|0',
 'b Eqv c => Byte|83',
 'i Eqv l => Long|-127889',
 'i Eqv j => Integer|-30008',
 'b Imp c => Byte|119',
 'i Imp l => Long|-28945',
 'f Imp g => Boolean|0',
 'g Imp f => Boolean|-1',
 'i Imp f => Integer|-1',
 '1.5 And 3 => Long|2',
 '2.5 And 3 => Long|2',
 '3.5 And 7 => Long|4',
 's Or 1 => Long|3',
 'd Xor 1 => Long|9',
 'd And s => Long|0',
 'Not 1.5 => Long|-3',
 'Not s => Long|-3',
 'Not d => Long|-9',
 'big And 1 => E6',
 'Not big => E6',
 '1 Or 2 Xor 3 => Integer|0',
 '1 Xor 2 And 3 => Integer|3',
 '5 Xor 2 Or 4 => Integer|3',
 '1 Eqv 2 Xor 3 => Integer|-1',
 '1 Imp 2 Eqv 3 => Integer|-2',
 '0 Imp 0 Imp 0 => Integer|0',
 '1 Xor 2 Xor 4 => Integer|7',
 'Not 1 Xor 1 => Integer|-1',
 '1 Xor 2 = 2 => Integer|-2',
 '"5" + 5 => Double|10',
 '"5" & 5 => String|55',
 '"5" + "5" => String|55',
 '"5" * "5" => Double|25',
 '"5" * 2 => Double|10',
 '"5" + 2.5 => Double|7.5',
 '"5" - "3" => Double|2',
 '"a" + 5 => E13',
 '"a" * 2 => E13',
 't + i => Double|30012',
 't * i => Double|360000',
 't + s => Double|14.5',
 't & i => String|1230000',
 'i + t => Double|30012',
 'i - t => Double|29988',
 'i \ t => Long|2500',
 'i / t => Double|2500',
 'i Mod t => Long|0',
 't ^ 2 => Double|144',
 't - u => Double|7',
 't * u => Double|60',
 't / u => Double|2.4',
 't \ u => Long|2',
 't Mod u => Long|2',
 't + u => String|125',
 '-t => Double|-12',
 '+t => String|12',
 'Not t => Long|-13',
 'b + t => Double|212',
 'f + t => Double|11',
 't + f => Double|11',
 'f & t => String|True12',
 't And 3 => Long|0',
 't Or i => Long|30012',
 't Xor u => Long|9',
 't And u => Long|4',
 't = 12 => Boolean|-1',
 't = i => Boolean|0',
 't < i => Boolean|-1',
 't > 5 => Boolean|-1',
 't = u => Boolean|0',
 't < u => Boolean|-1',
 't = f => Boolean|-1',
 'i = t => Boolean|0',
 '"12" = 12 => Boolean|-1',
 '"abc" = 5 => E13',
 't + 1& => Double|13',
 't + 1! => Double|13',
 't \ 5 => Long|2',
 'u \ 2.5 => Long|2',
 'f + "x" => E13',
 '"True" = f => Boolean|-1',
 '"x" = f => E13',
 't <> f => Boolean|0',
 't < f => Boolean|0',
 '+b => Byte|200',
 '+i => Integer|30000',
 '+s => Single|2.5',
 'f Mod 2& => Long|-1',
 'f Mod 2.5 => Long|-1',
 'l Mod f => Long|0',
 'kb Eqv kb => Byte|255',
 'kb Imp kb => Byte|255',
 'kb Xor kb => Byte|0',
 'Not kb => Byte|55'
)

# What Visual Basic 6 does not have: a LongLong, and a pattern of more than 32 bits after &H or &O.
$wide=@(
 '1&& => LongLong|1',
 '&HFF&& => LongLong|255',
 '&H100000000 => LongLong|4294967296',
 '&HFFFFFFFFFFFFFFFF => LongLong|-1',
 '&H8000000000000000 => LongLong|-9223372036854775808',
 '&O1777777777777777777777 => LongLong|-1',
 '&O40000000000 => LongLong|4294967296',
 '-9223372036854775808&& => LongLong|-9223372036854775808',
 'w + i => LongLong|5000030000',
 'i + w => LongLong|5000030000',
 'w + b => LongLong|5000000200',
 'w * l => LongLong|500000000000000',
 'w + s => Double|5000000002.5',
 's + w => Double|5000000002.5',
 'w + d => Double|5000000007.5',
 'w / 2 => Double|2500000000',
 'w \ 2 => LongLong|2500000000',
 'w Mod 7 => LongLong|2',
 'd \ w => LongLong|0',
 'w \ d => LongLong|625000000',
 'w And i => LongLong|28672',
 '-w => LongLong|-5000000000',
 'Not w => LongLong|-5000000001',
 'w = w => Boolean|-1',
 'x + 1 => E6',
 'x * 2 => E6',
 '-x - 2 => E6'
)

# Whole numbers are added, subtracted, multiplied and divided as a Long at least. Visual Basic 6 works
# on two Bytes as a Byte and on two Integers as an Integer; the comment gives what it does.
$long=@(
 'i * 1000 => Long|30000000',
 'm - 1 => Long|-32769',
 'i Mod 7 => Long|5',
 '10 \ 4 => Long|2',
 '10 Mod 4 => Long|2',
 'b + b => Long|400',
 'c + c => Long|200',
 'c - b => Long|-100',
 'b - c => Long|100',
 'b * c => Long|20000',
 'c * c => Long|10000',
 'b \ c => Long|2',
 'b Mod c => Long|0',
 '-b => Long|-200',
 '-c => Long|-100',
 'b + i => Long|30200',
 'b + 1 => Long|201',
 'i + i => Long|60000',
 'j + j => Long|14',
 'i * 2 => Long|60000',
 'j * 2 => Long|14',
 'j \ j => Long|1',
 'j Mod j => Long|0',
 'b \ j => Long|28',
 '-m => Long|32768',
 # A Boolean in arithmetic is an Integer in Visual Basic 6, and so a Long here.
 'f + f => Long|-2',
 'f + 1 => Long|0',
 'f - g => Long|-1',
 '-f => Long|1',
 'f * 2 => Long|-2',
 'f * f => Long|1',
 'f \ f => Long|1',
 'f \ 2 => Long|0',
 'f \ 3 => Long|0',
 'b + f => Long|199',
 'b * f => Long|-200',
 'b - f => Long|201',
 'b \ f => Long|-200',
 'f - b => Long|-201',
 'b Mod f => Long|0',
 'f Mod 3 => Long|-1',
 'f Mod i => Long|-1',
 # Visual Basic 6 gives 1 and 255 for these two, and for CInt(f) Mod 2 too, although True Mod 2,
 # -1 Mod 2 and f Mod 2& are -1: its Mod of an Integer variable by a power of two is wrong below zero.
 'f Mod 2 => Long|-1',
 'f Mod 256 => Long|-1'
)

# Numbers written in the program whose result does not fit their kind: the result has the next
# wider kind that holds it. Visual Basic 6 builds these and raises error 6 when the statement runs.
$widened=@(
 '30000 + 30000 => Long|60000',
 '200 * 200 => Long|40000',
 '32767 + 1 => Long|32768',
 '-30000 - 30000 => Long|-60000',
 '100 * 1000 => Long|100000',
 '2147483647 + 1 => LongLong|2147483648',
 '&HFFFF& * 65536 => LongLong|4294901760',
 '100000 * 100000 => LongLong|10000000000',
 '-&H8000 => Long|32768',
 '-&H80000000 => LongLong|2147483648',
 '&H8000 \ -1 => Long|32768',
 '3000000000# \ 2 => LongLong|1500000000',
 '3000000000# And 1 => LongLong|0',
 'Not 3000000000# => LongLong|-3000000001',
 '7 \ 3000000000# => LongLong|0',
 '30000 + 30000 + i => Long|90000',
 'ki + ki => Long|60000',
 'kl => Long|60000',
 '100 + 100 => Long|200',
 '3E+38! * 10! => Double|3.00000000549776E+39'
)

# What the compiler refuses to build because the two numbers are written in the program and their
# result cannot be: Visual Basic 6 builds these and raises the error when the statement runs.
$refused=@(
 @('9223372036854775807&& + 1','11/25'),
 @('-9223372036854775807&& - 2','11/25'),
 @('4611686018427387904&& * 2','11/25'),
 @('1E+308 * 10','11/25'),
 @('i \ 0','11/25'),
 @('i / 0','11/25'),
 @('i Mod 0','11/25'),
 @('d / 0','11/25'),
 @('0 / 0','11/25'),
 @('&H10000%','11/20'),
 @('&H100000000&','11/20'),
 @('&H10000000000000000','11/20'),
 @('32768%','11/20'),
 @('2147483648&','11/20')
)

# A program that assigns each expression to a Variant and writes its kind and value.
function Program([string[]]$Expressions){
 $lines=New-Object 'System.Collections.Generic.List[string]'
 $lines.Add('Attribute VB_Name = "Program"')
 foreach($variable in $variables){$lines.Add('Private '+$variable)}
 $lines.Add('Private Const kb As Byte = 200')
 $lines.Add('Private Const ki As Integer = 30000')
 $lines.Add('Private Const kl As Long = 30000 + 30000')
 foreach($line in @'
' The kind of a result and its value.
Private Function Shown(ByVal Result As Variant) As String
    Dim Kind As Long
    Dim Flag As Boolean
    Dim Words As String
    Kind = VarType(Result)
    If Kind = 11 Then
        Flag = Result
        Shown = "Boolean|0"
        If Flag Then Shown = "Boolean|-1"
    ElseIf Kind = 8 Then
        Words = Result
        Shown = "String|" & Words
    Else
        Words = "Kind" & Str(Kind)
        If Kind = 2 Then Words = "Integer"
        If Kind = 3 Then Words = "Long"
        If Kind = 4 Then Words = "Single"
        If Kind = 5 Then Words = "Double"
        If Kind = 17 Then Words = "Byte"
        If Kind = 20 Then Words = "LongLong"
        Shown = Words & "|" & Str(Result)
    End If
End Function
'@ -split "`r?`n"){$lines.Add($line)}
 $number=0
 foreach($expression in $Expressions){
  $number++
  $lines.Add("' One expression: its result, or E and the number of the error.")
  $lines.Add("Private Function E$number() As String")
  $lines.Add('    Dim R As Variant')
  $lines.Add('    Dim Number As String')
  $lines.Add('    On Error GoTo Failed')
  $lines.Add("    R = $expression")
  $lines.Add("    E$number = Shown(R)")
  $lines.Add('    Exit Function')
  $lines.Add('Failed:')
  $lines.Add('    Number = Err.Number')
  $lines.Add("    E$number = ""E"" & Number")
  $lines.Add('End Function')
 }
 # A procedure holds twelve expressions at most, because a large procedure cannot be built unoptimized.
 for($first=1;$first -le $number;$first+=12){
  $lines.Add("' Some of the expressions.")
  $lines.Add("Private Sub Part$first()")
  for($index=$first;$index -le [Math]::Min($first+11,$number);$index++){$lines.Add("    Print #1, E$index()")}
  $lines.Add('End Sub')
 }
 $lines.Add('Public Function Main() As Long')
 $lines.Add('    '+$values)
 $lines.Add('    Open "results.txt" For Output As #1')
 for($first=1;$first -le $number;$first+=12){$lines.Add("    Part$first")}
 $lines.Add('    Close #1')
 $lines.Add('    Main = 42')
 $lines.Add('End Function')
 (($lines.ToArray()) -join "`r`n")+"`r`n"
}
function Build([string]$Name,[string]$Level,[string[]]$Expressions){
 $folder=Join-Path $evidence $Name;$null=New-Item -ItemType Directory -Path $folder
 [IO.File]::WriteAllText((Join-Path $folder 'Program.bas'),(Program $Expressions),$utf8)
 $manifest=Join-Path $folder 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$Level+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 $result=Run $CompilerExe @('--build',$manifest,(Join-Path $folder 'Probe.exe'),'--clang',$Clang) $folder 180000
 [pscustomobject]@{Folder=$folder;Exit=$result.Exit;Text=($result.Error+$result.Out)}
}

$all=@($rows)+@($mixed)+@($wide)+@($long)+@($widened)
$expressions=@($all|ForEach-Object{$_.Substring(0,$_.IndexOf(' => '))})
foreach($level in @('0','2')){
 $built=Build ('kinds-o'+$level) $level $expressions
 Require ($built.Exit -eq 0) ('O'+$level+' did not build: '+$built.Text)
 $result=Run (Join-Path $built.Folder 'Probe.exe') @() $built.Folder
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
 $got=[IO.File]::ReadAllLines((Join-Path $built.Folder 'results.txt'),$utf8)
 Require ($got.Count -eq $all.Count) ('O'+$level+': '+$got.Count+' lines, expected '+$all.Count+'.')
 for($index=0;$index -lt $all.Count;$index++){
  $want=$all[$index].Substring($all[$index].IndexOf(' => ')+4)
  $have=$got[$index] -replace '\| ','|'
  Require ($have -ceq $want) ('O'+$level+': ['+$expressions[$index]+'] gave ['+$have+'], expected ['+$want+'].')
 }
}
$number=0
foreach($case in $refused){
 $number++
 $built=Build ('refused-'+$number) '0' @($case[0])
 Require ($built.Exit -ne 0) ('['+$case[0]+'] was built.')
 Require ($built.Text -match ('\(operation/code/reason 0/'+[regex]::Escape($case[1])+'\)')) ('['+$case[0]+'] was refused with ['+$built.Text.Trim()+'], expected 0/'+$case[1]+'.')
 Require ($built.Text -match 'Program\.bas:\d+:\d+') ('['+$case[0]+'] was refused without a place: '+$built.Text.Trim())
}
Write-Output "PASS $script:assertions assertions: $($rows.Count) expressions have the kind and the value Visual Basic 6 gives them, unoptimized and optimized: numbers written with and without a type character, with &H and &O, and every operator on a Byte, an Integer, a Long, a Single and a Double; $($mixed.Count) more with a Boolean or a text beside a number, with Xor, Eqv and Imp, with And, Or and Not on a value with a fraction and with an octal number written without O; $($wide.Count) more with a LongLong; $($long.Count) on a Byte or an Integer are worked out as a Long; $($widened.Count) whose result has a wider kind than its numbers; $($refused.Count) that cannot have a result are refused; evidence: $evidence"
