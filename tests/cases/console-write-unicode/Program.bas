Function Main() As Long
  WriteLine "caf" & ChrW$(233)
  WriteLine ChrW$(&H20AC) & " " & ChrW$(&H7FF) & ChrW$(&H800) & ChrW$(&HFFFF)
  WriteLine ChrW$(&HD83D) & ChrW$(&HDE00)
  WriteLine "lone " & ChrW$(&HD83D) & "x" & ChrW$(&HDE00) & ChrW$(&HD83D)
  WriteLine ChrW$(0) & ChrW$(127) & ChrW$(128)
End Function
