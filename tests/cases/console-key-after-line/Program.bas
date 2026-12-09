Function Main() As Long
  Dim S As String
  Dim K As String
  S = ReadLine()
  K = InKey()
  WriteLine "[" & S & "] [" & K & "]"
  K = InKey()
  If K = "" Then Main = 1
End Function
