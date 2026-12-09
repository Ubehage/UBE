Function Main() As Long
  Dim S As String
  Dim N As Long
  Do While Not Console.AtEnd()
    S = Console.ReadLine()
    N = N + 1
    WriteLine N & ":" & S & ":" & Len(S)
  Loop
  S = "kept"
  Err.Clear
  S = ReadLine()
  WriteLine Err.Number & " " & S
  If AtEnd() Then Main = N
End Function
