Function Main() As Long
  Main = 7
  Main = "x"
  If Err.Number = 13 Then Main = Main + 1
End Function
