Attribute VB_Name = "ProjectFile"
' Reads the text of a .UBE project file (lang-doc/project-files.md;
' Target-Design 5.10) into a ProjectInfo record. Every fault becomes a
' diagnostic (UBE1001-UBE1012) at the key or the value it concerns; the
' reader never stops at the first one, except that nothing after a missing
' or wrong "UBE-Project 1" line is read.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

Public Enum ProjectKind
    ProjectKindNone = 0
    ProjectKindExe = 1
    ProjectKindLibrary = 2
End Enum

Public Enum DebugLevel
    DebugNone = 0
    DebugLine = 1
    DebugFull = 2
End Enum

' A Source line: the path as written and where its value stands.
Public Type ProjectSource
    Written As String
    Start As Long
    Length As Long
End Type

' What a project file says.
Public Type ProjectInfo
    File As Long                    ' index in SourceLoad's table of files
    Name As String
    NameStart As Long
    NameLength As Long
    Kind As Long                    ' a ProjectKind
    KindStart As Long
    KindLength As Long
    HasStartup As Boolean
    Optimisation As Long            ' an OptimisationLevel; OptimiseSpeed when not given
    Debug As Long                   ' a DebugLevel; DebugFull when not given
    CodePage As Long                ' the CodePage key; 0 when not given
    ' The ConditionalConstants key: names for #If (as VB6's CondComp).
    ConstantNames() As String
    ConstantValues() As Long
    ConstantCount As Long
    Sources() As ProjectSource
    SourceCount As Long
End Type

Private Const LongestName As Long = 128

' The keys that may be given once, as Seen indexes.
Private Const KeyName As Long = 1
Private Const KeyKind As Long = 2
Private Const KeyStartup As Long = 3
Private Const KeyOptimisation As Long = 4
Private Const KeyDebug As Long = 5
Private Const KeySource As Long = 6
Private Const KeyCodePage As Long = 7
Private Const KeyConstants As Long = 8
Private Const KeyCount As Long = 8

' Reads a project file's text (without its byte-order mark). Returns False
' when it added any diagnostic.
Public Function ReadProjectText(ByVal File As Long, Text As String, Info As ProjectInfo) As Boolean
    Dim Starts() As Long
    Dim LineCount As Long
    Dim LineIndex As Long
    Dim LineStart As Long
    Dim LineText As String
    Dim Before As Long
    Dim HeaderSeen As Boolean
    Dim Seen(1 To KeyCount) As Boolean
    Before = Diagnostics.ErrorCount()
    Info.File = File
    Info.Name = ""
    Info.Kind = ProjectKindNone
    Info.HasStartup = False
    Info.Optimisation = OptimiseSpeed
    Info.Debug = DebugFull
    Info.CodePage = 0
    Info.ConstantCount = 0
    ReDim Info.ConstantNames(0 To 3)
    ReDim Info.ConstantValues(0 To 3)
    Info.SourceCount = 0
    ReDim Info.Sources(0 To 7)
    If Not CheckCharacters(File, Text) Then Exit Function
    LineCount = TextDecode.FindLineStarts(Text, Starts)
    For LineIndex = 0 To LineCount - 1
        LineStart = Starts(LineIndex)
        LineText = LineWithoutEnd(Text, Starts, LineCount, LineIndex)
        If Not IsBlankOrComment(LineText) Then
            If Not HeaderSeen Then
                If AsciiLower(Trimmed(LineText)) <> "ube-project 1" Then
                    Diagnostics.AddError CodeProjectHeader, File, LineStart + Indent(LineText), Len(Trimmed(LineText))
                    Exit Function
                End If
                HeaderSeen = True
            Else
                ReadKeyLine File, LineText, LineStart, Info, Seen
            End If
        End If
    Next
    If Not HeaderSeen Then
        Diagnostics.AddError CodeProjectHeader, File, 0, 0
        Exit Function
    End If
    If Not Seen(KeyName) Then Diagnostics.AddError CodeProjectKeyMissing, File, 0, 0, "Name"
    If Not Seen(KeyKind) Then Diagnostics.AddError CodeProjectKeyMissing, File, 0, 0, "Kind"
    If Not Seen(KeySource) Then Diagnostics.AddError CodeProjectKeyMissing, File, 0, 0, "Source"
    If Info.Kind = ProjectKindExe And Not Info.HasStartup Then Diagnostics.AddError CodeProjectKeyMissing, File, 0, 0, "Startup"
    ReadProjectText = (Diagnostics.ErrorCount() = Before)
