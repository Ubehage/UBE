Function AddOne(V As Long) As Long
  V = V + 1
  AddOne = V
End Function
Function Main() As Long
  Dim X As Long
  X = 1
  Dim Bt As Byte
  Bt = 4
  Bt = AddOne(X) + 300
  Main = X * 10 + Bt
End Function
