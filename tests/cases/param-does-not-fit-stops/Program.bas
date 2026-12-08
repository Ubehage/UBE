Dim Order As Long
Dim G As Long
Function Mark(ByVal Digit As Long, ByVal V As Long) As Long
  Order = Order * 10 + Digit
  Mark = V
End Function
Sub SetG(ByVal V As Long)
  G = V
End Sub
Function TakeByte(ByVal B As Byte) As Long
  TakeByte = B
End Function
Function Main() As Long
  Dim Y As Long
  Y = 300
  G = 4
  SetG TakeByte(Y) + Mark(1, 1)
  Main = G + Order
End Function
