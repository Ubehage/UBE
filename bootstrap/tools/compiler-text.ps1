# Rebuilds or verifies compiler/src/CompilerText.bas from the readable catalog compiler/text/catalog.json.
param([switch]$Write)
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
$jsonPath = Join-Path $root 'compiler/text/catalog.json'
$sourcePath = Join-Path $root 'compiler/src/CompilerText.bas'
$utf8 = New-Object Text.UTF8Encoding($false,$true)
$json = [IO.File]::ReadAllText($jsonPath,$utf8)
if (-not $json.TrimStart().StartsWith('[')) { throw 'Text catalog must be an ordered JSON array of groups.' }
try { $groups = ConvertFrom-Json -InputObject $json } catch { throw "Text catalog is not valid JSON: $($_.Exception.Message.Split([char]10)[0])" }

# Seven bytes fit in one positive LongLong, so one source line carries seven characters.
$bytesPerWord = 7

# Names the generated module itself declares; a catalog entry may not reuse them.
$reserved = @('TextCount','BytesPerWord','Length','Character','TryAppend','TryCopy','PackedWord','PackedByte','Id','Index','Position','Buffer','Used','Value','Count','Word','Divisor','Capacity')
$keywords = [IO.File]::ReadAllText((Join-Path $root 'compiler/src/SyntaxTokens.bas'),$utf8)
foreach ($match in [regex]::Matches($keywords,'(?m)^Public Const Kw([A-Za-z0-9]+) As Long')) { $reserved += $match.Groups[1].Value }

$seenGroups = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$seenNames = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
$constants = New-Object 'System.Collections.Generic.List[string]'
$tables = New-Object 'System.Collections.Generic.List[string]'
$names = New-Object 'System.Collections.Generic.List[string]'
$lengthStatements = New-Object 'System.Collections.Generic.List[string]'
$wordFunctions = New-Object 'System.Collections.Generic.List[string]'
$id = 0
$byteCount = 0
foreach ($group in $groups) {
    $properties = @($group.PSObject.Properties.Name)
    if ($properties.Count -ne 2 -or 'group' -notin $properties -or 'texts' -notin $properties) { throw 'Catalog groups require exactly group and texts.' }
    if ($group.group -isnot [string] -or $group.group -cnotmatch '^[A-Z][A-Za-z0-9]{0,63}$') { throw "Invalid group name: $($group.group)" }
    if (-not $seenGroups.Add($group.group)) { throw "Duplicate group name: $($group.group)" }
    $texts = @($group.texts)
    if ($texts.Count -eq 0) { throw "Group has no texts: $($group.group)" }
    $constants.Add('')
    foreach ($item in $texts) {
        $properties = @($item.PSObject.Properties.Name)
        if ($properties.Count -ne 2 -or 'name' -notin $properties -or 'text' -notin $properties) { throw "Text entries require exactly name and text: group $($group.group)" }
        if ($item.name -isnot [string] -or $item.text -isnot [string]) { throw "Text name/text must be strings: group $($group.group)" }
        if ($item.name -cnotmatch '^[A-Z][A-Za-z0-9]{0,63}$') { throw "Invalid text name: $($group.group) $($item.name)" }
        $name = $group.group + $item.name
        if ($name -in $reserved) { throw "Reserved text name: $name" }
        if (-not $seenNames.Add($name)) { throw "Duplicate text name: $name" }
        $text = $item.text
        if ($text.Length -eq 0 -or $text.Length -gt 1024) { throw "Text length outside 1..1024: $name" }
        $shown = New-Object Text.StringBuilder
        foreach ($character in $text.ToCharArray()) {
            $code = [int]$character
            if ($code -eq 13) { [void]$shown.Append('<CR>') }
            elseif ($code -eq 10) { [void]$shown.Append('<LF>') }
            elseif ($code -eq 9) { [void]$shown.Append('<TAB>') }
            elseif ($code -ge 32 -and $code -le 126) { [void]$shown.Append($character) }
            else { throw "Non-ASCII or control character in text: $name" }
        }
        $id++
        $constants.Add("Public Const $name As Long = $id")
        $function = $name + 'Word'
        $tables.Add('')
        $tables.Add("' $name`: $shown")
        $tables.Add("Private Function $function(ByVal Index As Long) As LongLong")
        $wordIndex = 0
        for ($start = 0; $start -lt $text.Length; $start += $bytesPerWord) {
            # The first character of a word is its lowest byte.
            [long]$word = 0
            [long]$scale = 1
            for ($index = $start; $index -lt $text.Length -and $index -lt $start + $bytesPerWord; $index++) {
                $word += [long][int][char]$text[$index] * $scale
                $scale *= 256
            }
            $tables.Add("    If Index = $wordIndex Then $function = $word&&: Exit Function")
            $wordIndex++
        }
        $tables.Add('End Function')
        $names.Add($name)
        $lengthStatements.Add("Length = $($text.Length)")
        $wordFunctions.Add($function)
        $byteCount += $text.Length
    }
}
if ($id -gt 4096) { throw 'Text count must be at most 4096.' }

