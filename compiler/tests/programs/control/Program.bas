Attribute VB_Name = "Program"
' If, For, Do, While and Exit, with values that VB6 and UBE work out alike.
Option Explicit

Sub Main()
    Dim I As Long
    Dim J As Long
    Dim N As Long
    Dim K As Integer

    For I = 1 To 5: N = N + I: Next
    Show N
    Show I
    For I = 10 To 1 Step -3
        Show I
    Next I
    Show I
    For I = 1 To 0
        Show 999
    Next
    Show I
    For I = 1 To 10
        If I = 4 Then Exit For
    Next
    Show I
    For K = 1 To 3
        N = N + K
    Next K
    Show K
    Show N

    N = 0
    Do While N < 3
        N = N + 1
    Loop
    Show N
    Do
        N = N + 1
    Loop Until N >= 10
    Show N
    Do Until N = 0
        N = N - 2
        If N < 5 Then Exit Do
    Loop
    Show N
    Do
        N = N + 1
        If N > 6 Then Exit Do
    Loop
    Show N
    N = 0
    Do: N = N + 1: Loop While N < 5
    Show N
    While N > 0
        N = N - 1
    Wend
    Show N

    N = 5
    If N = 5 Then Show 1 Else Show 2
    If N = 4 Then Show 3 Else Show 4
    If N > 3 Then Show 5: Show 6
    If N > 9 Then Show 7: Show 8
    If N < 0 Then
        Show 10
    ElseIf N < 3 Then
        Show 11
    ElseIf N < 6 Then
        Show 12
    Else
        Show 13
    End If
    If N < 0 Then
        Show 14
    Else
        Show 15
    End If
    If N > 0 Then
        Show 16
    End If

    N = 0
    For I = 1 To 3
        For J = 1 To 3
            If J = 2 Then Exit For
            N = N + 10
        Next
        N = N + 1
    Next
    Show N
    For I = 1 To 10
        I = I + 1
    Next
    Show I
    N = 0
    For I = 1 To 3
        Do
            N = N + 1
            If N Mod 2 = 0 Then Exit Do
        Loop
    Next
    Show N
End Sub
