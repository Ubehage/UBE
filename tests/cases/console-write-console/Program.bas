Function Main() As Long
  Console.WriteLine "Hello"
  WriteText "a"
  WriteText "b"
  WriteLine ""
  WriteLine -45
  WriteLine "caf" & ChrW$(233) & " " & ChrW$(&H20AC)
  WriteLine String$(9000, "x")
  WriteText "end"
  Main = 4
End Function
