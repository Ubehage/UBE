Function Main() As Long
  Dim S As String
  Dim L As Long
  Console.WriteLine "Hello"
  Console.WriteText "a"
  Console.WriteText "b"
  Console.WriteLine ""
  WriteLine "without the prefix"
  L = -45
  WriteLine L
  WriteLine L * 2 + 1
  WriteText True
  WriteLine (1 = 2)
  S = "joined"
  WriteLine S & " " & L
  WriteText ""
  WriteLine 9223372036854775807
  Main = 3
End Function
