Sub S(Optional ByVal C As Currency, Optional ByRef D As Currency)
  WriteLine "S " & C & " " & D
End Sub
Function Acc(ByVal C As Currency) As Currency
  Static Total As Currency
  Total = Total + C
  Acc = Total
End Function
Sub Main()
  Dim C As Currency, D As Currency, I As Long
  S
  S 1.5
  S D:=2.25
  S , C
  WriteLine Acc(0.1) & " " & Acc(0.2) & " " & Acc(0.3)
  For I = 1 To 10000000
    C = C + 0.0001@
  Next I
  WriteLine "sum " & C
  D = 1
  For I = 1 To 100000
    D = D * 1.0001@
  Next I
  WriteLine "product " & D
  For I = 1 To 1000000
    D = D * 1.0001@ / 1.0001@
  Next I
  WriteLine "back " & D
End Sub