# Emits a balanced decision tree over the text identities, so a lookup costs about eight comparisons.
function Add-Selection([System.Collections.Generic.List[string]]$Lines, [string[]]$Names, [string[]]$Statements, [int]$First, [int]$Last, [string]$Indent) {
    if ($Last - $First -lt 4) {
        for ($index = $First; $index -le $Last; $index++) { $Lines.Add("$Indent" + "If Id = $($Names[$index]) Then $($Statements[$index]): Exit Function") }
        return
    }
    $middle = [int][Math]::Floor(($First + $Last) / 2)
    $Lines.Add("$Indent" + "If Id <= $($Names[$middle]) Then")
    Add-Selection $Lines $Names $Statements $First $middle ($Indent + '    ')
    $Lines.Add("$Indent" + 'Else')
    Add-Selection $Lines $Names $Statements ($middle + 1) $Last ($Indent + '    ')
    $Lines.Add("$Indent" + 'End If')
}
$lengths = New-Object 'System.Collections.Generic.List[string]'
$words = New-Object 'System.Collections.Generic.List[string]'
$wordParts = New-Object 'System.Collections.Generic.List[string]'
Add-Selection $lengths $names.ToArray() $lengthStatements.ToArray() 0 ($id - 1) '    '
# The word lookup calls one procedure for each text. It is written as several procedures of at most
# 64 texts, because one procedure with every call has a frame too large to build unoptimized.
$partSize = 64
for ($first = 0; $first -lt $id; $first += $partSize) {
    $last = [Math]::Min($first + $partSize, $id) - 1
    $part = 'PackedWordPart' + ([int]($first / $partSize) + 1)
    $statements = @($wordFunctions | ForEach-Object { "$part = $_(Index)" })
    $wordParts.Add('')
    $wordParts.Add("' Returns one word of a text among the identities $($names[$first]) to $($names[$last]).")
    $wordParts.Add("Private Function $part(ByVal Id As Long, ByVal Index As Long) As LongLong")
    Add-Selection $wordParts $names.ToArray() $statements $first $last '    '
    $wordParts.Add('End Function')
    $words.Add("    If Id <= $($names[$last]) Then PackedWord = $part(Id, Index): Exit Function")
}

