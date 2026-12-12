Declare Function GetTickCount Lib "kernel32" () As Long
Function Small(ByVal N As Long) As Long
  Dim A() As Integer
  ReDim A(0 To N) As Integer
  A(N) = 1
  Small = A(N)
End Function
Sub Main()
  Console.Show
  Dim I As Long, S As Long, T As Long
  T = GetTickCount()
  For I = 1 To 1000000
    S = S + Small(12)
  Next I
  T = GetTickCount() - T
  If (T < 1500) Then Console.WriteLine "fast " & S Else Console.WriteLine "slow " & S & " " & T & " ms"
End Sub
