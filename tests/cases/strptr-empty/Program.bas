Function Main() As Long
  Dim S As String
  Dim T As String
  T = "x"
  T = ""
  If (StrPtr(S) = 0) And (StrPtr(T) = 0) Then Main = 1
End Function
