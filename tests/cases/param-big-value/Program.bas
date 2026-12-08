Function F(ByVal Q As LongLong) As Long
  F = 1
End Function
Function Main() As Long
  Main = 4
  Main = F(9223372036854775807 * 2)
End Function
