Function Main() As Long
  Dim X As Long, B As Byte
  For B = 3 To 0 Step -1
    X = X + 1
  Next
  Main = X * 10 + B
End Function
