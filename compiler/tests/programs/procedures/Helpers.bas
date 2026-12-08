Attribute VB_Name = "Helpers"
' The second module of the procedures test.
Option Explicit

Public Counter As Long
Private Hidden As Long

Public Function Factorial(ByVal N As Long) As Long
    If N <= 1 Then
        Factorial = 1
    Else
        Factorial = N * Factorial(N - 1)
    End If
End Function

Public Sub Twice(Value As Long)
    Value = Value * 2
End Sub

Public Sub TwiceByVal(ByVal Value As Long)
    Value = Value * 2
    Counter = Counter + Value
End Sub

Public Function Zero() As Long
End Function

Public Sub Bump()
    Counter = Counter + 1
    Hidden = Hidden + 1
End Sub

Public Function HiddenValue() As Long
    HiddenValue = Hidden
End Function

Public Function Sum3(ByVal A As Long, ByVal B As Long, ByVal C As Long) As Long
    Sum3 = A + B + C
End Function

Public Function EarlyExit(ByVal N As Long) As Long
    EarlyExit = 1
    If N > 0 Then Exit Function
    EarlyExit = 2
End Function

Public Sub Swap(A As Long, B As Long)
    Dim T As Long
    T = A
    A = B
    B = T
End Sub
