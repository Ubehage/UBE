Sub SetByte(B As Byte)
  Dim Big As Long
  Big = 300
  B = 7
  B = Big
End Sub
Function Main() As Long
  Dim Bt As Byte
  Bt = 1
  SetByte Bt
  Main = Bt
End Function
