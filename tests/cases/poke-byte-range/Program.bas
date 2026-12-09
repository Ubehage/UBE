Function Main() As Long
  Dim L As Long
  L = 3
  PokeByte VarPtr(L), 256
  Main = Err * 10 + L
End Function
