Function Main() As Long
  Dim S As String
  S = ReadLine()
  WriteLine Len(S) & " " & AscW(Mid$(S, 2, 1))
  S = ReadLine()
  WriteLine Len(S) & " " & AscW(Right$(S, 1))
  S = ReadLine()
  WriteLine Len(S)
End Function
