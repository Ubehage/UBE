$ErrorActionPreference = 'Stop'
# Generates the callable-name ledger and checks coverage against independent indexes.
$root = Split-Path $PSScriptRoot -Parent
$runtime = Get-Content (Join-Path $root 'vb6-runtime-metadata.json') -Raw | ConvertFrom-Json
$objects = Get-Content (Join-Path $root 'vb6-objects-metadata.json') -Raw | ConvertFrom-Json
$rows = @{}
$subs = 'AppActivate Beep ChDir ChDrive DeleteSetting FileCopy Kill MkDir Randomize Reset RmDir SaveSetting SendKeys SetAttr Width Load Unload SavePicture' -split ' '
$platform = 'Command CurDir Dir Environ EOF FileAttr FileDateTime FileLen FreeFile GetAttr Loc LOF Seek Input InputB Date Time Now Timer Shell GetAllSettings GetSetting ChDir ChDrive FileCopy Kill MkDir Reset RmDir SetAttr SaveSetting DeleteSetting' -split ' '
$ui = 'AppActivate Beep DoEvents IMEStatus InputBox MsgBox SendKeys LoadPicture LoadResPicture SavePicture Load Unload' -split ' '
$decisions = 'CallByName CreateObject GetObject IsMissing CVErr IsError MacID MacScript Calendar VarPtr StrPtr ObjPtr' -split ' '
$metadata = 'Array LBound UBound Len LenB IsArray IsEmpty IsNull IsObject TypeName VarType Erl Err' -split ' '
# Names that UBECore declares today, read from the library source so the ledger cannot claim more or less than exists.
$built = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
foreach ($file in Get-ChildItem (Join-Path $root 'src') -Recurse -Include '*.bas','*.cls') {
    foreach ($match in [regex]::Matches([IO.File]::ReadAllText($file.FullName), '(?mi)^[ \t]*Public[ \t]+(?:Intrinsic[ \t]+)?(?:Function|Sub)[ \t]+([A-Za-z_][A-Za-z0-9_]*)')) { [void]$built.Add($match.Groups[1].Value) }
}
foreach ($type in @($runtime.types | Where-Object kind -eq 'TKIND_MODULE') + @($objects.types | Where-Object type -eq 'VBGlobal')) {
    foreach ($member in $type.members) {
        $name = $member.name
        if ($name -match '^_B_(str|var)_(.+)$') {
            $name = $Matches[2]
            if ($Matches[1] -eq 'str') { $name += '$' }
        }
        if (-not $rows.ContainsKey($name)) { $rows[$name] = [pscustomobject]@{name=$name; group=$type.type; evidence='type library'; shape='Function'; owner='UBECore'; note='Not built yet.'} }
        $row = $rows[$name]
        $base = $name.TrimEnd('$')
        if ($base -in $subs) { $row.shape = 'Statement / Sub' }
        if ($member.kind -like '*PROPERTY*') { $row.shape = 'Property / accessor' }
        if ($base -in $platform) { $row.owner='UBECore + platform'; $row.note='Portable public contract; OS access behind target adapter.' }
        if ($base -in $ui) { $row.owner='UI/platform library'; $row.note='Framework service; not compiler algorithm. Package placement proposed.' }
        if ($base -in $metadata) { $row.owner='UBECore + compiler metadata'; $row.note='Compiler supplies type/storage/error metadata; library owns public operation.' }
        if ($base -in $decisions) { $row.owner='Decision required'; $row.note='Not decided yet how this fits UBE; needs the owner.' }
        if ($base -match '^(AscB|AscW|ChrB|ChrW|InStrB|LeftB|RightB|MidB|LenB|InputB|StrConv)$') { $row.note='Specify byte/Unicode/encoding behavior explicitly; do not expose host string layout.' }
        if ($base -in @('LoadResData','LoadResString')) { $row.note='Use the native UBR resource contract; VB6 RES is import compatibility.' }
        if ($base -in @('LoadPictureOld','LoadResStringOld')) { $row.owner='Historical ABI only'; $row.note='Hidden/restricted legacy entry; not an additional public source function.' }
        if ($base -in @('App','Screen','Clipboard','Printer','Forms','Printers','Licenses')) { $row.owner='Framework object'; $row.note='Global object/property, not a function. COM licensing requires separate decision.' }
    }
}
# Compiler-supplied calls do not all appear in the runtime type library.
foreach ($name in @('LBound','UBound','Spc','Tab')) {
    $rows[$name] = [pscustomobject]@{name=$name; group='Language call forms'; evidence='Microsoft function index'; shape='Function / special call'; owner='UBECore + compiler metadata'; note='Array-bound metadata or Print-format context; not general compiler algorithms.'}
}
# These String-returning spellings require direct VB6 compile evidence.
foreach ($name in @('Dir$','InputBox$','TypeName$','MonthName$','WeekdayName$','Replace$','StrReverse$','Join$','FormatCurrency$','FormatDateTime$','FormatNumber$','FormatPercent$','GetSetting$','CStr$')) {
    $rows[$name] = [pscustomobject]@{name=$name; group='String spellings'; evidence='VB6 compile probe'; shape='Function'; owner=$rows[$name.TrimEnd('$')].owner; note='String-returning source spelling, checked against VB6. One function with its plain name (lang-doc/language-spec.md section 3.8).'}
}
# Names the compiler supplies itself (compiler/tests/array-bounds, compiler/tests/numbered-files) are built too.
foreach ($name in @('LBound','UBound','Spc','Tab','Seek','Err')) { [void]$built.Add($name) }
# A name the library declares is built, whatever the classification above proposed for it.
foreach ($row in $rows.Values) {
    if ($built.Contains($row.name.TrimEnd('$'))) {
        if ($row.owner -eq 'Decision required') { $row.owner = 'UBECore' }
        $row.note = 'Built.'
    }
}
$expected = 'Abs Array Asc Atn CallByName Choose Chr Command Cos CreateObject CurDir CVErr Date DateAdd DateDiff DatePart DateSerial DateValue Day DDB Dir DoEvents Environ EOF Error Exp FileAttr FileDateTime FileLen Filter Fix Format FormatCurrency FormatDateTime FormatNumber FormatPercent FreeFile FV GetAllSettings GetAttr GetObject GetSetting Hex Hour IIf IMEStatus Input InputBox InStr InStrRev Int IPmt IRR IsArray IsDate IsEmpty IsError IsMissing IsNull IsNumeric IsObject Join LBound LCase Left Len Loc LOF Log LTrim MacID MacScript Mid Minute MIRR Month MonthName MsgBox Now NPer NPV Oct Partition Pmt PPmt PV QBColor Rate Replace RGB Right Rnd Round RTrim Second Seek Sgn Shell Sin SLN Space Spc Split Sqr Str StrComp StrConv String StrReverse Switch SYD Tab Tan Time Timer TimeSerial TimeValue Trim TypeName UBound UCase Val VarType Weekday WeekdayName Year CBool CByte CCur CDate CDbl CDec CInt CLng CSng CStr CVar CVDate' -split ' '
$missing = @($expected | Where-Object { -not $rows.ContainsKey($_) })
if ($missing.Count) { throw "Reference functions missing: $($missing -join ', ')" }
$lines = @('# VB6 runtime name inventory', '', 'Generated by `tools/build-vb6-inventory.ps1`; edit classification rules there.', '',
'Every VB6 runtime function, with where it is to live in UBE. A row says "Built" when the library source declares that name today or the compiler supplies it (`LBound`, `UBound`, `Spc`, `Tab`, `Seek`, `Err`); every other row is not built yet. Every extracted runtime module member and VBGlobal member is represented, including hidden entries. Dollar variants have separate rows. Property accessors collapse by source name.', '',
'Sources and scope: [inventory guide](INVENTORY.md). Raw metadata records preserve original member names, accessor kinds, flags and parameter names; parameter names are not complete signatures.', '',
'| Name | VB6 group | Source form | UBE owner | Evidence | Boundary / remaining work |', '|---|---|---|---|---|---|')
foreach ($row in $rows.Values | Sort-Object name) { $lines += '| `' + $row.name + '` | ' + $row.group + ' | ' + $row.shape + ' | ' + $row.owner + ' | ' + $row.evidence + ' | ' + $row.note + ' |' }
$lines += @('', "Coverage: $($rows.Count) distinct source/metadata names; $($expected.Count) independently listed function names accounted for.")
function AdditionStatus($name, $waiting) { if ($built.Contains($name)) { 'Built' } else { $waiting } }
$lines += @('', '## Additions beyond VB6', '',
'These UBECore functions come from VBA7 for the types UBE adds (lang-doc/language-spec.md section 3.3). They are not counted above; see [contracts](INVENTORY.md#additions-beyond-vb6).', '',
'| Function | Origin | UBE owner | Result | Status |', '|---|---|---|---|---|',
('| `CLngLng(expression)` | VBA7 | UBECore | `LongLong` | ' + (AdditionStatus 'CLngLng' 'Not built yet') + ' |'),
('| `CLngPtr(expression)` | VBA7 | UBECore | `LongPtr` | ' + (AdditionStatus 'CLngPtr' 'Not built yet; waits for `LongPtr`') + ' |'))
$lines | Set-Content (Join-Path $root 'VB6-RUNTIME-INVENTORY.md') -Encoding UTF8
Write-Output "PASS: $($rows.Count) names; all $($expected.Count) independent function-index/conversion names accounted for."
