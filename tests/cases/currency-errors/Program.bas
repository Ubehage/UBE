Option Explicit
Function Pass(ByVal C As Currency) As Long
  Pass = 1
End Function
Sub Main()
  Dim C As Currency, D As Currency, X As Double, F As Single, L As Long, I As Integer, B As Byte, LL As LongLong
  C = 7: X = 922337203685478#: Err.Clear: C = X: WriteLine "922337203685478# " & Err & " " & C
  X = 1E+300: Err.Clear: C = X: WriteLine "1E+300 " & Err & " " & C
  X = -1E+300: Err.Clear: C = X: WriteLine "-1E+300 " & Err & " " & C
  X = 1E+15: Err.Clear: C = X: WriteLine "1E+15 " & Err & " " & C
  F = 1E+30: Err.Clear: C = F: WriteLine "single 1E+30 " & Err & " " & C
  X = 922337203685477.5#: Err.Clear: C = X: WriteLine "922337203685477.5# " & Err & " " & C
  C = 900000000000000@: Err.Clear: C = C + C: WriteLine "C+C " & Err & " " & C
  Err.Clear: C = -C - C: WriteLine "-C-C " & Err & " " & C
  Err.Clear: D = C * 2: WriteLine "C*2 " & Err & " " & D
  L = 2000000000: D = 2000000000: Err.Clear: C = L * D: WriteLine "L*C " & Err & " " & C
  C = 1: D = 0: X = 5: Err.Clear: X = C / D: WriteLine "1/0 " & Err & " " & X
  C = 0: Err.Clear: X = C / D: WriteLine "0/0 " & Err & " " & X
  C = 7: Err.Clear: L = C \ D: WriteLine "7\0 " & Err & " " & L
  C = 0.4: L = 3: Err.Clear: L = 7 Mod C: WriteLine "7 Mod 0.4 " & Err & " " & L
  C = 40000: I = 5: Err.Clear: I = C: WriteLine "I=40000 " & Err & " " & I
  C = 255.5: B = 5: Err.Clear: B = C: WriteLine "B=255.5 " & Err & " " & B
  C = 254.5: Err.Clear: B = C: WriteLine "B=254.5 " & Err & " " & B
  C = -0.5: Err.Clear: B = C: WriteLine "B=-0.5 " & Err & " " & B
  C = -0.5001: B = 5: Err.Clear: B = C: WriteLine "B=-0.5001 " & Err & " " & B
  C = 2147483647.5@: L = 5: Err.Clear: L = C: WriteLine "L=2147483647.5 " & Err & " " & L
  C = -922337203685477.5807@ - 0.0001@: Err.Clear: C = -C: WriteLine "-min " & Err & " " & C
  C = 7: LL = 922337203685477: Err.Clear: C = LL: WriteLine "LL fits " & Err & " " & C
  LL = 922337203685478: Err.Clear: C = LL: WriteLine "LL too big " & Err & " " & C
  LL = -922337203685478: C = 7: Err.Clear: C = LL: WriteLine "LL too small " & Err & " " & C
  Err.Clear: L = Pass(LL): WriteLine "argument " & Err & " " & L
  C = 1000000000000@: D = 1000000000000@: Err.Clear: C = C * D: WriteLine "big product " & Err & " " & C
  C = -30370004.9997@: Err.Clear: C = C * C: WriteLine "large product " & Err & " " & C
  C = 7: Err.Clear: C = 1E+15 - 1E+15 + C: WriteLine "fine " & Err & " " & C
  WriteLine "after " & Err
End Sub
