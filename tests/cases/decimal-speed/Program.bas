'Decimal + * / and - in Variants, timed: 400,000 rounds of all four (0.0.272).
Option Explicit

Private Declare Function GetTickCount Lib "kernel32" () As Long

Sub Main()
  Dim A As Variant
  Dim B As Variant
  Dim C As Variant
  Dim Sum As Variant
  Dim I As Long
  Dim Ticks As Long

  Console.Show
  A = CDec("1234.5678")
  B = CDec("3")
  Sum = CDec(0)
  Ticks = GetTickCount()
  For I = 1 To 400000
    C = A + B
    C = C * B
    C = C / B
    C = C - A
    Sum = Sum + C
  Next I
  Ticks = (GetTickCount() - Ticks)
  If (Ticks < 400) Then
    Console.WriteLine "fast: " & CStr(Sum) & " " & CStr(VarType(Sum))
  Else
    Console.WriteLine "slow: " & CStr(Sum) & " " & CStr(VarType(Sum)) & " in " & CStr(Ticks) & " ms"
  End If
End Sub
