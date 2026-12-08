Attribute VB_Name = "TestOutput"
' Test equipment, not the library's printing (that comes in roadmap step 2):
' writes numbers to the standard output, one byte at a time through
' WriteFile. This is the UBE version; TestOutput.vb6.bas is the same for VB6,
' where handles are Long and there is no LongLong.
Option Explicit

Private Declare Function GetStdHandle Lib "kernel32" (ByVal Which As Long) As LongPtr
Private Declare Function WriteFile Lib "kernel32" (ByVal File As LongPtr, Buffer As Long, ByVal Count As Long, Written As Long, ByVal Overlapped As LongPtr) As Long

' Writes a number and a line end.
Public Sub Show(ByVal Value As Long)
    ShowLongLong Value
End Sub

' Writes a 64-bit number and a line end.
Public Sub ShowLongLong(ByVal Value As LongLong)
    Dim Negative As LongLong
    Dim Divisor As LongLong
    If Value < 0 Then
        WriteByte 45
        Negative = Value
    Else
        Negative = -Value
    End If
    Divisor = 1
    Do While Negative \ Divisor <= -10
        Divisor = Divisor * 10
    Loop
    Do
        WriteByte 48 - (Negative \ Divisor) Mod 10
        Divisor = Divisor \ 10
    Loop While Divisor > 0
    WriteByte 13
    WriteByte 10
End Sub

Private Sub WriteByte(ByVal Code As Long)
    Dim Buffer As Long
    Dim Written As Long
    Buffer = Code
    WriteFile GetStdHandle(-11), Buffer, 1, Written, 0
End Sub
