Dim N As Long
Function Bump() As Long
  N = N + 1
End Function
Function Main() As Long
  Dim Q As LongLong
  Q = 9223372036854775807
  PokeLong Q + 1, Bump()
  Main = Err * 10 + N
End Function
