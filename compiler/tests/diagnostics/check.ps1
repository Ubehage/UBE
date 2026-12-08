# Gate "diagnostics" (Target-Design 6.20 and 9.3), VB6 build: the seed reports each fault
# with its code, line and column, as "path(line,column): error UBEnnnn: text", and ends
# with exit code 1. It starts with P0 (loading the project, 6.2): one project file per
# code UBE1001-UBE1016; then valid projects, which load with no diagnostic and stop with
# exit code 2 where the passes after loading are not built yet, naming the count of files
# read (the compiler's own Compiler.UBE among them); then cut and corrupted project files,
# which must end with a diagnostic or a load, never with a crash, a hang or an internal
# error. Each later pass adds its codes here.
#
# The checks compare codes and positions, never the wording (6.20).
# Gate sources: compiler/src/ compiler/host/ compiler/Compiler.UBE bootstrap/ std-lib/UBECore.UBE std-lib/src/
. (Join-Path $PSScriptRoot '..\support\gate-support.ps1')
$folder = New-GateFolder 'diagnostics'
$seed = New-SeedBuild -Folder (Join-Path $folder 'seed')
$root = New-FakeRoot -Parent $folder -SeedExe $seed
$exe = Join-Path $root 'bootstrap\bin\UBE-Bootstrap.exe'
$work = Join-Path $root 'work'
$utf8 = New-Object System.Text.UTF8Encoding($false)
$notBuilt = "the compiler's passes are not built yet after binding"

# Writes text as UTF-8 without a byte-order mark.
function Write-Text([string]$Path, [string]$Text) {
    $parent = Split-Path $Path -Parent
    if (-not (Test-Path -LiteralPath $parent)) { $null = New-Item -ItemType Directory -Path $parent }
    [IO.File]::WriteAllText($Path, $Text, $utf8)
}
# A project text from lines joined by CR LF.
function Join-Lines([string[]]$Lines) { return (($Lines -join "`r`n") + "`r`n") }
# The diagnostics in a run's error stream as "UBEcode(line,column)", in the order written.
function Get-Diagnostics($Run) {
    return @([regex]::Matches($Run.Error, '\((\d+),(\d+)\): error UBE(\d+): ') | ForEach-Object { "UBE$($_.Groups[3].Value)($($_.Groups[1].Value),$($_.Groups[2].Value))" })
}

# Runs the seed on a project and checks that it reports exactly the expected diagnostics,
# in that order, with exit code 1. Text is written to work\<name>.UBE unless Path is given.
# The run is kept in $script:LastRun.
function Test-Faults([string]$Description, [string]$Name, [string]$Text, [string[]]$Expected, [string[]]$Arguments = @(), [string]$Path = '', [string]$Program = $exe, [byte[]]$Bytes = $null) {
    if (-not $Path) {
        $Path = Join-Path $work "$Name.UBE"
        if ($Bytes) { [IO.File]::WriteAllBytes($Path, $Bytes) } else { Write-Text $Path $Text }
    }
    $run = Invoke-Program -Path $Program -Arguments (@($Path) + $Arguments) -WorkingDirectory $work
    $found = @(Get-Diagnostics $run)
    $ok = (-not $run.TimedOut) -and $run.ExitCode -eq 1 -and (($found -join ' ') -eq ($Expected -join ' '))
    Test-Check $ok "$Description`: $($Expected -join ' ')" ("found: $($found -join ' ')`n" + (Format-Run $run))
    $script:LastRun = $run
}
# Runs the seed on a project that must load and scan with no diagnostic: exit code 2 and
# the count of source files read from the project and from the library; with
# /dump:tokens, exit code 0 and one dumped file per project file (the library's are not
# dumped unless the project is the library).
function Test-Loads([string]$Description, [string]$Path, [int]$ProjectFiles, [int]$LibraryFiles, [string[]]$Arguments = @(), [string]$Text = '') {
    if ($Text) { Write-Text $Path $Text }
    $run =Invoke-Program -Path $exe -Arguments (@($Path) + $Arguments) -WorkingDirectory $work
    $clean = (-not $run.TimedOut) -and (@(Get-Diagnostics $run).Count -eq 0)
    if ($Arguments -contains '/dump:tokens') {
        $dumped = @([regex]::Matches($run.Output, '(?m)^== ')).Count
        $ok = $clean -and $run.ExitCode -eq 0 -and $dumped -eq $ProjectFiles
        Test-Check $ok "$Description loads and dumps the tokens of its $ProjectFiles files" (Format-Run $run)
    } else {
        $counts = "($ProjectFiles source files of the project and $LibraryFiles of the library were read)"
        $ok = $clean -and $run.ExitCode -eq 2 -and $run.Error.Contains($notBuilt) -and $run.Error.Contains($counts)
        Test-Check $ok "$Description loads: $ProjectFiles project and $LibraryFiles library files" (Format-Run $run)
    }
}

