Dim Order As Long
Function Mark(ByVal Digit As Long, ByVal V As Long) As Long
  Order = Order * 10 + Digit
  Mark = V
End Function
Sub Two(ByVal B As Byte, ByVal C As Long)
End Sub
Function Main() As Long
  Two 300 + Mark(1, 0), Mark(2, 0)
  Main = Order
End Function
