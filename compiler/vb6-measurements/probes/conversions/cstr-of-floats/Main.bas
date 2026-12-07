Attribute VB_Name = "ProbeMain"
' Probe conversions\cstr-of-floats: VB6's CStr of Doubles and Singles given by their bits,
' for SoftFloat's text (Target-Design 6.9; NUMBERS.md, "CStr of a Double and a Single").
' Each line is "d <16 hex digits>=<CStr>" or "s <8 hex digits>=<CStr>", or "=error <n>";
' the first line, "sign=", is CStr(1.5) and shows the decimal sign. compare.ps1 compares
' the record with the exact value and with the 64-bit oleaut32.
Option Explicit

Private Declare Sub CopyMemory Lib "kernel32" Alias "RtlMoveMemory" (Destination As Any, Source As Any, ByVal Length As Long)

' Writes the records.
Public Sub Main()
    ProbeOpen
    RText "sign", CStr(1.5)
    DoubleRecords
    SingleRecords
    ProbeClose
End Sub

' The text of a Long's bits as 8 hex digits.
Private Function Hex8(ByVal Value As Long) As String
    Hex8 = Right$("0000000" & Hex$(Value), 8)
End Function

' A Long from two 16-bit pieces.
Private Function Compose(ByVal High As Long, ByVal Low As Long) As Long
    Compose = ((High And &H7FFF&) * 65536) Or Low
    If (High And &H8000&) <> 0 Then Compose = Compose Or &H80000000
End Function

' A random 16-bit piece.
Private Function Piece() As Long
    Piece = Int(Rnd * 65536)
End Function

' Writes CStr of one Double given by its bits.
Private Sub DoubleRecord(ByVal High As Long, ByVal Low As Long)
    Dim Parts(0 To 1) As Long
    Dim D As Double
    Dim Text As String
    Parts(0) = Low
    Parts(1) = High
    CopyMemory D, Parts(0), 8
    On Error Resume Next
    Text = CStr(D)
    If Err.Number <> 0 Then Text = "error " & Err.Number
    On Error GoTo 0
    RText "d " & Hex8(High) & Hex8(Low), Text
End Sub

' Writes CStr of one Single given by its bits.
Private Sub SingleRecord(ByVal Bits As Long)
    Dim S As Single
    Dim Text As String
    CopyMemory S, Bits, 4
    On Error Resume Next
    Text = CStr(S)
    If Err.Number <> 0 Then Text = "error " & Err.Number
    On Error GoTo 0
    RText "s " & Hex8(Bits), Text
End Sub

' Writes CStr of the Double D.
Private Sub DoubleValue(D As Double)
    Dim Parts(0 To 1) As Long
    CopyMemory Parts(0), D, 8
    DoubleRecord Parts(1), Parts(0)
End Sub

' Doubles over the whole range: decimal powers and their neighbours around the switch to
' the exponent form, edge values, whole numbers plus .5 near 15 digits, random bits.
Private Sub DoubleRecords()
    Dim I As Long, E As Long, K As Long, High As Long
    Dim D As Double, Text As String
    Rnd -1
    Randomize 20261206
    For E = -330 To 310
        For K = 1 To 6
            Select Case K
            Case 1: Text = "1E" & E
            Case 2: Text = "1.5E" & E
            Case 3: Text = "9.99999999999999E" & E
            Case 4: Text = "1.23456789012345E" & E
            Case 5: Text = "9.999999999999995E" & E
            Case 6: Text = "5E" & E
            End Select
            On Error Resume Next
            D = Val(Text)
            If Err.Number = 0 Then
                On Error GoTo 0
                DoubleValue D
            Else
                On Error GoTo 0
            End If
        Next
    Next
    ' Zero, -0, subnormals, the largest, infinities, NaNs.
    DoubleRecord 0, 0
    DoubleRecord &H80000000, 0
    DoubleRecord 0, 1
    DoubleRecord &H80000000, 1
    DoubleRecord &HFFFFF, -1
    DoubleRecord &H100000, 0
    DoubleRecord &H7FEFFFFF, -1
    DoubleRecord &HFFEFFFFF, -1
    DoubleRecord &H7FF00000, 0
    DoubleRecord &HFFF00000, 0
    DoubleRecord &H7FF80000, 0
    DoubleRecord &HFFF80000, 0
    DoubleRecord &H7FF00000, 1
    ' k + 0.5 for k around 10^14 and 10^15, and multiples of 5 from 10^15.
    For I = 0 To 199
        D = 100000000000000# + CDbl(I) + 0.5
        DoubleValue D
        D = 999999999999990# + CDbl(I) + 0.5
        DoubleValue D
        D = 1000000000000000# + CDbl(I) * 5
        DoubleValue D
    Next
    ' Random bits over every exponent; every second one with an exponent from 2^-60 to
    ' 2^60, where both forms meet.
    For I = 1 To 40000
        High = Compose(Piece(), Piece())
        If (I And 1) = 0 Then
            E = 1023 - 60 + Int(Rnd * 121)
            High = (High And &H800FFFFF) Or (E * &H100000)
        End If
        If (High And &H7FF00000) <> &H7FF00000 Then DoubleRecord High, Compose(Piece(), Piece())
    Next
End Sub

' Singles: edges, then random bits (every second one from 2^-30 to 2^30).
Private Sub SingleRecords()
    Dim I As Long, E As Long, High As Long
    SingleRecord 0
    SingleRecord &H80000000
    SingleRecord 1
    SingleRecord &H7FFFFF
    SingleRecord &H800000
    SingleRecord &H7F7FFFFF
    SingleRecord &H7F800000
    SingleRecord &H7FC00000
    For I = 1 To 20000
        High = Compose(Piece(), Piece())
        If (I And 1) = 0 Then
            E = 127 - 30 + Int(Rnd * 61)
            High = (High And &H807FFFFF) Or (E * &H800000)
        End If
        If (High And &H7F800000) <> &H7F800000 Then SingleRecord High
    Next
End Sub
