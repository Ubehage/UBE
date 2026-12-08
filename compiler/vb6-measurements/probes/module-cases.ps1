# The probes made of small programs (constants, binding): each case is a main module, maybe a
# second module, and the module CaseShow, built with VB6 by the probe's record.ps1 and with
# the seed by its gate. Shared by both.

# The cases of a cases.txt: Name, Before (module lines before Main), Body (lines in Main),
# Two (the lines of a second module, or ''), each with real line ends. cases.txt is ASCII:
# "\n" is a line end and "\uXXXX" the character XXXX. An empty Body is "Show K"; a Body of
# "-" is no line. A line of cases.txt: name | module lines before Main | lines in Main |
# lines of module Two.
function Get-ModuleCases([string]$Path) {
    foreach ($line in [IO.File]::ReadAllLines($Path)) {
        if (-not $line.Trim() -or $line.StartsWith('#')) { continue }
        $parts = @($line.Split('|') | ForEach-Object { $_.Trim() })
        $body = $parts[2]
        $shows = $false
        if ($body -eq '') { $body = 'Show K'; $shows = $true } elseif ($body -eq '-') { $body = '' }
        $two = ''
        if ($parts.Count -gt 3) { $two = $parts[3] }
        [pscustomobject]@{
            Name = $parts[0]; Before = (ConvertFrom-CaseText $parts[1]); Body = (ConvertFrom-CaseText $body)
            Two = (ConvertFrom-CaseText $two); ShowsK = $shows
        }
    }
}

# A field of cases.txt as text: "\n" a line end, "\uXXXX" a character.
function ConvertFrom-CaseText([string]$Text) {
    $text = $Text.Replace('\n', "`r`n")
    return [regex]::Replace($text, '\\u([0-9A-Fa-f]{4})', { param($m) [string][char][Convert]::ToInt32($m.Groups[1].Value, 16) })
}

# The main module of a case. VB6 counts its lines from the line after Attribute VB_Name,
# from 0, so a fault on line n of this text is VB6's line n - 2.
function New-CaseMainSource($Case) {
    return "Attribute VB_Name = `"CaseMain`"`r`nOption Explicit`r`n$($Case.Before)`r`n`r`nSub Main()`r`n$($Case.Body)`r`nEnd Sub`r`n"
}

# The second module of a case, named Two, or '' when the case has none.
function New-CaseTwoSource($Case) {
    if (-not $Case.Two) { return '' }
    return "Attribute VB_Name = `"Two`"`r`nOption Explicit`r`n$($Case.Two)`r`n"
}

# The module with Show, which writes a value's VarType and its bytes to out.txt beside the
# program: "vt=<n> bytes=<hex, most significant first>" for a number, a Boolean, a date or a
# Currency, "vt=8 text=<text>" for a string (a character outside ASCII as \uXXXX), and
# "vt=<n>" for anything else.
function New-CaseShowSource {
    return @'
Attribute VB_Name = "CaseShow"
Option Explicit
Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (Destination As Any, ByVal Source As Long, ByVal Length As Long)

Public Sub Show(ByVal V As Variant)
    Dim Bytes(0 To 15) As Byte
    Dim Size As Long, Index As Long, Code As Long, Kind As Integer, F As Integer
    Dim Line As String, Text As String
    Kind = VarType(V)
    Select Case Kind
    Case vbByte: Size = 1
    Case vbInteger, vbBoolean: Size = 2
    Case vbLong, vbSingle: Size = 4
    Case vbDouble, vbCurrency, vbDate: Size = 8
    End Select
    If Kind = vbString Then
        Text = V
        Line = "vt=8 text="
        For Index = 1 To Len(Text)
            Code = AscW(Mid$(Text, Index, 1)) And &HFFFF&
            If Code < 32 Or Code > 126 Then
                Line = Line & "\u" & Right$("000" & Hex$(Code), 4)
            Else
                Line = Line & Mid$(Text, Index, 1)
            End If
        Next
    ElseIf Size > 0 Then
        CopyMemory Bytes(0), VarPtr(V) + 8, Size
        Line = "vt=" & Kind & " bytes="
        For Index = Size - 1 To 0 Step -1
            Line = Line & Right$("0" & Hex$(Bytes(Index)), 2)
        Next
    Else
        Line = "vt=" & Kind
    End If
    F = FreeFile
    Open App.Path & "\out.txt" For Append As #F
    Print #F, Line
    Close #F
End Sub
'@ -replace "`r?`n", "`r`n"
}

# Builds each case of the probe in ProbeFolder with VB6.EXE /make (native code) in a
# temporary folder and runs the programs that build. Writes vb6-build.txt beside cases.txt:
# "name=built: <lines written, joined by ;>" or "name=refused: <file> Line <n> : <VB6's
# message>". Needs VB6 (the VB6 machine) and gate-support.ps1.
function Invoke-ModuleCaseRecord([string]$ProbeFolder, [string]$Name) {
    $ansi = [Text.Encoding]::GetEncoding(1252)
    $folder = New-GateFolder $Name
    $lines = New-Object 'System.Collections.Generic.List[string]'
    foreach ($case in (Get-ModuleCases (Join-Path $ProbeFolder 'cases.txt'))) {
        $caseFolder = Join-Path $folder $case.Name
        $null = New-Item -ItemType Directory -Path $caseFolder
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Main.bas'), (New-CaseMainSource $case), $ansi)
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Show.bas'), (New-CaseShowSource), $ansi)
        $modules = "Module=CaseMain; Main.bas`r`nModule=CaseShow; Show.bas`r`n"
        if ($case.Two) {
            [IO.File]::WriteAllText((Join-Path $caseFolder 'Two.bas'), (New-CaseTwoSource $case), $ansi)
            $modules += "Module=Two; Two.bas`r`n"
        }
        $project = "Type=Exe`r`n$($modules)Startup=`"Sub Main`"`r`nExeName32=`"Case.exe`"`r`nName=`"ProbeCase`"`r`nCompilationType=0`r`n"
        [IO.File]::WriteAllText((Join-Path $caseFolder 'Case.vbp'), $project)
        $build = Invoke-Vb6Make -Project (Join-Path $caseFolder 'Case.vbp') -OutDir $caseFolder -TimeoutSeconds 120
        if ($build.ExitCode -eq 0) {
            $run = Invoke-Program -Path (Join-Path $caseFolder 'Case.exe') -WorkingDirectory $caseFolder -TimeoutSeconds 30
            $out = Join-Path $caseFolder 'out.txt'
            $shown = ''
            if (Test-Path $out) { $shown = (@([IO.File]::ReadAllLines($out)) -join ';') }
            if ($run.TimedOut -or $run.ExitCode -ne 0) { $shown += " (run: $(Format-Run $run))" }
            $lines.Add("$($case.Name)=built: $shown")
        } else {
            $message = $build.Log -replace "Compile Error in File '[^']*\\([^'\\]+)', ", '$1 '
            $message = $message -replace "'[^']*\\Case\.vbp'", "'Case.vbp'"
            $message = ($message -replace '\s+', ' ') -replace " Build of 'Case\.exe' failed\.", ''
            $lines.Add("$($case.Name)=refused: " + $message.Trim())
        }
    }
    $text = [regex]::Replace(($lines.ToArray() -join "`r`n"), '[^\x00-\x7F]', { param($m) '\u{0:X4}' -f [int][char]$m.Value })
    [IO.File]::WriteAllText((Join-Path $ProbeFolder 'vb6-build.txt'), $text + "`r`n")
    $lines
}
