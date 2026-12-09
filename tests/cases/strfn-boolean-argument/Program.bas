Function Main() As Long
  Dim S As String
  S = Left$("abc", True)
  If Err.Number = 5 Then Main = 1
End Function
