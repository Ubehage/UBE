Function Main() As Long
  Dim X As Long, Y As Long
  Do Until 9223372036854775807 * 9223372036854775807 * 9223372036854775807 > X
    Y = Y + 1
    If Y = 3 Then Exit Do
  Loop
  Main = Y
End Function
