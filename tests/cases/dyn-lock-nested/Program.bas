Dim M() As Long
Dim E As Long

Sub Inner(X As Long)
  ReDim M(3)
  E = Err
End Sub

Sub Outer(X As Long)
  Inner M(2)
End Sub

Function Main() As Long
  ReDim M(100)
  Outer M(1)
  Err.Clear
  ReDim M(4)
  Main = (E * 100) + Err + UBound(M)
End Function