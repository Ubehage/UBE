# Checks the conversion functions of UBECore's module Conversion: CBool, CByte, CInt, CLng, CSng,
# CDbl, CStr, CVar, Hex, Oct, Str, Val, Int and Fix. The expected results are the ones Visual
# Basic 6 gave in a probe that handed the same values to the same functions, on a machine whose
# decimal sign is a comma and whose sign for grouping digits is a full stop.
param(
 [Parameter(Mandatory=$true)][string]$CompilerExe,
 [string]$Clang='C:\Program Files\LLVM\bin\clang.exe'
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$utf8=New-Object Text.UTF8Encoding($false,$true)
$evidence=Join-Path ([IO.Path]::GetTempPath()) ('ube conversion functions '+[guid]::NewGuid())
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

# What Visual Basic 6 made of each value. A row is the kind of the value (I Integer, L Long, Y Byte,
# B Boolean, E a Variant that holds nothing, G Single, D Double, S String), the value, and then
# the result of each function in the order of $functions. A result is E and the number of the
# error that was raised, T or F for True and False, a text between quotation marks, or the kind
# of the number, a colon and the number as Str writes it. In a text, \e is the empty text and \u
# with four hexadecimal digits is that character.
$functions=@('CBool','CByte','CInt','CLng','CSng','CDbl','CStr','CVar','Hex','Oct','Str','Val','Int','Fix')
$rows=@(
 'I|0|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"0"|Integer:0|"0"|"0"|"\u00200"|Double:0|Integer:0|Integer:0'
 'I|1|T|Byte:1|Integer:1|Long:1|Single:1|Double:1|"1"|Integer:1|"1"|"1"|"\u00201"|Double:1|Integer:1|Integer:1'
 'I|-1|T|E6|Integer:-1|Long:-1|Single:-1|Double:-1|"-1"|Integer:-1|"FFFF"|"177777"|"-1"|Double:-1|Integer:-1|Integer:-1'
 'I|255|T|Byte:255|Integer:255|Long:255|Single:255|Double:255|"255"|Integer:255|"FF"|"377"|"\u0020255"|Double:255|Integer:255|Integer:255'
 'I|256|T|E6|Integer:256|Long:256|Single:256|Double:256|"256"|Integer:256|"100"|"400"|"\u0020256"|Double:256|Integer:256|Integer:256'
 'I|32767|T|E6|Integer:32767|Long:32767|Single:32767|Double:32767|"32767"|Integer:32767|"7FFF"|"77777"|"\u002032767"|Double:32767|Integer:32767|Integer:32767'
 'I|-32768|T|E6|Integer:-32768|Long:-32768|Single:-32768|Double:-32768|"-32768"|Integer:-32768|"8000"|"100000"|"-32768"|Double:-32768|Integer:-32768|Integer:-32768'
 'L|32768|T|E6|E6|Long:32768|Single:32768|Double:32768|"32768"|Long:32768|"8000"|"100000"|"\u002032768"|Double:32768|Long:32768|Long:32768'
 'L|65535|T|E6|E6|Long:65535|Single:65535|Double:65535|"65535"|Long:65535|"FFFF"|"177777"|"\u002065535"|Double:65535|Long:65535|Long:65535'
 'L|65536|T|E6|E6|Long:65536|Single:65536|Double:65536|"65536"|Long:65536|"10000"|"200000"|"\u002065536"|Double:65536|Long:65536|Long:65536'
 'L|2147483647|T|E6|E6|Long:2147483647|Single:2.147484E+09|Double:2147483647|"2147483647"|Long:2147483647|"7FFFFFFF"|"17777777777"|"\u00202147483647"|Double:2147483647|Long:2147483647|Long:2147483647'
 'L|-2147483648|T|E6|E6|Long:-2147483648|Single:-2.147484E+09|Double:-2147483648|"-2147483648"|Long:-2147483648|"80000000"|"20000000000"|"-2147483648"|Double:-2147483648|Long:-2147483648|Long:-2147483648'
 'L|-2|T|E6|Integer:-2|Long:-2|Single:-2|Double:-2|"-2"|Long:-2|"FFFFFFFE"|"37777777776"|"-2"|Double:-2|Long:-2|Long:-2'
 'L|-256|T|E6|Integer:-256|Long:-256|Single:-256|Double:-256|"-256"|Long:-256|"FFFFFF00"|"37777777400"|"-256"|Double:-256|Long:-256|Long:-256'
 'Y|0|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"0"|Byte:0|"0"|"0"|"\u00200"|Double:0|Byte:0|Byte:0'
 'Y|200|T|Byte:200|Integer:200|Long:200|Single:200|Double:200|"200"|Byte:200|"C8"|"310"|"\u0020200"|Double:200|Byte:200|Byte:200'
 'B|True|T|Byte:255|Integer:-1|Long:-1|Single:-1|Double:-1|"True"|T|"FFFF"|"177777"|"True"|Double:0|Integer:-1|Integer:-1'
 'B|False|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"False"|F|"0"|"0"|"False"|Double:0|Integer:0|Integer:0'
 'E||F|Byte:0|Integer:0|Long:0|Single:0|Double:0|""|Empty|"0"|"0"|"\u00200"|Double:0|Integer:0|Integer:0'
 'G|0.5|T|Byte:0|Integer:0|Long:0|Single:.5|Double:.5|"0,5"|Single:.5|"0"|"0"|"\u0020.5"|Double:0|Single:0|Single:0'
 'G|1.5|T|Byte:2|Integer:2|Long:2|Single:1.5|Double:1.5|"1,5"|Single:1.5|"2"|"2"|"\u00201.5"|Double:1|Single:1|Single:1'
 'G|2.5|T|Byte:2|Integer:2|Long:2|Single:2.5|Double:2.5|"2,5"|Single:2.5|"2"|"2"|"\u00202.5"|Double:2|Single:2|Single:2'
 'G|-0.5|T|Byte:0|Integer:0|Long:0|Single:-.5|Double:-.5|"-0,5"|Single:-.5|"0"|"0"|"-.5"|Double:0|Single:-1|Single:0'
 'G|-1.5|T|E6|Integer:-2|Long:-2|Single:-1.5|Double:-1.5|"-1,5"|Single:-1.5|"FFFFFFFE"|"37777777776"|"-1.5"|Double:-1|Single:-2|Single:-1'
 'G|0.1|T|Byte:0|Integer:0|Long:0|Single:.1|Double:.100000001490116|"0,1"|Single:.1|"0"|"0"|"\u0020.1"|Double:0|Single:0|Single:0'
 'G|16777216|T|E6|E6|Long:16777216|Single:1.677722E+07|Double:16777216|"1,677722E+07"|Single:1.677722E+07|"1000000"|"100000000"|"\u00201.677722E+07"|Double:1|Single:1.677722E+07|Single:1.677722E+07'
 'G|3.4E+38|T|E6|E6|E6|Single:3.4E+38|Double:3.39999995214436E+38|"3,4E+38"|Single:3.4E+38|E6|E6|"\u00203.4E+38"|Double:3|Single:3.4E+38|Single:3.4E+38'
 'G|1E-10|T|Byte:0|Integer:0|Long:0|Single:1E-10|Double:1.00000001335143E-10|"1E-10"|Single:1E-10|"0"|"0"|"\u00201E-10"|Double:.0000000001|Single:0|Single:0'
 'G|123456.7|T|E6|E6|Long:123457|Single:123456.7|Double:123456.703125|"123456,7"|Single:123456.7|"1E241"|"361101"|"\u0020123456.7"|Double:123456|Single:123456|Single:123456'
 'D|0|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"0"|Double:0|"0"|"0"|"\u00200"|Double:0|Double:0|Double:0'
 'D|0.5|T|Byte:0|Integer:0|Long:0|Single:.5|Double:.5|"0,5"|Double:.5|"0"|"0"|"\u0020.5"|Double:0|Double:0|Double:0'
 'D|1.5|T|Byte:2|Integer:2|Long:2|Single:1.5|Double:1.5|"1,5"|Double:1.5|"2"|"2"|"\u00201.5"|Double:1|Double:1|Double:1'
 'D|2.5|T|Byte:2|Integer:2|Long:2|Single:2.5|Double:2.5|"2,5"|Double:2.5|"2"|"2"|"\u00202.5"|Double:2|Double:2|Double:2'
 'D|3.5|T|Byte:4|Integer:4|Long:4|Single:3.5|Double:3.5|"3,5"|Double:3.5|"4"|"4"|"\u00203.5"|Double:3|Double:3|Double:3'
 'D|-0.5|T|Byte:0|Integer:0|Long:0|Single:-.5|Double:-.5|"-0,5"|Double:-.5|"0"|"0"|"-.5"|Double:0|Double:-1|Double:0'
 'D|-1.5|T|E6|Integer:-2|Long:-2|Single:-1.5|Double:-1.5|"-1,5"|Double:-1.5|"FFFFFFFE"|"37777777776"|"-1.5"|Double:-1|Double:-2|Double:-1'
 'D|-2.5|T|E6|Integer:-2|Long:-2|Single:-2.5|Double:-2.5|"-2,5"|Double:-2.5|"FFFFFFFE"|"37777777776"|"-2.5"|Double:-2|Double:-3|Double:-2'
 'D|0.1|T|Byte:0|Integer:0|Long:0|Single:.1|Double:.1|"0,1"|Double:.1|"0"|"0"|"\u0020.1"|Double:0|Double:0|Double:0'
 'D|-0.4|T|Byte:0|Integer:0|Long:0|Single:-.4|Double:-.4|"-0,4"|Double:-.4|"0"|"0"|"-.4"|Double:0|Double:-1|Double:0'
 'D|0.4|T|Byte:0|Integer:0|Long:0|Single:.4|Double:.4|"0,4"|Double:.4|"0"|"0"|"\u0020.4"|Double:0|Double:0|Double:0'
 'D|-7.9|T|E6|Integer:-8|Long:-8|Single:-7.9|Double:-7.9|"-7,9"|Double:-7.9|"FFFFFFF8"|"37777777770"|"-7.9"|Double:-7|Double:-8|Double:-7'
 'D|7.9|T|Byte:8|Integer:8|Long:8|Single:7.9|Double:7.9|"7,9"|Double:7.9|"8"|"10"|"\u00207.9"|Double:7|Double:7|Double:7'
 'D|254.5|T|Byte:254|Integer:254|Long:254|Single:254.5|Double:254.5|"254,5"|Double:254.5|"FE"|"376"|"\u0020254.5"|Double:254|Double:254|Double:254'
 'D|255.4|T|Byte:255|Integer:255|Long:255|Single:255.4|Double:255.4|"255,4"|Double:255.4|"FF"|"377"|"\u0020255.4"|Double:255|Double:255|Double:255'
 'D|255.5|T|E6|Integer:256|Long:256|Single:255.5|Double:255.5|"255,5"|Double:255.5|"100"|"400"|"\u0020255.5"|Double:255|Double:255|Double:255'
 'D|32767.4|T|E6|Integer:32767|Long:32767|Single:32767.4|Double:32767.4|"32767,4"|Double:32767.4|"7FFF"|"77777"|"\u002032767.4"|Double:32767|Double:32767|Double:32767'
 'D|32767.5|T|E6|E6|Long:32768|Single:32767.5|Double:32767.5|"32767,5"|Double:32767.5|"8000"|"100000"|"\u002032767.5"|Double:32767|Double:32767|Double:32767'
 'D|-32768.5|T|E6|Integer:-32768|Long:-32768|Single:-32768.5|Double:-32768.5|"-32768,5"|Double:-32768.5|"FFFF8000"|"37777700000"|"-32768.5"|Double:-32768|Double:-32769|Double:-32768'
 'D|-32768.6|T|E6|E6|Long:-32769|Single:-32768.6|Double:-32768.6|"-32768,6"|Double:-32768.6|"FFFF7FFF"|"37777677777"|"-32768.6"|Double:-32768|Double:-32769|Double:-32768'
 'D|2147483647.4|T|E6|E6|Long:2147483647|Single:2.147484E+09|Double:2147483647.4|"2147483647,4"|Double:2147483647.4|"7FFFFFFF"|"17777777777"|"\u00202147483647.4"|Double:2147483647|Double:2147483647|Double:2147483647'
 'D|2147483647.5|T|E6|E6|E6|Single:2.147484E+09|Double:2147483647.5|"2147483647,5"|Double:2147483647.5|E6|E6|"\u00202147483647.5"|Double:2147483647|Double:2147483647|Double:2147483647'
 'D|-2147483648.5|T|E6|E6|Long:-2147483648|Single:-2.147484E+09|Double:-2147483648.5|"-2147483648,5"|Double:-2147483648.5|"80000000"|"20000000000"|"-2147483648.5"|Double:-2147483648|Double:-2147483649|Double:-2147483648'
 'D|-2147483649|T|E6|E6|E6|Single:-2.147484E+09|Double:-2147483649|"-2147483649"|Double:-2147483649|E6|E6|"-2147483649"|Double:-2147483649|Double:-2147483649|Double:-2147483649'
 'D|4294967295|T|E6|E6|E6|Single:4.294967E+09|Double:4294967295|"4294967295"|Double:4294967295|E6|E6|"\u00204294967295"|Double:4294967295|Double:4294967295|Double:4294967295'
 'D|4294967296|T|E6|E6|E6|Single:4.294967E+09|Double:4294967296|"4294967296"|Double:4294967296|E6|E6|"\u00204294967296"|Double:4294967296|Double:4294967296|Double:4294967296'
 'D|1E+15|T|E6|E6|E6|Single:1E+15|Double:1E+15|"1E+15"|Double:1E+15|E6|E6|"\u00201E+15"|Double:1E+15|Double:1E+15|Double:1E+15'
 'D|1E+16|T|E6|E6|E6|Single:1E+16|Double:1E+16|"1E+16"|Double:1E+16|E6|E6|"\u00201E+16"|Double:1E+16|Double:1E+16|Double:1E+16'
 'D|1.5E+20|T|E6|E6|E6|Single:1.5E+20|Double:1.5E+20|"1,5E+20"|Double:1.5E+20|E6|E6|"\u00201.5E+20"|Double:1|Double:1.5E+20|Double:1.5E+20'
 'D|0.00001|T|Byte:0|Integer:0|Long:0|Single:.00001|Double:.00001|"0,00001"|Double:.00001|"0"|"0"|"\u0020.00001"|Double:0|Double:0|Double:0'
 'D|123456789.123456789|T|E6|E6|Long:123456789|Single:1.234568E+08|Double:123456789.123457|"123456789,123457"|Double:123456789.123457|"75BCD15"|"726746425"|"\u0020123456789.123457"|Double:123456789|Double:123456789|Double:123456789'
 'D|3.5E+38|T|E6|E6|E6|E6|Double:3.5E+38|"3,5E+38"|Double:3.5E+38|E6|E6|"\u00203.5E+38"|Double:3|Double:3.5E+38|Double:3.5E+38'
 'D|1E+308|T|E6|E6|E6|E6|Double:1E+308|"1E+308"|Double:1E+308|E6|E6|"\u00201E+308"|Double:1E+308|Double:1E+308|Double:1E+308'
 'D|1E-320|T|Byte:0|Integer:0|Long:0|Single:0|Double:9.99988867182683E-321|"9,99988867182683E-321"|Double:9.99988867182683E-321|"0"|"0"|"\u00209.99988867182683E-321"|Double:9|Double:0|Double:0'
 'D|1E-50|T|Byte:0|Integer:0|Long:0|Single:0|Double:1E-50|"1E-50"|Double:1E-50|"0"|"0"|"\u00201E-50"|Double:1E-50|Double:0|Double:0'
 'D|4503599627370497|T|E6|E6|E6|Single:4.5036E+15|Double:4.5035996273705E+15|"4,5035996273705E+15"|Double:4.5035996273705E+15|E6|E6|"\u00204.5035996273705E+15"|Double:4|Double:4.5035996273705E+15|Double:4.5035996273705E+15'
 'D|-4503599627370495.5|T|E6|E6|E6|Single:-4.5036E+15|Double:-4.5035996273705E+15|"-4,5035996273705E+15"|Double:-4.5035996273705E+15|E6|E6|"-4.5035996273705E+15"|Double:-4|Double:-4.5035996273705E+15|Double:-4.5035996273705E+15'
 'D|9007199254740992|T|E6|E6|E6|Single:9.007199E+15|Double:9.00719925474099E+15|"9,00719925474099E+15"|Double:9.00719925474099E+15|E6|E6|"\u00209.00719925474099E+15"|Double:9|Double:9.00719925474099E+15|Double:9.00719925474099E+15'
 'S|12|T|Byte:12|Integer:12|Long:12|Single:12|Double:12|"12"|"12"|"C"|"14"|"\u002012"|Double:12|Double:12|Double:12'
 'S| 12|T|Byte:12|Integer:12|Long:12|Single:12|Double:12|"\u002012"|"\u002012"|"C"|"14"|"\u002012"|Double:12|Double:12|Double:12'
 'S|1,5|T|Byte:2|Integer:2|Long:2|Single:1.5|Double:1.5|"1,5"|"1,5"|"2"|"2"|"\u00201.5"|Double:1|Double:1|Double:1'
 'S|1.5|T|Byte:15|Integer:15|Long:15|Single:15|Double:15|"1.5"|"1.5"|"F"|"17"|"\u002015"|Double:1.5|Double:15|Double:15'
 'S|abc|E13|E13|E13|E13|E13|E13|"abc"|"abc"|E13|E13|E13|Double:0|E13|E13'
 'S|\e|E13|E13|E13|E13|E13|E13|""|""|E13|E13|E13|Double:0|E13|E13'
 'S|&HFF|T|Byte:255|Integer:255|Long:255|Single:255|Double:255|"&HFF"|"&HFF"|"FF"|"377"|"\u0020255"|Double:255|Double:255|Double:255'
 'S|&hff|T|Byte:255|Integer:255|Long:255|Single:255|Double:255|"&hff"|"&hff"|"FF"|"377"|"\u0020255"|Double:255|Double:255|Double:255'
 'S|&H|E13|E13|E13|E13|E13|E13|"&H"|"&H"|E13|E13|E13|Double:0|E13|E13'
 'S|&HG|E13|E13|E13|E13|E13|E13|"&HG"|"&HG"|E13|E13|E13|Double:0|E13|E13'
 'S|&HFFG|E13|E13|E13|E13|E13|E13|"&HFFG"|"&HFFG"|E13|E13|E13|Double:255|E13|E13'
 'S|&O17|T|Byte:15|Integer:15|Long:15|Single:15|Double:15|"&O17"|"&O17"|"F"|"17"|"\u002015"|Double:15|Double:15|Double:15'
 'S|&17|T|Byte:15|Integer:15|Long:15|Single:15|Double:15|"&17"|"&17"|"F"|"17"|"\u002015"|Double:15|Double:15|Double:15'
 'S|&O8|E13|E13|E13|E13|E13|E13|"&O8"|"&O8"|E13|E13|E13|Double:0|E13|E13'
 'S|&HFFFF|T|E6|Integer:-1|Long:65535|Single:65535|Double:65535|"&HFFFF"|"&HFFFF"|"FFFF"|"177777"|"\u002065535"|Double:-1|Double:65535|Double:65535'
 'S|&HFFFFFFFF|T|E6|Integer:-1|Long:-1|Single:-1|Double:-1|"&HFFFFFFFF"|"&HFFFFFFFF"|"FFFFFFFF"|"37777777777"|"-1"|Double:-1|Double:-1|Double:-1'
 'S|&HFF&|E13|E13|E13|E13|E13|E13|"&HFF&"|"&HFF&"|E13|E13|E13|Double:255|E13|E13'
 'S|&HFFFF&|E13|E13|E13|E13|E13|E13|"&HFFFF&"|"&HFFFF&"|E13|E13|E13|Double:65535|E13|E13'
 'S|&HFF%|E13|E13|E13|E13|E13|E13|"&HFF%"|"&HFF%"|E13|E13|E13|Double:255|E13|E13'
 'S|1e3|T|E6|Integer:1000|Long:1000|Single:1000|Double:1000|"1e3"|"1e3"|"3E8"|"1750"|"\u00201000"|Double:1000|Double:1000|Double:1000'
 'S|1d2|T|Byte:100|Integer:100|Long:100|Single:100|Double:100|"1d2"|"1d2"|"64"|"144"|"\u0020100"|Double:100|Double:100|Double:100'
 'S|1e|E13|E13|E13|E13|E13|E13|"1e"|"1e"|E13|E13|E13|Double:1|E13|E13'
 'S|1e+|E13|E13|E13|E13|E13|E13|"1e+"|"1e+"|E13|E13|E13|Double:1|E13|E13'
 'S|1e999|E6|E6|E6|E6|E6|E6|"1e999"|"1e999"|E6|E6|E6|E6|E6|E6'
 'S|1e-999|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"1e-999"|"1e-999"|"0"|"0"|"\u00200"|Double:0|Double:0|Double:0'
 'S|True|T|E13|E13|E13|E13|E13|"True"|"True"|E13|E13|E13|Double:0|E13|E13'
 'S|-7|T|E6|Integer:-7|Long:-7|Single:-7|Double:-7|"-7"|"-7"|"FFFFFFF9"|"37777777771"|"-7"|Double:-7|Double:-7|Double:-7'
 'S|+7|T|Byte:7|Integer:7|Long:7|Single:7|Double:7|"+7"|"+7"|"7"|"7"|"\u00207"|Double:7|Double:7|Double:7'
 'S|- 7|T|E6|Integer:-7|Long:-7|Single:-7|Double:-7|"-\u00207"|"-\u00207"|"FFFFFFF9"|"37777777771"|"-7"|Double:-7|Double:-7|Double:-7'
 'S|--7|E13|E13|E13|E13|E13|E13|"--7"|"--7"|E13|E13|E13|Double:0|E13|E13'
 'S|7-|T|E6|Integer:-7|Long:-7|Single:-7|Double:-7|"7-"|"7-"|"FFFFFFF9"|"37777777771"|"-7"|Double:7|Double:-7|Double:-7'
 'S|12abc|E13|E13|E13|E13|E13|E13|"12abc"|"12abc"|E13|E13|E13|Double:12|E13|E13'
 'S|1 2 3|E13|E13|E13|E13|E13|E13|"1\u00202\u00203"|"1\u00202\u00203"|E13|E13|E13|Double:123|E13|E13'
 'S| 1 . 5|E13|E13|E13|E13|E13|E13|"\u00201\u0020.\u00205"|"\u00201\u0020.\u00205"|E13|E13|E13|Double:1.5|E13|E13'
 'S|1.5.5|T|Byte:155|Integer:155|Long:155|Single:155|Double:155|"1.5.5"|"1.5.5"|"9B"|"233"|"\u0020155"|Double:1.5|Double:155|Double:155'
 'S|.5|E13|E13|E13|E13|E13|E13|".5"|".5"|E13|E13|E13|Double:.5|E13|E13'
 'S|-.5e1|E13|E13|E13|E13|E13|E13|"-.5e1"|"-.5e1"|E13|E13|E13|Double:-5|E13|E13'
 'S|5.|T|Byte:5|Integer:5|Long:5|Single:5|Double:5|"5."|"5."|"5"|"5"|"\u00205"|Double:5|Double:5|Double:5'
 'S|1,2|T|Byte:1|Integer:1|Long:1|Single:1.2|Double:1.2|"1,2"|"1,2"|"1"|"1"|"\u00201.2"|Double:1|Double:1|Double:1'
 'S|5%|E13|E13|E13|E13|E13|E13|"5%"|"5%"|E13|E13|E13|Double:5|E13|E13'
 'S|%5|E13|E13|E13|E13|E13|E13|"%5"|"%5"|E13|E13|E13|Double:0|E13|E13'
 'S|$5|E13|E13|E13|E13|E13|E13|"$5"|"$5"|E13|E13|E13|Double:0|E13|E13'
 'S|(5)|T|E6|Integer:-5|Long:-5|Single:-5|Double:-5|"(5)"|"(5)"|"FFFFFFFB"|"37777777773"|"-5"|Double:0|Double:-5|Double:-5'
 'S|\u000912|T|Byte:12|Integer:12|Long:12|Single:12|Double:12|"\u000912"|"\u000912"|"C"|"14"|"\u002012"|Double:12|Double:12|Double:12'
 'S|1\u00092|E13|E13|E13|E13|E13|E13|"1\u00092"|"1\u00092"|E13|E13|E13|Double:12|E13|E13'
 'S|\u000D\u000A5|T|Byte:5|Integer:5|Long:5|Single:5|Double:5|"\u000D\u000A5"|"\u000D\u000A5"|"5"|"5"|"\u00205"|Double:5|Double:5|Double:5'
 'S|1\u000A2|E13|E13|E13|E13|E13|E13|"1\u000A2"|"1\u000A2"|E13|E13|E13|Double:12|E13|E13'
 'S|1\u000D2|E13|E13|E13|E13|E13|E13|"1\u000D2"|"1\u000D2"|E13|E13|E13|Double:12|E13|E13'
 'S|1\u00A02|E13|E13|E13|E13|E13|E13|"1\u00A02"|"1\u00A02"|E13|E13|E13|Double:1|E13|E13'
 'S|1 e 3|E13|E13|E13|E13|E13|E13|"1\u0020e\u00203"|"1\u0020e\u00203"|E13|E13|E13|Double:1000|E13|E13'
 'S|1e 3|E13|E13|E13|E13|E13|E13|"1e\u00203"|"1e\u00203"|E13|E13|E13|Double:1000|E13|E13'
 'S|1e+ 3|E13|E13|E13|E13|E13|E13|"1e+\u00203"|"1e+\u00203"|E13|E13|E13|Double:1000|E13|E13'
 'S|1 .5|E13|E13|E13|E13|E13|E13|"1\u0020.5"|"1\u0020.5"|E13|E13|E13|Double:1.5|E13|E13'
 'S|1. 5|E13|E13|E13|E13|E13|E13|"1.\u00205"|"1.\u00205"|E13|E13|E13|Double:1.5|E13|E13'
 'S|& HFF|E13|E13|E13|E13|E13|E13|"&\u0020HFF"|"&\u0020HFF"|E13|E13|E13|Double:255|E13|E13'
 'S|&H F F|E13|E13|E13|E13|E13|E13|"&H\u0020F\u0020F"|"&H\u0020F\u0020F"|E13|E13|E13|Double:255|E13|E13'
 'S|&H-1|E13|E13|E13|E13|E13|E13|"&H-1"|"&H-1"|E13|E13|E13|Double:0|E13|E13'
 'S|-&HFF|E13|E13|E13|E13|E13|E13|"-&HFF"|"-&HFF"|E13|E13|E13|Double:0|E13|E13'
 'S|+&HFF|E13|E13|E13|E13|E13|E13|"+&HFF"|"+&HFF"|E13|E13|E13|Double:0|E13|E13'
 'S|0x10|E13|E13|E13|E13|E13|E13|"0x10"|"0x10"|E13|E13|E13|Double:0|E13|E13'
 'S|1e400|E6|E6|E6|E6|E6|E6|"1e400"|"1e400"|E6|E6|E6|E6|E6|E6'
 'S|1.7976931348623159e308|E6|E6|E6|E6|E6|E6|"1.7976931348623159e308"|"1.7976931348623159e308"|E6|E6|E6|E6|E6|E6'
 'S|123456789012345678901234567890|T|E6|E6|E6|Single:1.234568E+29|Double:1.23456789012346E+29|"123456789012345678901234567890"|"123456789012345678901234567890"|E6|E6|"\u00201.23456789012346E+29"|Double:1.23456789012346E+29|Double:1.23456789012346E+29|Double:1.23456789012346E+29'
 'S|0.1|T|Byte:1|Integer:1|Long:1|Single:1|Double:1|"0.1"|"0.1"|"1"|"1"|"\u00201"|Double:.1|Double:1|Double:1'
 'S|00012|T|Byte:12|Integer:12|Long:12|Single:12|Double:12|"00012"|"00012"|"C"|"14"|"\u002012"|Double:12|Double:12|Double:12'
 'S|1E3|T|E6|Integer:1000|Long:1000|Single:1000|Double:1000|"1E3"|"1E3"|"3E8"|"1750"|"\u00201000"|Double:1000|Double:1000|Double:1000'
 'S|1D3|T|E6|Integer:1000|Long:1000|Single:1000|Double:1000|"1D3"|"1D3"|"3E8"|"1750"|"\u00201000"|Double:1000|Double:1000|Double:1000'
 'S|Infinity|E13|E13|E13|E13|E13|E13|"Infinity"|"Infinity"|E13|E13|E13|Double:0|E13|E13'
 'S|2.5|T|Byte:25|Integer:25|Long:25|Single:25|Double:25|"2.5"|"2.5"|"19"|"31"|"\u002025"|Double:2.5|Double:25|Double:25'
 'S|2,5|T|Byte:2|Integer:2|Long:2|Single:2.5|Double:2.5|"2,5"|"2,5"|"2"|"2"|"\u00202.5"|Double:2|Double:2|Double:2'
 'S|-0|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"-0"|"-0"|"0"|"0"|"\u00200"|Double:0|Double:0|Double:0'
 'S|&O177777|T|E6|Integer:-1|Long:65535|Single:65535|Double:65535|"&O177777"|"&O177777"|"FFFF"|"177777"|"\u002065535"|Double:-1|Double:65535|Double:65535'
 'S|&O37777777777|T|E6|Integer:-1|Long:-1|Single:-1|Double:-1|"&O37777777777"|"&O37777777777"|"FFFFFFFF"|"37777777777"|"-1"|Double:-1|Double:-1|Double:-1'
 'S|&H80000000|T|E6|E6|Long:-2147483648|Single:-2.147484E+09|Double:-2147483648|"&H80000000"|"&H80000000"|"80000000"|"20000000000"|"-2147483648"|Double:-2147483648|Double:-2147483648|Double:-2147483648'
 'S|&H7FFFFFFF|T|E6|E6|Long:2147483647|Single:2.147484E+09|Double:2147483647|"&H7FFFFFFF"|"&H7FFFFFFF"|"7FFFFFFF"|"17777777777"|"\u00202147483647"|Double:2147483647|Double:2147483647|Double:2147483647'
 'S|&H8000|T|E6|Integer:-32768|Long:32768|Single:32768|Double:32768|"&H8000"|"&H8000"|"8000"|"100000"|"\u002032768"|Double:-32768|Double:32768|Double:32768'
 'S|&H1FFFFFFFF|T|E6|Integer:-1|E6|Single:8.589935E+09|Double:8589934591|"&H1FFFFFFFF"|"&H1FFFFFFFF"|E6|E6|"\u00208589934591"|Double:-1|Double:8589934591|Double:8589934591'
 'S|&H123456789|T|E6|Integer:26505|E6|Single:4.886718E+09|Double:4886718345|"&H123456789"|"&H123456789"|E6|E6|"\u00204886718345"|Double:591751049|Double:4886718345|Double:4886718345'
 'S|&H0000000FF|T|Byte:255|Integer:255|Long:255|Single:255|Double:255|"&H0000000FF"|"&H0000000FF"|"FF"|"377"|"\u0020255"|Double:255|Double:255|Double:255'
 'S|&H8000&|E13|E13|E13|E13|E13|E13|"&H8000&"|"&H8000&"|E13|E13|E13|Double:32768|E13|E13'
 'S|&HFFFFFFFF&|E13|E13|E13|E13|E13|E13|"&HFFFFFFFF&"|"&HFFFFFFFF&"|E13|E13|E13|Double:-1|E13|E13'
 'S|&H7FFF|T|E6|Integer:32767|Long:32767|Single:32767|Double:32767|"&H7FFF"|"&H7FFF"|"7FFF"|"77777"|"\u002032767"|Double:32767|Double:32767|Double:32767'
 'S|&H10000|T|E6|E6|Long:65536|Single:65536|Double:65536|"&H10000"|"&H10000"|"10000"|"200000"|"\u002065536"|Double:65536|Double:65536|Double:65536'
 'S|&HFFFF%|E13|E13|E13|E13|E13|E13|"&HFFFF%"|"&HFFFF%"|E13|E13|E13|Double:-1|E13|E13'
 'S|&H10000%|E13|E13|E13|E13|E13|E13|"&H10000%"|"&H10000%"|E13|E13|E13|E6|E13|E13'
 'S|&HFF!|E13|E13|E13|E13|E13|E13|"&HFF!"|"&HFF!"|E13|E13|E13|Double:255|E13|E13'
 'S|&HFF#|E13|E13|E13|E13|E13|E13|"&HFF#"|"&HFF#"|E13|E13|E13|Double:255|E13|E13'
 'S|&O|E13|E13|E13|E13|E13|E13|"&O"|"&O"|E13|E13|E13|Double:0|E13|E13'
 'S|&|E13|E13|E13|E13|E13|E13|"&"|"&"|E13|E13|E13|Double:0|E13|E13'
 'S|&O200000|T|E6|E6|Long:65536|Single:65536|Double:65536|"&O200000"|"&O200000"|"10000"|"200000"|"\u002065536"|Double:65536|Double:65536|Double:65536'
 'S|&O100000|T|E6|Integer:-32768|Long:32768|Single:32768|Double:32768|"&O100000"|"&O100000"|"8000"|"100000"|"\u002032768"|Double:-32768|Double:32768|Double:32768'
 'S|&O40000000001|T|Byte:1|Integer:1|E6|Single:4.294967E+09|Double:4294967297|"&O40000000001"|"&O40000000001"|E6|E6|"\u00204294967297"|Double:1|Double:4294967297|Double:4294967297'
 'S|&O1777777&|E13|E13|E13|E13|E13|E13|"&O1777777&"|"&O1777777&"|E13|E13|E13|Double:524287|E13|E13'
 'S|&O177777&|E13|E13|E13|E13|E13|E13|"&O177777&"|"&O177777&"|E13|E13|E13|Double:65535|E13|E13'
 'S|&77|T|Byte:63|Integer:63|Long:63|Single:63|Double:63|"&77"|"&77"|"3F"|"77"|"\u002063"|Double:63|Double:63|Double:63'
 'S|&78|E13|E13|E13|E13|E13|E13|"&78"|"&78"|E13|E13|E13|Double:7|E13|E13'
 'S|&9|E13|E13|E13|E13|E13|E13|"&9"|"&9"|E13|E13|E13|Double:0|E13|E13'
 'S|&o17|T|Byte:15|Integer:15|Long:15|Single:15|Double:15|"&o17"|"&o17"|"F"|"17"|"\u002015"|Double:15|Double:15|Double:15'
 'S|&h1f|T|Byte:31|Integer:31|Long:31|Single:31|Double:31|"&h1f"|"&h1f"|"1F"|"37"|"\u002031"|Double:31|Double:31|Double:31'
 'S|&HABCDEFG|E13|E13|E13|E13|E13|E13|"&HABCDEFG"|"&HABCDEFG"|E13|E13|E13|Double:11259375|E13|E13'
 'S|&H1.5|E13|E13|E13|E13|E13|E13|"&H1.5"|"&H1.5"|E13|E13|E13|Double:1|E13|E13'
 'S|&H1e2|T|E6|Integer:482|Long:482|Single:482|Double:482|"&H1e2"|"&H1e2"|"1E2"|"742"|"\u0020482"|Double:482|Double:482|Double:482'
 'S|&H 1 2|E13|E13|E13|E13|E13|E13|"&H\u00201\u00202"|"&H\u00201\u00202"|E13|E13|E13|Double:18|E13|E13'
 'S|& O 1 7|E13|E13|E13|E13|E13|E13|"&\u0020O\u00201\u00207"|"&\u0020O\u00201\u00207"|E13|E13|E13|Double:15|E13|E13'
 'S| &HFF|T|Byte:255|Integer:255|Long:255|Single:255|Double:255|"\u0020&HFF"|"\u0020&HFF"|"FF"|"377"|"\u0020255"|Double:255|Double:255|Double:255'
 'S|&&HFF|E13|E13|E13|E13|E13|E13|"&&HFF"|"&&HFF"|E13|E13|E13|Double:0|E13|E13'
 'S|1e5d2|E13|E13|E13|E13|E13|E13|"1e5d2"|"1e5d2"|E13|E13|E13|Double:100000|E13|E13'
 'S|1..5|T|Byte:15|Integer:15|Long:15|Single:15|Double:15|"1..5"|"1..5"|"F"|"17"|"\u002015"|Double:1|Double:15|Double:15'
 'S|1e1.5|E13|E13|E13|E13|E13|E13|"1e1.5"|"1e1.5"|E13|E13|E13|Double:10|E13|E13'
 'S|1e-|E13|E13|E13|E13|E13|E13|"1e-"|"1e-"|E13|E13|E13|Double:1|E13|E13'
 'S|1e-2|T|Byte:0|Integer:0|Long:0|Single:.01|Double:.01|"1e-2"|"1e-2"|"0"|"0"|"\u0020.01"|Double:.01|Double:0|Double:0'
 'S|1E+2|T|Byte:100|Integer:100|Long:100|Single:100|Double:100|"1E+2"|"1E+2"|"64"|"144"|"\u0020100"|Double:100|Double:100|Double:100'
 'S|1d+2|T|Byte:100|Integer:100|Long:100|Single:100|Double:100|"1d+2"|"1d+2"|"64"|"144"|"\u0020100"|Double:100|Double:100|Double:100'
 'S|1D-2|T|Byte:0|Integer:0|Long:0|Single:.01|Double:.01|"1D-2"|"1D-2"|"0"|"0"|"\u0020.01"|Double:.01|Double:0|Double:0'
 'S|+ - 5|E13|E13|E13|E13|E13|E13|"+\u0020-\u00205"|"+\u0020-\u00205"|E13|E13|E13|Double:0|E13|E13'
 'S|-+5|E13|E13|E13|E13|E13|E13|"-+5"|"-+5"|E13|E13|E13|Double:0|E13|E13'
 'S|++5|E13|E13|E13|E13|E13|E13|"++5"|"++5"|E13|E13|E13|Double:0|E13|E13'
 'S|- - 5|E13|E13|E13|E13|E13|E13|"-\u0020-\u00205"|"-\u0020-\u00205"|E13|E13|E13|Double:0|E13|E13'
 'S|1.e5|T|E6|E6|Long:100000|Single:100000|Double:100000|"1.e5"|"1.e5"|"186A0"|"303240"|"\u0020100000"|Double:100000|Double:100000|Double:100000'
 'S|.e5|E13|E13|E13|E13|E13|E13|".e5"|".e5"|E13|E13|E13|Double:0|E13|E13'
 'S|.|E13|E13|E13|E13|E13|E13|"."|"."|E13|E13|E13|Double:0|E13|E13'
 'S|-|E13|E13|E13|E13|E13|E13|"-"|"-"|E13|E13|E13|Double:0|E13|E13'
 'S|-.|E13|E13|E13|E13|E13|E13|"-."|"-."|E13|E13|E13|Double:0|E13|E13'
 'S|-.5|E13|E13|E13|E13|E13|E13|"-.5"|"-.5"|E13|E13|E13|Double:-.5|E13|E13'
 'S|+.5|E13|E13|E13|E13|E13|E13|"+.5"|"+.5"|E13|E13|E13|Double:.5|E13|E13'
 'S|.5.|E13|E13|E13|E13|E13|E13|".5."|".5."|E13|E13|E13|Double:.5|E13|E13'
 'S|1e5e5|E13|E13|E13|E13|E13|E13|"1e5e5"|"1e5e5"|E13|E13|E13|Double:100000|E13|E13'
 'S|1,000|T|Byte:1|Integer:1|Long:1|Single:1|Double:1|"1,000"|"1,000"|"1"|"1"|"\u00201"|Double:1|Double:1|Double:1'
 'S|12 345.6 7|E13|E13|E13|E13|E13|E13|"12\u0020345.6\u00207"|"12\u0020345.6\u00207"|E13|E13|E13|Double:12345.67|E13|E13'
 'S|1e3 0|E13|E13|E13|E13|E13|E13|"1e3\u00200"|"1e3\u00200"|E13|E13|E13|Double:1E+30|E13|E13'
 'S|1e 3 0|E13|E13|E13|E13|E13|E13|"1e\u00203\u00200"|"1e\u00203\u00200"|E13|E13|E13|Double:1E+30|E13|E13'
 'S|1 e - 3|E13|E13|E13|E13|E13|E13|"1\u0020e\u0020-\u00203"|"1\u0020e\u0020-\u00203"|E13|E13|E13|Double:.001|E13|E13'
 'S|1e- 3|E13|E13|E13|E13|E13|E13|"1e-\u00203"|"1e-\u00203"|E13|E13|E13|Double:.001|E13|E13'
 'S|1e -3|E13|E13|E13|E13|E13|E13|"1e\u0020-3"|"1e\u0020-3"|E13|E13|E13|Double:.001|E13|E13'
 'S|0.30000000000000004|T|E6|E6|E6|Single:3E+16|Double:3E+16|"0.30000000000000004"|"0.30000000000000004"|E6|E6|"\u00203E+16"|Double:.3|Double:3E+16|Double:3E+16'
 'S|9007199254740993|T|E6|E6|E6|Single:9.007199E+15|Double:9.00719925474099E+15|"9007199254740993"|"9007199254740993"|E6|E6|"\u00209.00719925474099E+15"|Double:9.00719925474099E+15|Double:9.00719925474099E+15|Double:9.00719925474099E+15'
 'S|1e308|T|E6|E6|E6|E6|Double:1E+308|"1e308"|"1e308"|E6|E6|"\u00201E+308"|Double:1E+308|Double:1E+308|Double:1E+308'
 'S|1.7976931348623157e308|E6|E6|E6|E6|E6|E6|"1.7976931348623157e308"|"1.7976931348623157e308"|E6|E6|E6|Double:1.79769313486232E+308|E6|E6'
 'S|1.7976931348623158e308|E6|E6|E6|E6|E6|E6|"1.7976931348623158e308"|"1.7976931348623158e308"|E6|E6|E6|Double:1.79769313486232E+308|E6|E6'
 'S|1e309|E6|E6|E6|E6|E6|E6|"1e309"|"1e309"|E6|E6|E6|E6|E6|E6'
 'S|-1e309|E6|E6|E6|E6|E6|E6|"-1e309"|"-1e309"|E6|E6|E6|E6|E6|E6'
 'S|1e-308|T|Byte:0|Integer:0|Long:0|Single:0|Double:1E-308|"1e-308"|"1e-308"|"0"|"0"|"\u00201E-308"|Double:1E-308|Double:0|Double:0'
 'S|4.9e-324|T|Byte:0|Integer:0|Long:0|Single:0|Double:4.94065645841247E-323|"4.9e-324"|"4.9e-324"|"0"|"0"|"\u00204.94065645841247E-323"|Double:4.94065645841247E-324|Double:0|Double:0'
 'S|2.4e-324|T|Byte:0|Integer:0|Long:0|Single:0|Double:2.47032822920623E-323|"2.4e-324"|"2.4e-324"|"0"|"0"|"\u00202.47032822920623E-323"|Double:0|Double:0|Double:0'
 'S|1e-400|F|Byte:0|Integer:0|Long:0|Single:0|Double:0|"1e-400"|"1e-400"|"0"|"0"|"\u00200"|Double:0|Double:0|Double:0'
 'S|0.000000000000000000000000000001|T|Byte:1|Integer:1|Long:1|Single:1|Double:1|"0.000000000000000000000000000001"|"0.000000000000000000000000000001"|"1"|"1"|"\u00201"|Double:1E-30|Double:1|Double:1'
 'S|1ex|E13|E13|E13|E13|E13|E13|"1ex"|"1ex"|E13|E13|E13|Double:1|E13|E13'
 'S|1e+x|E13|E13|E13|E13|E13|E13|"1e+x"|"1e+x"|E13|E13|E13|Double:1|E13|E13'
 'S|1d|E13|E13|E13|E13|E13|E13|"1d"|"1d"|E13|E13|E13|Double:1|E13|E13'
 'S|1f2|E13|E13|E13|E13|E13|E13|"1f2"|"1f2"|E13|E13|E13|Double:1|E13|E13'
 'S|5!|E13|E13|E13|E13|E13|E13|"5!"|"5!"|E13|E13|E13|Double:5|E13|E13'
 'S|5#|E13|E13|E13|E13|E13|E13|"5#"|"5#"|E13|E13|E13|Double:5|E13|E13'
 'S|5&|E13|E13|E13|E13|E13|E13|"5&"|"5&"|E13|E13|E13|Double:5|E13|E13'
 'S|5@|E13|E13|E13|E13|E13|E13|"5@"|"5@"|E13|E13|E13|Double:5|E13|E13'
 'S|5a|E13|E13|E13|E13|E13|E13|"5a"|"5a"|E13|E13|E13|Double:5|E13|E13'
 'S|5 a|E13|E13|E13|E13|E13|E13|"5\u0020a"|"5\u0020a"|E13|E13|E13|Double:5|E13|E13'
 'S|a5|E13|E13|E13|E13|E13|E13|"a5"|"a5"|E13|E13|E13|Double:0|E13|E13'
 'S|5$|E13|E13|E13|E13|E13|E13|"5$"|"5$"|E13|E13|E13|Double:5|E13|E13'
 'S|5-|T|E6|Integer:-5|Long:-5|Single:-5|Double:-5|"5-"|"5-"|"FFFFFFFB"|"37777777773"|"-5"|Double:5|Double:-5|Double:-5'
 'S|5+|T|Byte:5|Integer:5|Long:5|Single:5|Double:5|"5+"|"5+"|"5"|"5"|"\u00205"|Double:5|Double:5|Double:5'
 'S|5e2-|T|E6|Integer:-500|Long:-500|Single:-500|Double:-500|"5e2-"|"5e2-"|"FFFFFE0C"|"37777777014"|"-500"|Double:500|Double:-500|Double:-500'
 'S|NaN|E13|E13|E13|E13|E13|E13|"NaN"|"NaN"|E13|E13|E13|Double:0|E13|E13'
 'S|1/2|E13|E13|E13|E13|E13|E13|"1/2"|"1/2"|E13|E13|E13|Double:1|E13|E13'
 'S|1:2|E13|E13|E13|E13|E13|E13|"1:2"|"1:2"|E13|E13|E13|Double:1|E13|E13'
 'S|1_2|E13|E13|E13|E13|E13|E13|"1_2"|"1_2"|E13|E13|E13|Double:1|E13|E13'
 'S|1\u000B2|E13|E13|E13|E13|E13|E13|"1\u000B2"|"1\u000B2"|E13|E13|E13|Double:1|E13|E13'
 'S|1\u000C2|E13|E13|E13|E13|E13|E13|"1\u000C2"|"1\u000C2"|E13|E13|E13|Double:1|E13|E13'
 'S|1\u30002|E13|E13|E13|E13|E13|E13|"1\u30002"|"1\u30002"|E13|E13|E13|Double:12|E13|E13'
 'S|1\u20032|E13|E13|E13|E13|E13|E13|"1\u20032"|"1\u20032"|E13|E13|E13|Double:1|E13|E13'
 'S|1\u001C2|E13|E13|E13|E13|E13|E13|"1\u001C2"|"1\u001C2"|E13|E13|E13|Double:1|E13|E13'
 'S|\uFF11\uFF12|E13|E13|E13|E13|E13|E13|"\uFF11\uFF12"|"\uFF11\uFF12"|E13|E13|E13|Double:0|E13|E13'
 'S|-\u0009 5|T|E6|Integer:-5|Long:-5|Single:-5|Double:-5|"-\u0009\u00205"|"-\u0009\u00205"|"FFFFFFFB"|"37777777773"|"-5"|Double:-5|Double:-5|Double:-5'
 'S|1\u00852|E13|E13|E13|E13|E13|E13|"1\u00852"|"1\u00852"|E13|E13|E13|Double:1|E13|E13'
)

$format=[Globalization.CultureInfo]::CurrentCulture.NumberFormat
$decimal=$format.NumberDecimalSeparator
$group=$format.NumberGroupSeparator
# The table was made where the decimal sign is a comma and the grouping sign a full stop. On
# another machine a text with one of those signs means another number, and a number with a
# fraction is written and read back by Val differently, so those results are passed over there.
$probed=($decimal -eq ',' -and $group -eq '.')

# The text of a row without its escapes.
function Plain([string]$Text){
 if($Text -ceq '\e'){return ''}
 [regex]::Replace($Text,'\\u([0-9A-F]{4})',{param($m)[string][char][Convert]::ToInt32($m.Groups[1].Value,16)})
}
# A text as the program writes it: its UTF-8 bytes, with every byte that is not a visible ASCII
# character, and the backslash and the bar, as \x and two hexadecimal digits.
function Escaped([string]$Text){
 $builder=New-Object Text.StringBuilder
 foreach($byte in $utf8.GetBytes($Text)){
  if($byte -lt 33 -or $byte -gt 126 -or $byte -eq 92 -or $byte -eq 124){$null=$builder.Append('\x'+$byte.ToString('X2'))}else{$null=$builder.Append([char]$byte)}
 }
 $builder.ToString()
}
# A result of the table as the program writes it.
function Expected([string]$Result){
 if($Result.StartsWith('"')){return '"'+(Escaped (Plain $Result.Substring(1,$Result.Length-2)))+'"'}
 $Result
}

$lines=New-Object 'System.Collections.Generic.List[string]'
foreach($line in @'
' A text with every byte that is not a visible ASCII character written as \x and two digits.
Private Function Escaped(ByVal Value As String) As String
    Dim Bytes() As Byte
    Dim Count As Long
    Dim Index As Long
    Dim Code As Long
    Dim Digits As String
    Dim Result As String
    Text.ToUtf8 Value, Bytes
    Count = BufferPrimitives.ByteStorageLength(Bytes)
    Do While Index < Count
        Code = Bytes(Index)
        If Code < 33 Or Code > 126 Or Code = 92 Or Code = 124 Then
            Digits = Hex(Code)
            If Code < 16 Then Digits = "0" & Digits
            Result = Result & "\x" & Digits
        Else
            Result = Result & Text.FromUtf8(Bytes, Index, 1)
        End If
        Index = Index + 1
    Loop
    Escaped = Result
End Function
' A result: the kind of value and the value.
Private Function Shown(ByVal Result As Variant) As String
    Dim Kind As Long
    Dim Flag As Boolean
    Dim Words As String
    Kind = VarType(Result)
    If Kind = 8 Then
        Words = Result
        Shown = """" & Escaped(Words) & """"
    ElseIf Kind = 11 Then
        Flag = Result
        Shown = "F"
        If Flag Then Shown = "T"
    ElseIf Kind = 0 Then
        Shown = "Empty"
    Else
        Words = "Kind" & Str(Kind)
        If Kind = 2 Then Words = "Integer"
        If Kind = 3 Then Words = "Long"
        If Kind = 4 Then Words = "Single"
        If Kind = 5 Then Words = "Double"
        If Kind = 17 Then Words = "Byte"
        If Kind = 20 Then Words = "LongLong"
        Shown = Words & ":" & Str(Result)
    End If
End Function
' Gives a value to one of the functions and tells the result, or E and the number of the error.
Private Function Apply(ByVal Which As Long, ByVal Value As Variant) As String
    Dim Result As Variant
    Dim Number As String
    On Error GoTo Failed
    Select Case Which
    Case 0: Result = CBool(Value)
    Case 1: Result = CByte(Value)
    Case 2: Result = CInt(Value)
    Case 3: Result = CLng(Value)
    Case 4: Result = CSng(Value)
    Case 5: Result = CDbl(Value)
    Case 6: Result = CStr(Value)
    Case 7: Result = CVar(Value)
    Case 8: Result = Hex(Value)
    Case 9: Result = Oct(Value)
    Case 10: Result = Str(Value)
    Case 11: Result = Val(Value)
    Case 12: Result = Int(Value)
    Case 13: Result = Fix(Value)
    End Select
    Apply = Shown(Result)
    Exit Function
Failed:
    Number = Err.Number
    Apply = "E" & Number
End Function
' Gives one value to every function and writes the results on one line.
Private Sub One(ByVal Label As String, ByVal Value As Variant)
    Dim Which As Long
    Dim Results As String
    Results = Label
    For Which = 0 To 13
        Results = Results & "|" & Apply(Which, Value)
    Next
    Print #1, Results
End Sub
'@ -split "`r?`n"){$lines.Add($line)}

# A procedure holds twelve values at most, because a large procedure cannot be built unoptimized.
$calls=New-Object 'System.Collections.Generic.List[string]'
for($first=0;$first -lt $rows.Count;$first+=12){
 $name='Part'+([int]($first/12)+1)
 $lines.Add("' Some of the values.")
 $lines.Add('Private Sub '+$name+'()')
 foreach($declaration in @('I As Integer','L As Long','Y As Byte','B As Boolean','E As Variant','G As Single','D As Double','S As String','Bytes() As Byte')){$lines.Add('    Dim '+$declaration)}
 for($index=$first;$index -lt [Math]::Min($first+12,$rows.Count);$index++){
  $fields=$rows[$index].Split('|');$kind=$fields[0];$value=$fields[1]
  if($kind -eq 'S'){
   $text=Plain $value
   if($text -match '^[ -!#-~]*$'){$lines.Add('    S = "'+$text+'"')}
   else{
    $bytes=$utf8.GetBytes($text)
    $lines.Add('    If Not BufferPrimitives.TryResizeBytes(Bytes, '+$bytes.Length+', False) Then Exit Sub')
    for($at=0;$at -lt $bytes.Length;$at++){$lines.Add('    Bytes('+$at+') = '+$bytes[$at])}
    $lines.Add('    S = Text.FromUtf8(Bytes, 0, '+$bytes.Length+')')
   }
  }elseif($kind -eq 'D'){
   if($value -match '^-?\d+$'){$value+='#'}
   $lines.Add('    D = '+$value)
  }elseif($kind -ne 'E'){$lines.Add('    '+$kind+' = '+$value)}
  $lines.Add('    One "'+$index+'", '+$kind)
 }
 $lines.Add('End Sub')
 $calls.Add('    '+$name)
}

# What Visual Basic 6 does not have or was not asked: a LongLong, the functions with a type
# character, a Boolean given to a Byte in the other places it can be, and a text whose exponent
# is too large for Val (0 in Visual Basic 6, which loses the digits; error 6 here), and a zero
# with a large exponent as a whole number (error 6 in Visual Basic 6, which gives 0 for it as a
# Double; 0 here).
$other=@(
 @('W = -1','Hex(W)','FFFFFFFFFFFFFFFF'),
 @('W = 0','Hex(-1)','FFFF'),
 @('W = 0','Hex(-1&)','FFFFFFFF'),
 @('W = 0','Hex(&HFFFF)','FFFF'),
 @('W = 0','Hex(&HFFFF&)','FFFF'),
 @('W = 0','Oct(-1)','177777'),
 @('W = -1','Oct(W)','1777777777777777777777'),
 @('W = -9223372036854775807&& - 1','Hex(W)','8000000000000000'),
 @('W = -9223372036854775807&& - 1','Oct(W)','1000000000000000000000'),
 @('W = 4294967296&&','Hex(W)','100000000'),
 @('W = 4294967296&&','Oct(W)','40000000000'),
 @('W = 4294967296&&','Str(W)',' 4294967296'),
 @('W = -5','Str(W)','-5'),
 @('W = -5','Shown(Int(W))','LongLong:-5'),
 @('W = 7','Shown(Fix(W))','LongLong: 7'),
 @('W = 0','Shown(CLngLng("9223372036854775807"))','LongLong: 9223372036854775807'),
 @('W = 0','Shown(CLngLng(2.5))','LongLong: 2'),
 @('W = 0','Shown(CLngLng(3.5))','LongLong: 4'),
 @('W = 0','Apply(14, "9223372036854775808")','E6'),
 @('W = 0','Hex$(255) & Oct$(8) & Str$(1.5)','FF10 1.5'),
 @('W = 0','Apply(11, "1e99999999999")','E6'),
 @('W = 0','Apply(3, "0e99999")','Long: 0'),
 @('B = True: Y = B','Str(Y)',' 255'),
 @('V = True: Y = V','Str(Y)',' 255'),
 @('Y = True','Str(Y)',' 255'),
 @('Y = (1 = 1)','Str(Y)',' 255'),
 @('Y = Echo(True)','Str(Y)',' 255'),
 @('B = False: Y = B','Str(Y)',' 0'),
 @('Y = FromTrue','Str(Y)',' 255')
)
$lines.Add("' A Byte that is given a Boolean.")
$lines.Add('Private Const FromTrue As Byte = True')
$lines.Add("' Gives back the Byte it is given.")
$lines.Add('Private Function Echo(ByVal Value As Byte) As Byte')
$lines.Add('    Echo = Value')
$lines.Add('End Function')
$lines.Add("' Gives a text to CLngLng and tells the result, as Apply does.")
$lines.Add('Private Function Wide(ByVal Value As String) As String')
$lines.Add('    Dim Number As String')
$lines.Add('    On Error GoTo Failed')
$lines.Add('    Wide = Shown(CLngLng(Value))')
$lines.Add('    Exit Function')
$lines.Add('Failed:')
$lines.Add('    Number = Err.Number')
$lines.Add('    Wide = "E" & Number')
$lines.Add('End Function')
for($first=0;$first -lt $other.Count;$first+=12){
 $name='Other'+([int]($first/12)+1)
 $lines.Add("' Some of the other checks.")
 $lines.Add('Private Sub '+$name+'()')
 foreach($declaration in @('W As LongLong','Y As Byte','B As Boolean','V As Variant')){$lines.Add('    Dim '+$declaration)}
 for($index=$first;$index -lt [Math]::Min($first+12,$other.Count);$index++){
  $lines.Add('    '+$other[$index][0])
  $lines.Add('    Print #1, '+$other[$index][1].Replace('Apply(14, ','Wide('))
 }
 $lines.Add('End Sub')
 $calls.Add('    '+$name)
}
$lines.Add('Public Function Main() As Long')
$lines.Add('    Open "results.txt" For Output As #1')
foreach($call in $calls){$lines.Add($call)}
$lines.Add('    Close #1')
$lines.Add('    Main = 42')
$lines.Add('End Function')

# Texts with a pattern of more than 32 bits after the ampersand. Visual Basic 6 has no LongLong and
# gives each kind of variable something else for them (compiler/tests/text-number/README.md says
# what); here such a pattern is a LongLong. Only CStr, CVar and Val are compared for them.
$beyond=@('&H1FFFFFFFF','&H123456789','&O40000000001')
$passed=0
foreach($level in @('0','2')){
 $folder=Join-Path $evidence ('functions-o'+$level);$null=New-Item -ItemType Directory -Path $folder
 [IO.File]::WriteAllText((Join-Path $folder 'Program.bas'),((@('Attribute VB_Name = "Program"')+$lines.ToArray()) -join "`r`n")+"`r`n",$utf8)
 $manifest=Join-Path $folder 'Probe.UBE'
 [IO.File]::WriteAllText($manifest,(@('UBE-Project 1','Name = "Probe"','Kind = "Exe"','Startup = "Main"','DebugInformation = "None"',('Optimization = "'+$level+'"'),'Source = "Program.bas"') -join "`r`n")+"`r`n",$utf8)
 $output=Join-Path $folder 'Probe.exe'
 $result=Run $CompilerExe @('--build',$manifest,$output,'--clang',$Clang) $folder 180000
 Require ($result.Exit -eq 0) ('O'+$level+' did not build: '+$result.Error+$result.Out)
 # Reading a text with a very large or small exponent takes about a second each time (a finding
 # recorded in README.md), and the table holds some twenty of them for eleven functions.
 $result=Run $output @() $folder 900000
 Require ($result.Exit -eq 42) ('O'+$level+' returned '+$result.Exit+', expected 42.')
 $got=[IO.File]::ReadAllLines((Join-Path $folder 'results.txt'),$utf8)
 Require ($got.Count -eq $rows.Count+$other.Count) ('O'+$level+': '+$got.Count+' lines, expected '+($rows.Count+$other.Count)+'.')
 $passed=0
 for($index=0;$index -lt $rows.Count;$index++){
  $fields=$rows[$index].Split('|');$results=$got[$index].Split('|')
  Require ($results.Count -eq 15 -and $results[0] -eq [string]$index) ('O'+$level+': line '+$index+' is ['+$got[$index]+'].')
  $fraction=($fields[1].Contains(',') -or $fields[1].Contains('.'))
  for($which=0;$which -lt 14;$which++){
   $want=Expected $fields[$which+2]
   if(-not $probed){
    if($fields[0] -eq 'S' -and $fraction){continue}
    if($fields[8].Contains(',') -and ($which -eq 6 -or $which -eq 11)){continue}
   }
   if(($beyond -ccontains $fields[1]) -and $which -ne 6 -and $which -ne 7 -and $which -ne 11){continue}
   $have=[regex]::Replace($results[$which+1],'^(\w+): ','$1:')
   Require ($have -ceq $want) ('O'+$level+': '+$functions[$which]+' of the '+$fields[0]+' value ['+$fields[1]+'] gave ['+$have+'], expected ['+$want+'].')
   $passed++
  }
 }
 for($index=0;$index -lt $other.Count;$index++){
  $have=$got[$rows.Count+$index]
  Require ($have -ceq $other[$index][2]) ('O'+$level+': '+$other[$index][1]+' after '+$other[$index][0]+' gave ['+$have+'], expected ['+$other[$index][2]+'].')
 }
}
Write-Output "PASS $script:assertions assertions: $($rows.Count) values give $passed results in CBool, CByte, CInt, CLng, CSng, CDbl, CStr, CVar, Hex, Oct, Str, Val, Int and Fix as Visual Basic 6 gives them (decimal sign $decimal, grouping sign $group); $($other.Count) more for LongLong, the names with a type character and a Boolean given to a Byte; evidence: $evidence"
