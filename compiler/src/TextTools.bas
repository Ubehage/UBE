Attribute VB_Name = "TextTools"
' Small text helpers that give the same result on every machine (no
' regional settings).
Option Explicit

' A Long as decimal text.
Public Function LongText(ByVal Value As Long) As String
    Dim Number As Whole
    WholeNumber.WholeFromLong Value, Number
    LongText = WholeNumber.WholeToText(Number)
End Function

' Text with the ASCII letters A-Z made lower case; other characters stay.
Public Function AsciiLower(Text As String) As String
    Dim Index As Long
    Dim Code As Long
    Dim Result As String
    Result = Text
    For Index = 1& To Len(Result)
        Code = AscW(Mid$(Result, Index, 1&))
        If Code >= 65& And Code <= 90& Then Mid$(Result, Index, 1&) = ChrW$(Code + 32&)
    Next
    AsciiLower = Result
End Function

' True for A-Z and a-z.
Public Function IsAsciiLetter(ByVal Code As Long) As Boolean
    IsAsciiLetter = (Code >= 65& And Code <= 90&) Or (Code >= 97& And Code <= 122&)
End Function

Public Function IsDigit(ByVal Code As Long) As Boolean
    IsDigit = Code >= 48& And Code <= 57&
End Function

' True for a letter outside ASCII, which VB6 also accepts in names (it reads
' them in the machine's code page).
Public Function IsOtherLetter(ByVal Code As Long) As Boolean
    IsOtherLetter = Code >= 192& And Code <> 215& And Code <> 247&
End Function

' Text without the spaces and tabs at its start and end.
Public Function TrimSpaces(Text As String) As String
    Dim First As Long
    Dim Last As Long
    First = 1&
    Last = Len(Text)
    Do While First <= Last
        If AscW(Mid$(Text, First, 1&)) <> 32& And AscW(Mid$(Text, First, 1&)) <> 9& Then Exit Do
        First = First + 1&
    Loop
    Do While Last >= First
        If AscW(Mid$(Text, Last, 1&)) <> 32& And AscW(Mid$(Text, Last, 1&)) <> 9& Then Exit Do
        Last = Last - 1&
    Loop
    TrimSpaces = Mid$(Text, First, Last - First + 1&)
End Function
