Function Reader() As Long
  Reader = 3
  Reader = PeekLong(0)
End Function
Function Main() As Long
  Main = Reader() * 10 + 1
End Function
