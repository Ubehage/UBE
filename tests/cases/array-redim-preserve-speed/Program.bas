Declare Function GetTickCount Lib "kernel32" () As Long
Sub Main()
  Console.Show
  Dim A() As Long, S() As String
  Dim I As Long, T As Long, Sum As Double
  T = GetTickCount()
  For I = 0 To 199999
    ReDim Preserve A(0 To I)
    A(I) = I
    ReDim Preserve S(0 To I)
    S(I) = "x"
  Next I
  For I = 0 To 199999
    Sum = Sum + A(I) + Len(S(I))
  Next I
  T = GetTickCount() - T
  If (T < 1500) Then Console.WriteLine "fast " & Sum Else Console.WriteLine "slow " & Sum & " " & T & " ms"
End Sub
