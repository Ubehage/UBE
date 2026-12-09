Function Main() As Long
  Dim S As String
  S = "kept"
  S = Mid$("abc", 1, -1)
  If Err.Number = 5 And S = "kept" Then Main = 1
End Function