$libraryCount = @([IO.File]::ReadAllLines((Join-Path $root 'std-lib\UBECore.UBE')) | Where-Object { $_ -match '^\s*Source\s*=' }).Count
$header = 'UBE-Project 1'
$hello = @('Name = "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')

# ---- the codes of P0 -------------------------------------------------------------------
Test-Faults 'UBE1001 no header line' 'h1' (Join-Lines $hello) @('UBE1001(1,1)')
Test-Faults 'UBE1001 a wrong header after a comment and a blank line' 'h2' (Join-Lines (@("' a comment", '', '  UBE-Project 2') + $hello)) @('UBE1001(3,3)')
Test-Faults 'UBE1001 an empty file' 'h3' '' @('UBE1001(1,1)')
Test-Faults 'UBE1002 no equals sign' 'l1' (Join-Lines @($header, 'Name "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1009(1,1)', 'UBE1002(2,6)')
Test-Faults 'UBE1002 no closing quote' 'l2' (Join-Lines @($header, 'Name = "Hello', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1009(1,1)', 'UBE1002(2,14)')
Test-Faults 'UBE1002 text after the value' 'l3' (Join-Lines @($header, 'Name = "Hello" x', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1009(1,1)', 'UBE1002(2,16)')
Test-Faults 'UBE1002 a value without quotes' 'l4' (Join-Lines @($header, 'Name = Hello', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1009(1,1)', 'UBE1002(2,8)')
Test-Faults 'UBE1003 Name given twice' 'k2' (Join-Lines (@($header) + $hello + @('  Name = "Other"'))) @('UBE1003(6,3)')
Test-Faults 'UBE1004 a name starting with a digit' 'n1' (Join-Lines @($header, 'Name = "1Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1004(2,9)')
Test-Faults 'UBE1004 a name with a space' 'n2' (Join-Lines @($header, 'Name = "Hel lo"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1004(2,9)')
Test-Faults 'UBE1004 a name of 129 characters' 'n3' (Join-Lines @($header, ('Name = "' + ('A' * 129) + '"'), 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1004(2,9)')
Test-Faults 'UBE1005 a wrong Kind, Optimization and DebugInformation' 'v1' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Dll"', 'Startup = "Main"', 'Source = "Hello.bas"', 'Optimization = "3"', 'DebugInformation = "Some"')) @('UBE1005(3,9)', 'UBE1005(6,17)', 'UBE1005(7,21)')
Test-Faults 'UBE1005 Startup naming a form' 'v2' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Startup = "Form1"', 'Source = "Hello.bas"')) @('UBE1005(4,12)')
Test-Faults 'UBE1006 a Library with Startup after Kind' 's1' (Join-Lines @($header, 'Name = "Lib"', 'Kind = "Library"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1006(4,1)')
Test-Faults 'UBE1006 a Library with Startup before Kind' 's2' (Join-Lines @($header, 'Name = "Lib"', 'Startup = "Main"', 'Kind = "Library"', 'Source = "Hello.bas"')) @('UBE1006(4,9)')
Test-Faults 'UBE1007 Reference and Resource' 'u1' (Join-Lines (@($header) + $hello + @('Reference = "Other.UBE"', 'Resource = "Hello.UBR"'))) @('UBE1007(6,1)', 'UBE1007(7,1)')
Test-Faults 'UBE1008 an unknown key' 'u2' (Join-Lines (@($header) + $hello + @('Colour = "Blue"'))) @('UBE1008(6,1)')
Test-Faults 'UBE1009 no Name, no Source' 'm1' (Join-Lines @($header, 'Kind = "Exe"', 'Startup = "Main"')) @('UBE1009(1,1)', 'UBE1009(1,1)')
Test-Faults 'UBE1009 an Exe without Startup' 'm2' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Source = "Hello.bas"')) @('UBE1009(1,1)')
Test-Faults 'UBE1010 a control character' 'c1' (Join-Lines @($header, ('Name = "He' + [char]7 + 'llo"'), 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"')) @('UBE1010(2,11)')
Test-Faults 'UBE1010 a CR without LF' 'c2' ($header + "`r`n" + 'Name = "Hello"' + "`r" + 'Kind = "Exe"' + "`r`n") @('UBE1010(2,15)')
$bad = [Text.Encoding]::ASCII.GetBytes((Join-Lines (@($header) + $hello)))
$bad[25] = 0xC3
Test-Faults 'UBE1010 bytes that are not UTF-8' 'c3' '' @('UBE1010(1,1)') -Bytes $bad
Test-Faults 'UBE1011 a path with * and a colon inside' 'p1' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "He*llo.bas"', 'Source = "sub:Hello.bas"')) @('UBE1011(5,11)', 'UBE1011(6,11)')
Test-Faults 'UBE1012 a form and a text file' 'p2' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"', 'Source = "Form1.frm"', 'Source = "Notes.txt"')) @('UBE1012(6,11)', 'UBE1012(7,11)')
Test-Faults 'UBE1013 one file listed twice under three spellings' 'p3' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"', 'Source = "HELLO.BAS"', 'Source = ".\sub\..\Hello.bas"')) @('UBE1013(6,11)', 'UBE1013(7,11)')
Test-Faults 'UBE1014 a source file that does not exist' 'p4' (Join-Lines @($header, 'Name = "Hello"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Hello.bas"', 'Source = "Missing.bas"')) @('UBE1014(6,11)')
Test-Faults 'UBE1016 a Library built without /dump' 'b1' (Join-Lines @($header, 'Name = "Lib"', 'Kind = "Library"', 'Source = "Hello.bas"')) @('UBE1016(3,9)')
Test-Faults 'UBE1005 a CodePage that is no code page' 'cp1' (Join-Lines (@($header) + $hello + @('CodePage = "99999"', 'CodePage = "abc"'))) @('UBE1005(6,13)', 'UBE1003(7,1)')
# P3: each scanner fault once, in one source file, with /dump:tokens so that the build stops
# after the scanner (the lines are no module, so the parser would refuse them).
Write-Text (Join-Path $work 'Scan.bas') (Join-Lines @(('x = 1 ' + [char]0xA4 + ' 2'), 's = "abc', ('n' * 256), "y = 1 + _ ' c", 'z = 2'))
Test-Faults 'UBE1101-UBE1104 an invalid character, an open string, a 256-character name, a comment after _' 'sc1' (Join-Lines @($header, 'Name = "Scan"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Scan.bas"')) @('UBE1101(1,7)', 'UBE1102(2,5)', 'UBE1103(3,1)', 'UBE1104(4,9)') -Arguments @('/dump:tokens')
# P4: the parser's codes, in one source file, each at its position; a missing End If is
# reported at its If. Then 300 nested brackets, past the seed's limit of 512 expression
# levels (two per bracket): "nesting too deep" at the 257th bracket, never a crash.
Write-Text (Join-Path $work 'Parse.bas') (Join-Lines @('Sub A()', '    Next', '    If x Then', '        y = 1 2', 'End Sub', 'x = 1', 'Sub B()', '    Type T',
    '    For i = 1 5', '    Next', '    z = )', '    5 + 3', 'End Sub'))
Test-Faults 'UBE1201-UBE1207 the parser''s faults' 'ps1' (Join-Lines @($header, 'Name = "Parse"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Parse.bas"')) @(
    'UBE1204(2,5)', 'UBE1205(3,5)', 'UBE1202(4,15)', 'UBE1206(6,1)', 'UBE1207(8,5)', 'UBE1202(9,15)', 'UBE1202(11,9)', 'UBE1201(12,7)')
Write-Text (Join-Path $work 'Deep.bas') (Join-Lines @('Sub D()', ('x = ' + ('(' * 300) + '1' + (')' * 300)), 'End Sub'))
Test-Faults 'UBE1208 nesting past the seed''s limit' 'ps2' (Join-Lines @($header, 'Name = "Deep"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Deep.bas"')) @('UBE1208(2,261)')
Write-Text (Join-Path $work 'Intrinsic.bas') (Join-Lines @('Intrinsic Sub Q()', '    Attribute Q.UBE_Intrinsic = "pause"', '    x = 1', 'End Sub'))
Test-Faults 'UBE1209 a statement in an Intrinsic procedure' 'ps3' (Join-Lines @($header, 'Name = "Intr"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Intrinsic.bas"')) @('UBE1209(3,5)')
# P2: #If and #Const, each fault once, with /dump:tokens. The directives' faults are at the
# line's #, a duplicate #Const at its name, a constant value's fault at the expression
# (UBE4000 plus VB6's error number); every #If, #ElseIf and #Const is worked out, also in
# a left-out part. An #If left open is reported at its line.
Write-Text (Join-Path $work 'Dir.bas') (Join-Lines @('#Else', '#End If', '#If 1 Then', '#Else', '#ElseIf 1 Then', '#End If',
    '#Const A = 1', '#Const A = 2', '#If 1 / 0 Then', '#End If', '#Const B = "a" Like "["', '#If Len("a") Then', '#End If',
    '#If Nothing Then', '#End If', '#If Null Then', '#End If', '#If 1E308 * 10 Then', '#End If', '#If "abc" Then', '#End If',
    '#Const C = New Foo', '#If 1 Then'))
Test-Faults 'UBE1301-UBE1304, UBE2001, UBE4001, UBE4002 and constant values in #If and #Const' 'd1' (Join-Lines @($header, 'Name = "Dir"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Dir.bas"')) @(
    'UBE1302(1,1)', 'UBE1303(2,1)', 'UBE1304(5,1)', 'UBE2001(8,8)', 'UBE4011(9,5)', 'UBE4093(11,12)', 'UBE4001(12,5)', 'UBE4425(14,5)',
    'UBE4094(16,5)', 'UBE4006(18,5)', 'UBE4013(20,5)', 'UBE4002(22,12)', 'UBE1301(23,1)') -Arguments @('/dump:tokens')
# P5: a name declared twice in a module is reported where VB6 reports it (at the variable,
# which VB6 takes after the procedures); in a procedure at the second declaration, a label
# too.
Write-Text (Join-Path $work 'Decl.bas') (Join-Lines @('Dim A As Long', 'Sub A()', 'End Sub', 'Sub P(B As Long)', '    Dim B As Long', 'L:', 'L:', 'End Sub'))
Test-Faults 'UBE2002, UBE2003 names declared twice' 'dc1' (Join-Lines @($header, 'Name = "Decl"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Decl.bas"')) @(
    'UBE2002(1,5)', 'UBE2003(5,9)', 'UBE2003(7,1)')
# P6: the codes the gate "constants" cannot meet in VB6's cases: a member an Enum does not
# have (at the member's name) and New with a type that is no class (at the type's name).
# The other P6 codes are checked there, against VB6.
Write-Text (Join-Path $work 'Declare.bas') (Join-Lines @('Private Type T', '    X As Long', 'End Type', 'Private Enum E', '    A', 'End Enum', 'Dim V As New T', 'Const K = E.Z'))
Test-Faults 'UBE3004, UBE3005 a member not found, New with a record' 'dc2' (Join-Lines @($header, 'Name = "Declare"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Declare.bas"')) @(
    'UBE3005(7,14)', 'UBE3004(8,13)')
Test-Faults 'UBE1005 a ConditionalConstants value beyond -32768 to 32767' 'd2' (Join-Lines (@($header) + $hello + @('ConditionalConstants = "A = 1 : B = 70000"'))) @('UBE1005(6,25)')
Write-Text (Join-Path $work 'Long.bas') (Join-Lines @(('n' * 255) + ' = 1'))
Test-Loads 'a name of 255 characters' (Join-Path $work 'long1.UBE') 1 $libraryCount -Arguments @('/dump:tokens') -Text (Join-Lines @($header, 'Name = "Long"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "Long.bas"'))
Test-Faults '/maxerrors 1 with three errors' 'x1' (Join-Lines @($header, 'Name = "1"', 'Kind = "Dll"', 'Colour = "Blue"', 'Source = "Hello.bas"')) @('UBE1004(2,9)') -Arguments @('/maxerrors', '1')
Test-Check ($script:LastRun.Error -match '2 more errors are not shown') '/maxerrors 1: the rest is counted' (Format-Run $script:LastRun)

# A library whose project is wrong, or lists a file that is missing: reported in
# std-lib\UBECore.UBE.
$badRoot = New-FakeRoot -Parent (Join-Path $folder 'badlib') -SeedExe $seed
$badExe = Join-Path $badRoot 'bootstrap\bin\UBE-Bootstrap.exe'
$badLibrary = Join-Path $badRoot 'std-lib\UBECore.UBE'
Write-Text $badLibrary (Join-Lines @($header, 'Name = "UBECore"', 'Kind = "Exe"', 'Startup = "Main"', 'Source = "src\portable\SoftFloat.bas"'))
Test-Faults 'UBE1015 a library project that is not a Library' 'lib1' '' @('UBE1015(3,9)') -Path (Join-Path $badRoot 'work\Hello.UBE') -Program $badExe
Test-Check ($script:LastRun.Error -match '(?m)^std-lib\\UBECore\.UBE\(3,9\): error UBE1015') 'UBE1015 is shown in std-lib\UBECore.UBE' (Format-Run $script:LastRun)
Write-Text $badLibrary (Join-Lines @($header, 'Name = "UBECore"', 'Kind = "Library"', 'Source = "src\portable\SoftFloat.bas"', 'Source = "src\portable\Missing.bas"'))
Test-Faults 'UBE1014 a library source that does not exist' 'lib2' '' @('UBE1014(5,11)') -Path (Join-Path $badRoot 'work\Hello.UBE') -Program $badExe
Test-Check ($script:LastRun.Error -match '(?m)^std-lib\\UBECore\.UBE\(5,11\): error UBE1014.*std-lib\\src\\portable\\Missing\.bas') 'UBE1014 in the library names the file as std-lib\ and the path written' (Format-Run $script:LastRun)

# ---- valid projects --------------------------------------------------------------------
Test-Loads 'the fake root''s Hello.UBE' (Join-Path $work 'Hello.UBE') 1 $libraryCount
Write-Text (Join-Path $work 'shared\Common.bas') "Attribute VB_Name = `"Common`"`r`n"
Write-Text (Join-Path $work 'app\sub\Two.cls') "VERSION 1.0 CLASS`r`n"
$absolute = Join-Path $work 'Hello.bas'
$softFloat = Join-Path $root 'std-lib\src\portable\SoftFloat.bas'
Write-Text (Join-Path $work 'app\App.UBE') ("$([char]0xFEFF)' A project with every form of path.`n" + (@(
    "  ube-project 1", "", "NAME=`"App`"", "`tkind = `"EXE`"  ", "startup = `"main`"", "Source = `"..\shared\Common.bas`"",
    "Source = `"sub/Two.cls`"", "Source = `"$absolute`"", "Source = `"$softFloat`"", "optimization = `"S`"", "DebugInformation = `"line`"") -join "`n") + "`n")
Test-Loads 'paths outside the folder, with /, absolute, a library file, keys and words in any case, LF lines, a mark' (Join-Path $work 'app\App.UBE') 4 ($libraryCount - 1)
Test-Loads 'a Library with /dump:tokens' (Join-Path $work 'b1.UBE') 1 $libraryCount @('/dump:tokens')
Test-Loads 'the library''s own project with /dump:tokens' (Join-Path $root 'std-lib\UBECore.UBE') $libraryCount 0 @('/dump:tokens')
$repo = Get-UbeRoot
$compilerSources = @([IO.File]::ReadAllLines((Join-Path $repo 'compiler\Compiler.UBE')) | Where-Object { $_ -match '^\s*Source\s*=' }).Count
$repoLibrary = @([IO.File]::ReadAllLines((Join-Path $repo 'std-lib\UBECore.UBE')) | Where-Object { $_ -match '^\s*Source\s*=' }).Count
# The compiler's own source through P6 (/dump:symbols ends the build there) with no
# diagnostic. Binding it (P7) needs the UBE host and the VB6 functions of the library,
# which later steps bring (compiler\Progress.md).
$run = Invoke-Program -Path $exe -Arguments @((Join-Path $repo 'compiler\Compiler.UBE'), '/root', $repo, '/dump:symbols') -WorkingDirectory $work
$ownFiles = @([regex]::Matches($run.Output, '(?m)^== ')).Count
Test-Check ((-not $run.TimedOut) -and $run.ExitCode -eq 0 -and @(Get-Diagnostics $run).Count -eq 0 -and $ownFiles -eq $compilerSources) "the compiler's own Compiler.UBE ($compilerSources files, $repoLibrary of the library) passes P0-P6 with no diagnostic" ("$ownFiles files dumped`n" + (Format-Run $run))

# ---- never a crash: cut and corrupted project files -----------------------------------
$random = New-Object System.Random 20261207
$valid = [Text.Encoding]::UTF8.GetBytes((Join-Lines (@($header) + $hello + @('Optimization = "2"', 'DebugInformation = "Full"'))))
$failures = @()
for ($index = 0; $index -lt 150; $index++) {
    $bytes = [byte[]]$valid.Clone()
    switch ($index % 3) {
        0 { $bytes = $bytes[0..($random.Next(0, $bytes.Length - 1))] }
        1 { for ($change = 0; $change -lt 3; $change++) { $bytes[$random.Next(0, $bytes.Length)] = [byte]$random.Next(0, 256) } }
        2 { $at = $random.Next(0, $bytes.Length - 8); $piece = $bytes[$at..($at + 7)]; $bytes = $bytes[0..($at)] + $piece + $bytes[($at + 1)..($bytes.Length - 1)] }
    }
    $path = Join-Path $work 'fuzz.UBE'
    [IO.File]::WriteAllBytes($path, [byte[]]$bytes)
    $run = Invoke-Program -Path $exe -Arguments @($path) -WorkingDirectory $work -TimeoutSeconds 30
    $ended = (-not $run.TimedOut) -and ($run.ExitCode -eq 1 -or $run.ExitCode -eq 2) -and ($run.Error -notmatch 'internal compiler error|Run-time error')
    if ($run.ExitCode -eq 1 -and @(Get-Diagnostics $run).Count -eq 0) { $ended = $false }
    if (-not $ended) { $failures += "case $index ($([BitConverter]::ToString([byte[]]$bytes))): $(Format-Run $run)" }
}
Test-Check ($failures.Count -eq 0) '150 cut and corrupted project files: each ends with diagnostics (exit 1) or loads (exit 2), never a crash, hang or internal error' ($failures -join "`n")
Complete-Gate
