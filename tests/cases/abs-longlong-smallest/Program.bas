Function Main() As Long
  Dim X As LongLong
  X = 3
  X = Abs(-9223372036854775808)
  Main = Err.Number * 10 + X
End Function
