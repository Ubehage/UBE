Option Explicit
Type Named
  S As String
End Type
Sub Main()
  Console.Show
  Dim Never As Long
  Dim S As String, T As String, B As Boolean, L As Long, D As Double, F As Single
  Dim A(0 To 1) As String
  Dim Bytes() As Byte
  Dim R As Named, Q As Named
  If Never = 1 Then
    L = Abs(L) + Sgn(L)
    L = Int(L) + Fix(L) + Round(L) + Round(L, 1)
    D = Abs(D) + Sgn(D) + Int(D) + Fix(D) + Round(D, 1) + CDbl(L) + CSng(L) + CInt(D)
    F = Abs(F) + Sgn(F) + Int(F) + Fix(F) + Round(F, 1)
    D = Sqr(D) + Exp(D) + Log(D) + Sin(D) + Cos(D) + Tan(D) + Atn(D) + D ^ 2
    D = Val(S): T = Str$(L) & Str(D) & Str(F) & Str(B)
    S = "abc": T = S & L & B
    L = Len(S) + AscW(S) + InStr(S, "b") + InStr(2, S, "c") + StrComp(S, T, vbBinaryCompare)
    T = Mid$(S, 2) & Mid$(S, 1, 1) & Left$(S, 1) & Right$(S, 1) & ChrW$(65) & String$(3, "x") & String$(3, 65) & CStr(L) & Hex$(L)
    Mid$(S, 1, 1) = "z"
    B = (S < T)
    A(0) = S: T = Join(A, ","): T = Join(A)
    Err.Description = "x": T = Err.Description
    L = CLng(S): L = S: B = S
    D = S: F = S: S = D: S = F
    Bytes = S
    R.S = S: Q = R
    Console.WriteText S: Console.WriteLine S
    S = Console.ReadLine(): B = Console.AtEnd()
    S = Console.InKey(): S = Console.ReadKey()
    Console.Color 14, 1: Console.ResetColor
  End If
  Console.WriteLine "done"
End Sub
