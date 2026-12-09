Sub Fails()
  Dim X As Long
  X = 1 \ X
End Sub
Function Main() As Long
  Fails
  If WasError Then Main = 1
End Function
