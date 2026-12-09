Function Main() As Long
  Dim S As String
  Dim Lines As Long
  Dim Total As LongLong
  Do While Not AtEnd()
    S = ReadLine()
    Lines = Lines + 1
    Total = Total + Len(S)
  Loop
  WriteLine Lines & " " & Total
End Function
