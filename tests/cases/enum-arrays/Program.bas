Enum E
  A = 3
  B
End Enum

Sub Main()
  Dim F(A) As E
  Dim V() As E
  ReDim V(2)
  V(1) = A + 4
  F(A) = B
  WriteLine V(1) & " " & LBound(V) & " " & UBound(V) & " " & UBound(F) & " " & F(3)
  ReDim V(B) As E
  WriteLine UBound(V)
End Sub
