Option Explicit
Function Milli(ByVal D As Double) As Long
  Milli = D * 1000
End Function
Sub Main()
  Dim D As Double, F As Single, L As Long, I As Integer, B As Byte, Z As Double
  D = 5
  Z = 0
  Err.Clear
  D = 1 / Z
  WriteLine "1/0 " & Err & " " & Milli(D)
  Err.Clear
  D = 0 / Z
  WriteLine "0/0 " & Err & " " & Milli(D)
  Err.Clear
  D = Z / Z
  WriteLine "z/z " & Err & " " & Milli(D)
  Z = -1
  Err.Clear
  D = Z / 0
  WriteLine "-1/0 " & Err & " " & Milli(D)
  Err.Clear
  D = 1E+308 * 10
  WriteLine "big* " & Err & " " & Milli(D)
  Z = 1E+308
  Err.Clear
  D = Z * 10
  WriteLine "big* var " & Err & " " & Milli(D)
  Err.Clear
  D = Z + Z
  WriteLine "big+ " & Err & " " & Milli(D)
  Err.Clear
  D = -Z - Z
  WriteLine "big- " & Err & " " & Milli(D)
  Z = 1E-310
  Err.Clear
  D = 1 / Z
  WriteLine "big/ " & Err & " " & Milli(D)
  F = 5
  D = 1E+39
  Err.Clear
  F = D
  WriteLine "single over " & Err & " " & Milli(F)
  D = 1E-46
  Err.Clear
  F = D
  WriteLine "single under " & Err & " " & Milli(F)
  F = 3E+38
  Err.Clear
  F = F * 10
  WriteLine "single* " & Err & " " & Milli(F / 1E+35)
  L = 5
  D = 2147483647.5
  Err.Clear
  L = D
  WriteLine "long over " & Err & " " & L
  D = 2147483646.5
  Err.Clear
  L = D
  WriteLine "long near " & Err & " " & L
  I = 5
  D = 32767.5
  Err.Clear
  I = D
  WriteLine "int over " & Err & " " & I
  B = 5
  D = -0.5
  Err.Clear
  B = D
  WriteLine "byte -0.5 " & Err & " " & B
  B = 5
  D = -0.6
  Err.Clear
  B = D
  WriteLine "byte -0.6 " & Err & " " & B
  L = 5
  D = 1E+20
  Err.Clear
  L = D \ 1
  WriteLine "intdiv big " & Err & " " & L
  Z = 0
  Err.Clear
  L = 7.5 \ Z
  WriteLine "intdiv 0 " & Err & " " & L
  Z = 0.4
  Err.Clear
  L = 7 \ Z
  WriteLine "intdiv 0.4 " & Err & " " & L
  Err.Clear
  L = 7 Mod Z
  WriteLine "mod 0.4 " & Err & " " & L
  L = 2147483647
  D = 5
  Err.Clear
  D = L * L
  WriteLine "whole " & Err & " " & (D > 4.6E+18)
  Err.Clear
  D = 5
  Err.Clear
  D = L * L * L
  WriteLine "whole too big " & Err & " " & Milli(D)
  Err.Clear
  L = Milli(1E+300)
  WriteLine "argument " & Err & " " & L
  WriteLine "after " & Err
End Sub
