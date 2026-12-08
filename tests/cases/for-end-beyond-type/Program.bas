Function Main() As Long
  Dim X As Long, K As Integer
  For K = 1 To 40000
    X = X + 1
  Next
  Main = X - 32760 + (K - 32767)
End Function
