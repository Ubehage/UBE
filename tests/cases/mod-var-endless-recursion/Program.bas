Dim N As Long
Sub S()
  N = N + 1
  S
End Sub
Function Main() As Long
  S
  If N > 100000 Then Main = 1
End Function
