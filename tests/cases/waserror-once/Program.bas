Function Main() As Long
  Dim X As Long
  X = 1 \ X
  If WasError Then Main = 1
  If WasError Then Main = 10
End Function
