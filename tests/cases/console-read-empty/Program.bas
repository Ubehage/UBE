Function Main() As Long
  Dim S As String
  S = "kept"
  S = ReadLine()
  If Err.Number = 62 And S = "kept" And AtEnd() Then Main = 1
End Function
