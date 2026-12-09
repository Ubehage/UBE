Function Main() As Long
  Dim I As Long, X As Long
  For I = 1 To 1000
    X = PeekLong(I * 8)
    If WasError Then Main = Main + 1
  Next I
End Function