End Function

' Checks that the text holds no control character other than tab and line
' ends, and no CR without LF. Reports the first fault.
Private Function CheckCharacters(ByVal File As Long, Text As String) As Boolean
    Dim Position As Long
    Dim Code As Long
    For Position = 1 To Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code = 13 Then
            If Position = Len(Text) Then
                Diagnostics.AddError CodeProjectText, File, Position - 1, 1, "A line of a project file must end with LF or CR LF, not with CR alone"
                Exit Function
            End If
            If AscW(Mid$(Text, Position + 1, 1)) <> 10 Then
                Diagnostics.AddError CodeProjectText, File, Position - 1, 1, "A line of a project file must end with LF or CR LF, not with CR alone"
                Exit Function
            End If
        ElseIf Code < 32 And Code <> 9 And Code <> 10 Then
            Diagnostics.AddError CodeProjectText, File, Position - 1, 1, "A project file may not hold the control character " & Code
            Exit Function
        ElseIf Code = 127 Then
            Diagnostics.AddError CodeProjectText, File, Position - 1, 1, "A project file may not hold the control character 127"
            Exit Function
        End If
    Next
    CheckCharacters = True
End Function

' The text of line LineIndex without its line end.
Private Function LineWithoutEnd(Text As String, Starts() As Long, ByVal LineCount As Long, ByVal LineIndex As Long) As String
    Dim Finish As Long
    Dim Code As Long
    If LineIndex + 1 < LineCount Then
        Finish = Starts(LineIndex + 1)
    Else
        Finish = Len(Text)
    End If
    ' Finish is the offset after the line; step back over CR and LF.
    Do While Finish > Starts(LineIndex)
        Code = AscW(Mid$(Text, Finish, 1))
        If Code <> 10 And Code <> 13 Then Exit Do
        Finish = Finish - 1
    Loop
    LineWithoutEnd = Mid$(Text, Starts(LineIndex) + 1, Finish - Starts(LineIndex))
End Function

