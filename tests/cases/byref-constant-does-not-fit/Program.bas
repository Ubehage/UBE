Dim G As Long
Sub S(V As Byte)
  G = 9
End Sub
Function Main() As Long
  S 300
  Main = G
End Function
