Function Main() As Long
  Dim X As Long, Y As Long
  While 9223372036854775807 * 9223372036854775807 * 9223372036854775807 > X
    Y = Y + 1
  Wend
  Main = Y
End Function
