Function Main() As Long
  Dim K As String
  Dim T As String
  K = ReadKey()
  T = K
  Do
    K = InKey()
    If K = "" Then Exit Do
    T = T & "," & AscW(K) & "/" & Len(K)
  Loop
  WriteLine T
  K = "kept"
  K = ReadKey()
  WriteLine Err.Number & " " & K
End Function