' Reads one "Key = "value"" line into Info.
Private Sub ReadKeyLine(ByVal File As Long, LineText As String, ByVal LineStart As Long, Info As ProjectInfo, Seen() As Boolean)
    Dim Position As Long
    Dim KeyStart As Long
    Dim Key As String
    Dim ValueStart As Long
    Dim Value As String
    Dim Code As Long
    Dim Slot As Long
    Position = Indent(LineText) + 1
    KeyStart = Position
    Do While Position <= Len(LineText)
        Code = AscW(Mid$(LineText, Position, 1))
        If Not IsKeyCharacter(Code) Then Exit Do
        Position = Position + 1
    Loop
    Key = Mid$(LineText, KeyStart, Position - KeyStart)
    If Len(Key) = 0 Then
        Diagnostics.AddError CodeProjectLine, File, LineStart + KeyStart - 1, 1
        Exit Sub
    End If
    Position = SkipBlanks(LineText, Position)
    If Mid$(LineText, Position, 1) <> "=" Then
        Diagnostics.AddError CodeProjectLine, File, LineStart + Position - 1, 1
        Exit Sub
    End If
    Position = SkipBlanks(LineText, Position + 1)
    If Mid$(LineText, Position, 1) <> """" Then
        Diagnostics.AddError CodeProjectLine, File, LineStart + Position - 1, 1
        Exit Sub
    End If
    ValueStart = Position + 1
    If Not ReadQuoted(LineText, Position, Value) Then
        Diagnostics.AddError CodeProjectLine, File, LineStart + Len(LineText), 0
        Exit Sub
    End If
    ' Position is now just after the closing quote; only blanks may follow.
    Position = SkipBlanks(LineText, Position)
    If Position <= Len(LineText) Then
        Diagnostics.AddError CodeProjectLine, File, LineStart + Position - 1, 1
        Exit Sub
    End If
    Slot = KeySlot(AsciiLower(Key))
    If Slot = 0 Then
        Select Case AsciiLower(Key)
        Case "resource", "reference", "libraryreference", "startupform"
            Diagnostics.AddError CodeProjectKeyNotSupported, File, LineStart + KeyStart - 1, Len(Key), Key
        Case Else
            Diagnostics.AddError CodeProjectKeyUnknown, File, LineStart + KeyStart - 1, Len(Key), Key
        End Select
        Exit Sub
    End If
    If Slot <> KeySource Then
        If Seen(Slot) Then
            Diagnostics.AddError CodeProjectKeyTwice, File, LineStart + KeyStart - 1, Len(Key), Key
            Exit Sub
        End If
    End If
    Seen(Slot) = True
    TakeValue File, Slot, Key, Value, LineStart + KeyStart - 1, LineStart + ValueStart - 1, Info
End Sub

' Stores a key's value, checking it. KeyOffset and ValueOffset are the
' offsets of the key and of the value's first character in the file.
Private Sub TakeValue(ByVal File As Long, ByVal Slot As Long, Key As String, Value As String, ByVal KeyOffset As Long, ByVal ValueOffset As Long, Info As ProjectInfo)
    Select Case Slot
    Case KeyName
        Info.Name = Value
        Info.NameStart = ValueOffset
        Info.NameLength = Len(Value)
        If Not IsValidName(Value) Then Diagnostics.AddError CodeProjectName, File, ValueOffset, Len(Value), Value
    Case KeyKind
        Info.KindStart = ValueOffset
        Info.KindLength = Len(Value)
        Select Case AsciiLower(Value)
        Case "exe"
            Info.Kind = ProjectKindExe
        Case "library"
            Info.Kind = ProjectKindLibrary
            If Info.HasStartup Then Diagnostics.AddError CodeProjectLibraryStartup, File, ValueOffset, Len(Value)
        Case Else
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, "Exe or Library"
        End Select
    Case KeyStartup
        If AsciiLower(Value) <> "main" Then
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, "Main"
        ElseIf Info.Kind = ProjectKindLibrary Then
            Diagnostics.AddError CodeProjectLibraryStartup, File, KeyOffset, Len(Key)
        End If
        Info.HasStartup = True
    Case KeyOptimisation
        Select Case AsciiLower(Value)
        Case "0"
            Info.Optimisation = OptimiseNone
        Case "2"
            Info.Optimisation = OptimiseSpeed
        Case "s"
            Info.Optimisation = OptimiseSize
        Case Else
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, "0, 2 or s"
        End Select
    Case KeyDebug
        Select Case AsciiLower(Value)
        Case "none"
            Info.Debug = DebugNone
        Case "line"
            Info.Debug = DebugLine
        Case "full"
            Info.Debug = DebugFull
        Case Else
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, "None, Line or Full"
        End Select
    Case KeySource
        If CheckSourcePath(File, Value, ValueOffset) Then AddSource Info, Value, ValueOffset
    Case KeyCodePage
        ' The code page of the files this project lists that have no UTF-8
        ' mark (Target-Design 6.3); 65001 is UTF-8.
        Info.CodePage = CodePageNumber(Value)
        If Info.CodePage = 0 Then
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, "the number of a code page this machine can read"
        End If
    Case KeyConstants
        If Not ReadConstants(Value, Info) Then
            Diagnostics.AddError CodeProjectValue, File, ValueOffset, Len(Value), Key, Value, _
                "Name = number pairs separated by colons, each number a whole number from -32768 to 32767"
        End If
    End Select
End Sub

' Reads the ConditionalConstants key as VB6 reads CondComp (probe directives): pairs
' "Name = number" separated by colons, spaces allowed, each number a whole number from
' -32768 to 32767 with an optional minus sign. An empty value names none. Returns False
' for anything else, or a name given twice.
Private Function ReadConstants(Value As String, Info As ProjectInfo) As Boolean
    Dim Pairs() As String
    Dim Index As Long, Equals As Long, Other As Long
    Dim ConstantName As String, Number As String
    Dim Amount As Long
    If Len(Trimmed(Value)) = 0 Then
        ReadConstants = True
        Exit Function
    End If
    Pairs = Split(Value, ":")
    For Index = 0 To UBound(Pairs)
        Equals = InStr(1, Pairs(Index), "=", vbBinaryCompare)
        If Equals = 0 Then Exit Function
        ConstantName = Trimmed(Left$(Pairs(Index), Equals - 1))
        Number = Trimmed(Mid$(Pairs(Index), Equals + 1))
        If Not IsValidName(ConstantName) Then Exit Function
        If Not ReadSmallNumber(Number, Amount) Then Exit Function
        For Other = 0 To Info.ConstantCount - 1
            If AsciiLower(Info.ConstantNames(Other)) = AsciiLower(ConstantName) Then Exit Function
        Next
        If Info.ConstantCount > UBound(Info.ConstantNames) Then
            ReDim Preserve Info.ConstantNames(0 To 2 * Info.ConstantCount - 1)
            ReDim Preserve Info.ConstantValues(0 To 2 * Info.ConstantCount - 1)
        End If
        Info.ConstantNames(Info.ConstantCount) = ConstantName
        Info.ConstantValues(Info.ConstantCount) = Amount
        Info.ConstantCount = Info.ConstantCount + 1
    Next
    ReadConstants = True
End Function

' Reads an optional minus sign and decimal digits whose value lies from -32768 to 32767.
Private Function ReadSmallNumber(Text As String, Amount As Long) As Boolean
    Dim Position As Long, Code As Long, First As Long
    Dim Negative As Boolean
    First = 1
    If Left$(Text, 1) = "-" Then
        Negative = True
        First = 2
    End If
    If First > Len(Text) Or Len(Text) - First > 5 Then Exit Function
    Amount = 0
    For Position = First To Len(Text)
        Code = AscW(Mid$(Text, Position, 1))
        If Code < 48 Or Code > 57 Then Exit Function
        Amount = Amount * 10 + Code - 48
    Next
    If Negative Then Amount = -Amount
    ReadSmallNumber = (Amount >= -32768 And Amount <= 32767)
End Function

' A code page number from 1 to 65535 that the host can decode, or 0.
Private Function CodePageNumber(Value As String) As Long
    Dim Position As Long
    Dim Code As Long
    Dim Number As Long
    If Len(Value) = 0 Or Len(Value) > 5 Then Exit Function
    For Position = 1 To Len(Value)
        Code = AscW(Mid$(Value, Position, 1))
        If Code < 48 Or Code > 57 Then Exit Function
        Number = Number * 10 + (Code - 48)
    Next
    If Number = TextDecode.CodePageUtf8 Then
        CodePageNumber = Number
    ElseIf HostText.CodePageAvailable(Number) Then
        CodePageNumber = Number
    End If
End Function

' Checks a Source path as written: not empty, no control character, none of
' " * < > ? |, a colon only after a drive letter at the start, and a name
' ending in .bas or .cls.
Private Function CheckSourcePath(ByVal File As Long, Value As String, ByVal ValueOffset As Long) As Boolean
    Dim Position As Long
    Dim Code As Long
    Dim Extension As String
    If Len(Value) = 0 Then
        Diagnostics.AddError CodeProjectSourcePath, File, ValueOffset, 0, Value
        Exit Function
    End If
    For Position = 1 To Len(Value)
        Code = AscW(Mid$(Value, Position, 1))
        Select Case Code
        Case 34, 42, 60, 62, 63, 124
            Diagnostics.AddError CodeProjectSourcePath, File, ValueOffset, Len(Value), Value
            Exit Function
        Case 58
            ' A colon only as in C:\ or C:/.
            If Position <> 2 Or Not IsAsciiLetter(AscW(Left$(Value, 1))) Then
                Diagnostics.AddError CodeProjectSourcePath, File, ValueOffset, Len(Value), Value
                Exit Function
            End If
        Case Else
            If Code < 32 Then
                Diagnostics.AddError CodeProjectSourcePath, File, ValueOffset, Len(Value), Value
                Exit Function
            End If
        End Select
    Next
    Extension = AsciiLower(Right$(Value, 4))
    Select Case Extension
    Case ".bas", ".cls"
        CheckSourcePath = True
    Case ".frm", ".ctl"
        Diagnostics.AddError CodeProjectSourceKind, File, ValueOffset, Len(Value), "Forms and user controls are not supported yet: " & Value
    Case Else
        Diagnostics.AddError CodeProjectSourceKind, File, ValueOffset, Len(Value), "A source file must end in .bas or .cls: " & Value
    End Select
End Function

' Adds a Source line to Info.
Private Sub AddSource(Info As ProjectInfo, Value As String, ByVal ValueOffset As Long)
    If Info.SourceCount > UBound(Info.Sources) Then ReDim Preserve Info.Sources(0 To 2 * Info.SourceCount - 1)
    Info.Sources(Info.SourceCount).Written = Value
    Info.Sources(Info.SourceCount).Start = ValueOffset
    Info.Sources(Info.SourceCount).Length = Len(Value)
    Info.SourceCount = Info.SourceCount + 1
End Sub

' The Seen index of a key in lower case, or 0 for a key that is not read.
Private Function KeySlot(Key As String) As Long
    Select Case Key
    Case "name"
        KeySlot = KeyName
    Case "kind"
        KeySlot = KeyKind
    Case "startup"
        KeySlot = KeyStartup
    Case "optimization"
        KeySlot = KeyOptimisation
    Case "debuginformation"
        KeySlot = KeyDebug
    Case "source"
        KeySlot = KeySource
    Case "codepage"
        KeySlot = KeyCodePage
    Case "conditionalconstants"
        KeySlot = KeyConstants
    End Select
End Function

' Reads a quoted value starting at the quote at Position; a quote inside is
' written twice. Leaves Position after the closing quote. Returns False when
' the line ends before the closing quote.
Private Function ReadQuoted(LineText As String, Position As Long, Value As String) As Boolean
    Dim Index As Long
    Value = ""
    Index = Position + 1
    Do While Index <= Len(LineText)
        If Mid$(LineText, Index, 1) = """" Then
            If Mid$(LineText, Index + 1, 1) = """" Then
                Index = Index + 2
            Else
                ' The value is taken whole, with each doubled quote made one.
                Value = Replace(Mid$(LineText, Position + 1, Index - Position - 1), """""", """")
                Position = Index + 1
                ReadQuoted = True
                Exit Function
            End If
        Else
            Index = Index + 1
        End If
    Loop
