Function Main() As Long
  Dim X As Long
  X = 1 \ X
  If WasError Then Main = Main + 1
  X = 1 \ X
  If WasError Then Main = Main + 2
End Function
