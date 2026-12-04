Attribute VB_Name = "Operators"
' Applies every operator to every pair of the values below, each held in a Variant, and writes the
' kind and the value of each result, or the number of the error, to results.txt. The same file is
' built by Visual Basic 6 (vb6-probe.ps1) and by the compiler (check.ps1).
Option Explicit

Private Const LastValue As Long = 13

' The value with the number K. Number 0 is a Variant that holds nothing.
Private Function Held(ByVal K As Long) As Variant
    Select Case K
    Case 1: Held = True
    Case 2: Held = CByte(200)
    Case 3: Held = CInt(30000)
    Case 4: Held = CInt(-3)
    Case 5: Held = CLng(2000000000)
    Case 6: Held = CSng(2.5)
    Case 7: Held = CDbl(0.25)
    Case 8: Held = "5"
    Case 9: Held = "abc"
    Case 10: Held = ""
    Case 11: Held = CInt(0)
    Case 12: Held = CDbl(0)
    Case 13: Held = Null
    End Select
End Function

' The kind of a result and its value, as one text.
Private Function Shown(ByVal R As Variant) As String
    Dim Kind As Long
    Kind = VarType(R)
    If Kind = 11 Then
        If R Then
            Shown = "11|-1"
        Else
            Shown = "11|0"
        End If
    ElseIf Kind = 8 Then
        Shown = "8|" & R
    ElseIf Kind < 2 Then
        Shown = Kind & "|"
    Else
        Shown = Kind & "|" & Str(R)
    End If
End Function

Private Sub Calculated(ByVal Op As Long, ByVal L As Long, ByVal R As Long)
    Dim X As Variant, A As Variant, B As Variant
    A = Held(L): B = Held(R)
    On Error GoTo Failed
    Select Case Op
    Case 0: X = A + B
    Case 1: X = A - B
    Case 2: X = A * B
    Case 3: X = A / B
    Case 4: X = A \ B
    Case 5: X = A Mod B
    Case 6: X = A ^ B
    Case 7: X = A & B
    End Select
    Print #1, Op & "|" & L & "|" & R & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, Op & "|" & L & "|" & R & "|E|" & Err.Number
End Sub

Private Sub Compared(ByVal Op As Long, ByVal L As Long, ByVal R As Long)
    Dim X As Variant, A As Variant, B As Variant
    A = Held(L): B = Held(R)
    On Error GoTo Failed
    Select Case Op
    Case 8: X = A = B
    Case 9: X = A <> B
    Case 10: X = A < B
    Case 11: X = A > B
    Case 12: X = A <= B
    Case 13: X = A >= B
    End Select
    Print #1, Op & "|" & L & "|" & R & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, Op & "|" & L & "|" & R & "|E|" & Err.Number
End Sub

Private Sub Combined(ByVal Op As Long, ByVal L As Long, ByVal R As Long)
    Dim X As Variant, A As Variant, B As Variant
    A = Held(L): B = Held(R)
    On Error GoTo Failed
    Select Case Op
    Case 14: X = A And B
    Case 15: X = A Or B
    Case 16: X = A Xor B
    Case 17: X = A Eqv B
    Case 18: X = A Imp B
    End Select
    Print #1, Op & "|" & L & "|" & R & "|" & Shown(X)
    Exit Sub
Failed:
    Print #1, Op & "|" & L & "|" & R & "|E|" & Err.Number
End Sub

' The operators before one value: 100 is the minus sign, 101 is Not and 102 is the plus sign.
Private Sub Alone(ByVal Op As Long, ByVal L As Long)
    Dim X As Variant, A As Variant
    A = Held(L)
    On Error GoTo Failed
    Select Case Op
    Case 100: X = -A
    Case 101: X = Not A
    Case 102: X = +A
    End Select
    Print #1, Op & "|" & L & "||" & Shown(X)
    Exit Sub
Failed:
    Print #1, Op & "|" & L & "||E|" & Err.Number
End Sub

Sub Main()
    Dim Op As Long, L As Long, R As Long
    Open "results.txt" For Output As #1
    For Op = 0 To 18
        For L = 0 To LastValue
            For R = 0 To LastValue
                If Op < 8 Then
                    Calculated Op, L, R
                ElseIf Op < 14 Then
                    Compared Op, L, R
                Else
                    Combined Op, L, R
                End If
            Next
        Next
    Next
    For L = 0 To LastValue
        Alone 100, L
        Alone 101, L
        Alone 102, L
    Next
    Close #1
End Sub
