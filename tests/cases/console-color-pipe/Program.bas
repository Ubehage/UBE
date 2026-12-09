Function Main() As Long
  WriteText "a"
  Color 14, 1
  WriteLine "b"
  ResetColor
  Color 99, 0
  WriteLine Err.Number
  ResetColor
End Function
