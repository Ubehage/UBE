Function Main() As Long
  Dim L As Long
  PokeByte VarPtr(L), -1
  Main = Err * 10 + L
End Function
