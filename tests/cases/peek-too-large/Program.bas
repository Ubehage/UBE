Function Main() As Long
  Dim X As Long, Q As LongLong
  Q = 9223372036854775807
  X = PeekLong(Q + 1)
  Main = Err
End Function