End Function

' Tells whether a project name is valid: letters A to Z, digits and _, not
' starting with a digit, 1 to 128 characters.
Private Function IsValidName(Value As String) As Boolean
    Dim Position As Long
    Dim Code As Long
    If Len(Value) = 0 Or Len(Value) > LongestName Then Exit Function
    For Position = 1 To Len(Value)
        Code = AscW(Mid$(Value, Position, 1))
        If Not (IsAsciiLetter(Code) Or Code = 95 Or (Code >= 48 And Code <= 57 And Position > 1)) Then Exit Function
    Next
    IsValidName = True
End Function

' Tells whether a character code is an ASCII letter.
Private Function IsAsciiLetter(ByVal Code As Long) As Boolean
    IsAsciiLetter = (Code >= 65 And Code <= 90) Or (Code >= 97 And Code <= 122)
End Function

' Tells whether a character code may stand in a key.
Private Function IsKeyCharacter(ByVal Code As Long) As Boolean
    IsKeyCharacter = IsAsciiLetter(Code) Or (Code >= 48 And Code <= 57) Or Code = 95 Or Code = 45
End Function

' Tells whether a line is empty, only blanks, or a comment.
Private Function IsBlankOrComment(LineText As String) As Boolean
    Dim Position As Long
    Position = Indent(LineText) + 1
    If Position > Len(LineText) Then
        IsBlankOrComment = True
    Else
        IsBlankOrComment = (Mid$(LineText, Position, 1) = "'")
    End If
End Function

' The count of spaces and tabs at the start of a line.
Private Function Indent(LineText As String) As Long
    Indent = SkipBlanks(LineText, 1) - 1
End Function

' The position of the first character from Position on that is not a space
' or a tab (Len + 1 when there is none).
Private Function SkipBlanks(LineText As String, ByVal Position As Long) As Long
    Dim Character As String
    Do While Position <= Len(LineText)
        Character = Mid$(LineText, Position, 1)
        If Character <> " " And Character <> vbTab Then Exit Do
        Position = Position + 1
    Loop
    SkipBlanks = Position
End Function

' A line without the spaces and tabs at its start and end.
Private Function Trimmed(LineText As String) As String
    Dim First As Long
    Dim Last As Long
    First = SkipBlanks(LineText, 1)
    Last = Len(LineText)
    Do While Last >= First
        If Mid$(LineText, Last, 1) <> " " And Mid$(LineText, Last, 1) <> vbTab Then Exit Do
        Last = Last - 1
    Loop
    If Last >= First Then Trimmed = Mid$(LineText, First, Last - First + 1)
End Function
