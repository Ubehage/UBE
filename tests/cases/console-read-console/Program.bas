Function Main() As Long
  Dim S As String
  WriteText "Name: "
  S = ReadLine()
  WriteLine "Hello, " & S & " (" & Len(S) & ")"
  S = ReadLine()
  WriteLine "[" & S & "]"
  If AtEnd() Then WriteLine "end"
  S = "kept"
  S = ReadLine()
  Main = Err.Number
End Function