$lines = @(
    'Attribute VB_Name = "CompilerText"',
    "' The fixed ASCII texts of the compiler: messages, tool arguments, file names and reserved spellings.",
    "' Generated from compiler/text/catalog.json by bootstrap/tools/compiler-text.ps1. Edit the catalog, not this file.",
    "' Each text is stored as LongLong words of seven characters; the first character is the lowest byte of its word."
)
$lines += $constants.ToArray()
$lines += @('', "Public Const TextCount As Long = $id", "Private Const BytesPerWord As Long = $bytesPerWord")
$lines += $tables.ToArray()
$lines += @(
    '',
    "' Returns the byte length of one text, or zero for an unknown identity.",
    'Public Function Length(ByVal Id As Long) As Long',
    '    If Id < 1 Or Id > TextCount Then Exit Function'
)
$lines += $lengths.ToArray()
$lines += @('End Function')
$lines += $wordParts.ToArray()
$lines += @(
    '',
    "' Returns one seven-character word of a text; Id must be a known identity.",
    'Private Function PackedWord(ByVal Id As Long, ByVal Index As Long) As LongLong'
)
$lines += $words.ToArray()
$lines += @(
    'End Function',
    '',
    "' Extracts the byte at Index (0 to 6) of a word.",
    'Private Function PackedByte(ByVal Word As LongLong, ByVal Index As Long) As Long',
    '    Dim Divisor As LongLong',
    '    Divisor = 1',
    '    If Index = 1 Then Divisor = 256',
    '    If Index = 2 Then Divisor = 65536',
    '    If Index = 3 Then Divisor = 16777216',
    '    If Index = 4 Then Divisor = 4294967296&&',
    '    If Index = 5 Then Divisor = 1099511627776&&',
    '    If Index = 6 Then Divisor = 281474976710656&&',
    '    PackedByte = (Word \ Divisor) Mod 256',
    'End Function',
    '',
    "' Returns the byte at a zero-based position of one text, or -1 outside the text or for an unknown identity.",
    'Public Function Character(ByVal Id As Long, ByVal Position As Long) As Long',
    '    Character = -1',
    '    If Position < 0 Or Position >= Length(Id) Then Exit Function',
    '    Character = PackedByte(PackedWord(Id, Position \ BytesPerWord), Position Mod BytesPerWord)',
    'End Function',
    '',
    "' Writes one text at Buffer(Used) and advances Used. Changes nothing when the text is unknown or does not fit.",
    'Public Function TryAppend(ByVal Id As Long, ByRef Buffer() As Byte, ByRef Used As Long) As Boolean',
    '    Dim Count As Long',
    '    Dim Capacity As Long',
    '    Dim Position As Long',
    '    Dim Word As LongLong',
    '    Count = Length(Id)',
    '    If Count = 0 Then Exit Function',
    '    Capacity = BufferPrimitives.ByteStorageLength(Buffer)',
    '    If Used < 0 Or Used > Capacity Then Exit Function',
    '    If Count > Capacity - Used Then Exit Function',
    '    Do While Position < Count',
    '        If Position Mod BytesPerWord = 0 Then Word = PackedWord(Id, Position \ BytesPerWord)',
    '        Buffer(Used + Position) = PackedByte(Word, Position Mod BytesPerWord)',
    '        Position = Position + 1',
    '    Loop',
    '    Used = Used + Count',
    '    TryAppend = True',
    'End Function',
    '',
    "' Replaces Value with an exact-sized copy of one text.",
    'Public Function TryCopy(ByVal Id As Long, ByRef Value() As Byte) As Boolean',
    '    Dim Count As Long',
    '    Dim Used As Long',
    '    Count = Length(Id)',
    '    If Count = 0 Then Exit Function',
    '    If Not BufferPrimitives.TryResizeBytes(Value, Count, False) Then Exit Function',
    '    TryCopy = TryAppend(Id, Value, Used)',
    'End Function'
)
$sourceBytes = [Text.Encoding]::ASCII.GetBytes(($lines -join ([string][char]13+[char]10)) + [char]13 + [char]10)
if ($Write) {
    [IO.File]::WriteAllBytes($sourcePath,$sourceBytes)
} else {
    if (-not [IO.File]::Exists($sourcePath)) { throw "Missing generated output: $sourcePath" }
    $actual = [IO.File]::ReadAllBytes($sourcePath)
    if ([Convert]::ToBase64String($actual) -cne [Convert]::ToBase64String($sourceBytes)) { throw "Generated output differs: $sourcePath; run -Write after review." }
}
Write-Output "PASS: $id texts; $byteCount ASCII bytes; exact generated parity."
