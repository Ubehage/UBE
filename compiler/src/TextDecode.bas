Attribute VB_Name = "TextDecode"
' Bytes to text and positions in text (Target-Design 6.3): strict UTF-8
' validation, the UTF-8 byte-order mark, and the table of line starts that
' turns a UTF-16 offset into a line and a column for messages. The project
' reader (P0) uses it for .UBE files; P1 decodes source files with it.
'
' Shared source: this module keeps to the profile of Target-Design 5.7.
Option Explicit

' The code page number of UTF-8 for HostText.DecodeBytes.
Public Const CodePageUtf8 As Long = 65001

' Tells whether Bytes(First) holds the UTF-8 byte-order mark (EF BB BF)
' within Count bytes.
Public Function HasUtf8Mark(Bytes() As Byte, ByVal First As Long, ByVal Count As Long) As Boolean
    If Count < 3 Then Exit Function
    HasUtf8Mark = (Bytes(First) = 239 And Bytes(First + 1) = 187 And Bytes(First + 2) = 191)
End Function

' Tells whether Count bytes from Bytes(First) are valid UTF-8: no stray or
' missing continuation byte, no overlong form, no surrogate, nothing above
' U+10FFFF. Each byte is read into a Long before any arithmetic.
Public Function IsValidUtf8(Bytes() As Byte, ByVal First As Long, ByVal Count As Long) As Boolean
    Dim Position As Long
    Dim Last As Long
    Dim Lead As Long
    Dim Second As Long
    Dim Needed As Long
    Dim Index As Long
    Position = First
    Last = First + Count - 1
    Do While Position <= Last
        Lead = Bytes(Position)
        If Lead < 128 Then
            Needed = 0
        ElseIf Lead >= 194 And Lead <= 223 Then
            Needed = 1
        ElseIf Lead >= 224 And Lead <= 239 Then
            Needed = 2
        ElseIf Lead >= 240 And Lead <= 244 Then
            Needed = 3
        Else
            ' 128-193 cannot start a character (continuation bytes and the
            ' overlong two-byte forms); 245-255 never occur.
            Exit Function
        End If
        If Position + Needed > Last Then Exit Function
        If Needed > 0 Then
            Second = Bytes(Position + 1)
            ' The second byte's range rules out the overlong three- and
            ' four-byte forms, the surrogates and values above U+10FFFF.
            Select Case Lead
            Case 224
                If Second < 160 Or Second > 191 Then Exit Function
            Case 237
                If Second < 128 Or Second > 159 Then Exit Function
            Case 240
                If Second < 144 Or Second > 191 Then Exit Function
            Case 244
                If Second < 128 Or Second > 143 Then Exit Function
            Case Else
                If Second < 128 Or Second > 191 Then Exit Function
            End Select
            For Index = 2 To Needed
                Second = Bytes(Position + Index)
                If Second < 128 Or Second > 191 Then Exit Function
            Next
        End If
        Position = Position + Needed + 1
    Loop
    IsValidUtf8 = True
End Function

' UTF-8 bytes as text (UTF-16), decoded here rather than by the operating
' system, so that the compiler reads UTF-8 the same way on every system. A
' byte that does not begin a valid sequence becomes U+FFFD and decoding goes
' on with the next byte. A character above U+FFFF becomes a surrogate pair.
Public Function Utf8ToText(Bytes() As Byte, ByVal First As Long, ByVal Count As Long) As String
    Dim Text As String
    Dim Length As Long
    Dim Position As Long
    Dim Last As Long
    Dim Lead As Long
    Dim Value As Long
    Dim Needed As Long
    Dim Index As Long
    Dim Piece As Long
    Dim Valid As Boolean
    If Count <= 0 Then Exit Function
    ' UTF-16 never needs more units than UTF-8 has bytes.
    Text = String$(Count, vbNullChar)
    Position = First
    Last = First + Count - 1
    Do While Position <= Last
        Lead = Bytes(Position)
        Valid = True
        If Lead < 128 Then
            Value = Lead
            Needed = 0
        ElseIf Lead >= 194 And Lead <= 223 Then
            Value = Lead - 192
            Needed = 1
        ElseIf Lead >= 224 And Lead <= 239 Then
            Value = Lead - 224
            Needed = 2
        ElseIf Lead >= 240 And Lead <= 244 Then
            Value = Lead - 240
            Needed = 3
        Else
            Valid = False
        End If
        If Valid And Position + Needed > Last Then Valid = False
        If Valid Then
            For Index = 1 To Needed
                Piece = Bytes(Position + Index)
                If Piece < 128 Or Piece > 191 Then
                    Valid = False
                    Exit For
                End If
                Value = Value * 64 + (Piece - 128)
            Next
        End If
        ' The overlong forms, the surrogates and values above U+10FFFF.
        If Valid Then
            Select Case Needed
            Case 2
                If Value < 2048 Or (Value >= 55296 And Value <= 57343) Then Valid = False
            Case 3
                If Value < 65536 Or Value > 1114111 Then Valid = False
            End Select
        End If
        If Not Valid Then
            Value = 65533
            Needed = 0
        End If
        If Value >= 65536 Then
            Value = Value - 65536
            Mid$(Text, Length + 1, 1) = ChrW$(55296 + Value \ 1024)
            Mid$(Text, Length + 2, 1) = ChrW$(56320 + (Value And 1023))
            Length = Length + 2
        Else
            Mid$(Text, Length + 1, 1) = ChrW$(Value)
            Length = Length + 1
        End If
        Position = Position + Needed + 1
    Loop
    Utf8ToText = Left$(Text, Length)
End Function

' Fills Starts(0 To result - 1) with the UTF-16 offset (from 0) at which
' each line of Text starts and returns the count of lines; text with no
' line end has one line. A line ends with CR LF, LF or a CR alone.
Public Function FindLineStarts(Text As String, Starts() As Long) As Long
    Dim Count As Long
    Dim Position As Long
    Dim Length As Long
    Dim Code As Long
    Length = Len(Text)
    ReDim Starts(0 To 15)
    Starts(0) = 0
    Count = 1
    Position = 1
    Do While Position <= Length
        Code = AscW(Mid$(Text, Position, 1))
        If Code = 13 Or Code = 10 Then
            If Code = 13 And Position < Length Then
                If AscW(Mid$(Text, Position + 1, 1)) = 10 Then Position = Position + 1
            End If
            If Count > UBound(Starts) Then ReDim Preserve Starts(0 To 2 * Count - 1)
            ' Position is 1-based and names the last character of the line
            ' end, so it is the 0-based offset of the next line.
            Starts(Count) = Position
            Count = Count + 1
        End If
        Position = Position + 1
    Loop
    FindLineStarts = Count
End Function

' The line and column (both from 1; the column counts UTF-16 units) of a
' 0-based offset, from a table of line starts.
Public Sub LineAndColumn(Starts() As Long, ByVal Count As Long, ByVal Offset As Long, Line As Long, Column As Long)
    Dim Low As Long
    Dim High As Long
    Dim Middle As Long
    If Count < 1 Then
        Line = 1
        Column = Offset + 1
        Exit Sub
    End If
    ' The last line whose start is at or before Offset.
    Low = 0
    High = Count - 1
    Do While Low < High
        Middle = (Low + High + 1) \ 2
        If Starts(Middle) <= Offset Then
            Low = Middle
        Else
            High = Middle - 1
        End If
    Loop
    Line = Low + 1
    Column = Offset - Starts(Low) + 1
End Sub
