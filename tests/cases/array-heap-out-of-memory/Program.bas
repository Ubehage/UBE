Function Big() As Long
  Dim A(50000000) As Long
  Big = 1
End Function
Function Main() As Long
  Dim X As Long
  X = 5
  X = Big()
  Main = Err * 10 + X
End Function
