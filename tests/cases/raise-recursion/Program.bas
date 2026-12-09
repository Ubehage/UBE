Function F(ByVal N As Long) As Long
  If N = 0 Then Err.Raise 77
  F = F(N - 1) + 1
End Function
Function Main() As Long
  Main = F(5) * 100 + Err.Number
End Function
