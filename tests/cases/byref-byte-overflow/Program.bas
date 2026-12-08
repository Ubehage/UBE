Sub IncByte(V As Byte)
  V = V + 1
End Sub
Function Main() As Long
  Dim Bt As Byte
  Bt = 255
  IncByte Bt
  Main = Bt
End Function
