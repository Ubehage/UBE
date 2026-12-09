Function F() As Long
  Err.Raise 7
  F = 1
End Function
Function Main() As Long
  If F() = 0 Then Main = 1 Else Main = 2
End Function
