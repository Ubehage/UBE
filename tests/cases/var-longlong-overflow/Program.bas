Function Main() As Long
  Dim L As LongLong
  L = 9223372036854775807
  L = L + 1
  Main = L - 9223372036854775800
End Function
