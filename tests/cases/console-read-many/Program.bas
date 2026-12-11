Function Main() As Long
  Dim S As String
  Dim Lines As Long
  Dim Total As LongLong
  Do While Not Console.AtEnd()
    S = Console.ReadLine()
    Lines = Lines + 1
    Total = Total + Len(S)
  Loop
  Console.WriteLine Lines & " " & Total
End Function
