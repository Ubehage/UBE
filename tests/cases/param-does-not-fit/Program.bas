Function TakeByte(ByVal B As Byte) As Long
  TakeByte = B
End Function
Function Main() As Long
  Dim Y As Long
  Y = 300
  Main = 4
  Main = TakeByte(Y)
End Function
