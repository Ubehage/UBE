Function Main() As Long
  Dim B As Byte
  Dim L As Long
  L = 300
  B = L
  WriteLine Err.Number
  WriteLine "after"
  Main = Err.Number
End Function
