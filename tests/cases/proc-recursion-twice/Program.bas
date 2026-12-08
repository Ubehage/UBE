Function Deep() As Long
  Deep = Deep() + 1
End Function
Function Main() As Long
  If Deep() > 10000 Then Main = Main + 1
  If Deep() > 10000 Then Main = Main + 1
End Function
