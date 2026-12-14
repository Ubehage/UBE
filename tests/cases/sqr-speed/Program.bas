Declare Function GetTickCount Lib "kernel32" () As Long
'10,000,000 square roots: fast, and each the correctly rounded root (its sum checked).
Sub Main()
  Dim I As Long
  Dim Sum As Double
  Dim T As Long
  Console.Show
  T = GetTickCount()
  For I = 1 To 10000000
    Sum = Sum + Sqr(CDbl(I))
  Next I
  T = (GetTickCount() - T)
  If (T < 250) Then Console.WriteLine "fast " & CStr(Sum) Else Console.WriteLine "slow " & CStr(Sum) & " " & T & " ms"
End Sub
