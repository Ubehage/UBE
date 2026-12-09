Function Main() As Long
  Dim P As LongPtr
  P = 9223372036854775807
  P = P + 1
  Main = Err.Number
End Function
