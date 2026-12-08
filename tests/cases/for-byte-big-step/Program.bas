Function Main() As Long
  Dim X As Long, B As Byte
  B = 3
  For B = 1 To 5 Step 300
    X = X + 1
  Next
  Main = X * 10 + B
End Function
