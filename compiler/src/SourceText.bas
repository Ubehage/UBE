Attribute VB_Name = "SourceText"
' Turns a source file's bytes into text (language definition, section 6):
' a file with the UTF-8 mark is UTF-8; otherwise a file that is valid UTF-8
' is read as UTF-8; otherwise it is read in the machine's Windows code page,
' as VB6 reads it. UTF-8 is decoded here, in shared code; code pages by the
' host.
Option Explicit

Public Function DecodeSource(Bytes() As Byte, ByVal Count As Long, Text As String, Message As String) As Boolean
    Dim First As Long
    DecodeSource = False
    First = 0&
    If Count >= 3& Then
        If Bytes(0&) = 239& And Bytes(1&) = 187& And Bytes(2&) = 191& Then
            If DecodeUtf8(Bytes, 3&, Count - 3&, Text) Then
                DecodeSource = True
            Else
                Message = "the file starts with the UTF-8 mark but is not valid UTF-8"
            End If
            Exit Function
        End If
    End If
    If DecodeUtf8(Bytes, 0&, Count, Text) Then
        DecodeSource = True
        Exit Function
    End If
    DecodeSource = HostText.DecodeCodePage(Bytes, 0&, Count, 0&, Text, Message)
End Function

' Decodes Count bytes from Bytes(First) as UTF-8. False when they are not
' valid UTF-8.
Private Function DecodeUtf8(Bytes() As Byte, ByVal First As Long, ByVal Count As Long, Text As String) As Boolean
    Dim Position As Long
    Dim Last As Long
    Dim Lead As Long
    Dim Code As Long
    Dim Extra As Long
    Dim Index As Long
    Dim Follow As Long
    Dim Written As Long
    Dim Result As String

    DecodeUtf8 = False
    Result = Space$(Count)
    Written = 0&
    Position = First
    Last = First + Count - 1&
    Do While Position <= Last
        Lead = Bytes(Position)
        If Lead < 128& Then
            Code = Lead
            Extra = 0&
        ElseIf Lead >= 194& And Lead <= 223& Then
            Code = Lead - 192&
            Extra = 1&
        ElseIf Lead >= 224& And Lead <= 239& Then
            Code = Lead - 224&
            Extra = 2&
        ElseIf Lead >= 240& And Lead <= 244& Then
            Code = Lead - 240&
            Extra = 3&
        Else
            Exit Function
        End If
        If Position + Extra > Last Then Exit Function
        For Index = 1& To Extra
            Follow = Bytes(Position + Index)
            If Follow < 128& Or Follow > 191& Then Exit Function
            Code = Code * 64& + (Follow - 128&)
        Next
        ' Refuse over-long forms, surrogates and values beyond Unicode.
        If Extra = 2& And Code < 2048& Then Exit Function
        If Extra = 3& And (Code < 65536& Or Code > 1114111&) Then Exit Function
        If Code >= 55296& And Code <= 57343& Then Exit Function
        If Code < 65536& Then
            Written = Written + 1&
            Mid$(Result, Written, 1&) = ChrW$(Code)
        Else
            Code = Code - 65536&
            Written = Written + 1&
            Mid$(Result, Written, 1&) = ChrW$(55296& + Code \ 1024&)
            Written = Written + 1&
            Mid$(Result, Written, 1&) = ChrW$(56320& + Code Mod 1024&)
        End If
        Position = Position + Extra + 1&
    Loop
    Text = Left$(Result, Written)
    DecodeUtf8 = True
End Function
