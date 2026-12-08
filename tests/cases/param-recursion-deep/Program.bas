Function Depth(ByVal N As Long) As Long
  Depth = N
  Depth = Depth(N + 1)
End Function
Function Main() As Long
  If Depth(1) > 100000 Then Main = 1
End Function
