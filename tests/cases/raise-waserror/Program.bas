Sub S()
  Err.Raise 9
End Sub
Function Main() As Long
  S
  If WasError Then Main = 1
End Function
