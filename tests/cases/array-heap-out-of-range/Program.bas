Function Main() As Long
  Dim A(100000) As Long
  Dim I As Long
  I = 100001
  A(I) = 1
  Main = Err
End Function
