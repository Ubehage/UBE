Function Main() As Long
  Dim X As Long
  X = 1 \ X
  Err.Clear
  If WasError Then Main = Main + 1
  X = 1 \ X
  On Error GoTo 0
  If WasError Then Main = Main + 2
  X = 1 \ X
  Err.Number = 0
  If WasError Then Main = Main + 4
End Function
