Function Main() As Long
  Dim S As String
  Dim I As Long
  Dim T As String
  Do While Not AtEnd()
    S = ReadLine()
    T = ""
    For I = 1 To Len(S)
      T = T & " " & AscW(Mid$(S, I, 1))
    Next I
    WriteLine Len(S) & ":" & T
  Loop
End Function
