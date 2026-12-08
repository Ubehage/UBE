Function Main() As Long
  Dim X As Long, Y As Long
  X = 1
  Select Case X
    Case Is < 9223372036854775807 * 4
      Y = 1
  End Select
  Main = Y
End Function
