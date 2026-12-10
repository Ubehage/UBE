Option Explicit
Sub Main()
  Dim I As Integer, L As Long, D As Double, F As Single
  WriteLine "a " & 2 ^ -1 ^ 2
  WriteLine "b " & -2 ^ -2
  WriteLine "c " & 2 * -3 ^ 2
  WriteLine "d " & 3 ^ 2 ^ 2 & " " & 2 ^ 3 ^ 2
  WriteLine "e " & 2 ^ --1
  WriteLine "f " & 2 ^ 3 * 2
  WriteLine "g " & -3 ^ 2 + 1
  WriteLine "h " & 2 ^ 3 Mod 3
  I = 3: L = 2: F = 2
  WriteLine "i " & I ^ L * 0.1! & " " & F ^ F * 0.1!
  WriteLine "j " & 1E+200 ^ 0
  WriteLine "k " & (-8) ^ 3 & " " & (-0.5) ^ 2 & " " & 0 ^ 0.5 & " " & 1 ^ 1E+300
  WriteLine "v " & 2^3 & " " & 2^-2
  On Error Resume Next
  D = -1: D = 10 ^ 309: WriteLine "l " & Err.Number & " " & D: Err.Clear
  D = -1: D = 2 ^ 1E+300: WriteLine "m " & Err.Number & " " & D: Err.Clear
  D = -1: D = 0.5 ^ 1E+300: WriteLine "n " & Err.Number & " " & D: Err.Clear
  D = -1: D = 0 ^ 0: WriteLine "o " & Err.Number & " " & D: Err.Clear
  D = -1: D = 10 ^ -400: WriteLine "p " & Err.Number & " " & D: Err.Clear
  D = -1: D = (-2) ^ 0.5: WriteLine "q " & Err.Number & " " & D: Err.Clear
  D = -1: D = (-2) ^ 1E+300: WriteLine "r " & Err.Number & " " & D: Err.Clear
  L = -1: L = 2 ^ 40: WriteLine "t " & Err.Number & " " & L: Err.Clear
  I = -1: I = 2.5 ^ 1: WriteLine "u " & Err.Number & " " & I: Err.Clear
  D = -1: D = 2 ^ 1024: WriteLine "w " & Err.Number & " " & D: Err.Clear
  D = -1: D = 0 ^ -1: WriteLine "x " & Err.Number & " " & D: Err.Clear
End Sub
