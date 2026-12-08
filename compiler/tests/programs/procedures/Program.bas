Attribute VB_Name = "Program"
' Subs and Functions across two modules: ByVal, ByRef, a parenthesized
' argument, recursion, module variables, qualified names and Call.
Option Explicit

Private Total As Long

Sub Main()
    Dim X As Long
    Dim Y As Long
    Show Factorial(10)
    X = 5
    Twice X
    Show X
    Twice (X)
    Show X
    Call Twice(X)
    Show X
    TwiceByVal X
    Show X
    Show Counter
    Bump
    Bump
    Show Counter
    Show HiddenValue
    Show Helpers.HiddenValue()
    Helpers.Counter = 7
    Show Counter
    Show Zero
    Show Sum3(1, 2, 3)
    Show EarlyExit(1)
    Show EarlyExit(0)
    X = 1
    Y = 2
    Swap X, Y
    Show X
    Show Y
    Total = 3
    AddToTotal 4
    Show Total
    Show Square(Square(3))
    Show Fibonacci(20)
End Sub

Private Sub AddToTotal(ByVal N As Long)
    Total = Total + N
End Sub

Private Function Square(ByVal N As Long) As Long
    Square = N * N
End Function

Private Function Fibonacci(ByVal N As Long) As Long
    If N < 2 Then
        Fibonacci = N
        Exit Function
    End If
    Fibonacci = Fibonacci(N - 1) + Fibonacci(N - 2)
End Function
