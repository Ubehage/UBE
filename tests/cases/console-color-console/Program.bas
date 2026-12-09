Function Main() As Long
  WriteText "a"
  Console.Color 14, 1
  WriteText "b"
  Color 15, 0
  WriteLine "c"
  Console.ResetColor
  WriteLine "d"
  Color 3, 2
  Err.Clear
  Color 16, 0
  WriteLine Err.Number
  Err.Clear
  Color 1, -1
  WriteLine Err.Number
  Color 0, 15
  WriteText "e"
  ResetColor
  WriteText "f"
  Main = 1
End Function
