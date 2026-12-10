Option Explicit
Const A = 0.1
Const B = A + 0.2
Const C = 1 / 3
Const P = 2 ^ 10
Const L As Long = 2.5
Const L2 As Long = 3.5
Const S As Single = 0.1
Const SD As Double = S
Const F As Single = 0.5
Const H As Double = 1
Const N = -0.5
Const T = 1 / 3 * 3
Const Q = 0.1 * 3
Const W = 7 \ 2.5
Const M = 7.5 Mod 2
Const Mixed = 1 + 0.5
Const IntDiv = 7 / 2
Const Big = 1E+300
Const Cmp = (0.1 + 0.2 = 0.3)
Const Neg = -A
Const SS As Single = 1 / 3
Const Tiny = 4.94065645841247E-324
Const DD = 0.1 + 0.2 - 0.3
Private Function Bits(ByVal D As Double) As String
  Bits = Hex$(PeekLong(VarPtr(D) + 4)) & ":" & Hex$(PeekLong(VarPtr(D)))
End Function
Sub Main()
  WriteLine "A " & A & " " & Bits(A)
  WriteLine "B " & B & " " & Bits(B) & " =0.3 " & (B = 0.3)
  WriteLine "C " & C & " " & Bits(C)
  WriteLine "P " & P
  WriteLine "L " & L & " L2 " & L2
  WriteLine "S " & S & " =0.1 " & (S = 0.1) & " " & Bits(S)
  WriteLine "SD " & SD & " " & Bits(SD)
  WriteLine "F " & F & " H " & H
  WriteLine "N " & N
  WriteLine "T " & T & " " & Bits(T)
  WriteLine "Q " & Q & " " & Bits(Q)
  WriteLine "W " & W & " M " & M
  WriteLine "Mixed " & Mixed & " IntDiv " & IntDiv
  WriteLine "Big " & Big & " Cmp " & Cmp & " Neg " & Neg
  WriteLine "SS " & SS
  WriteLine "Tiny " & Tiny & " " & Bits(Tiny)
  WriteLine "DD " & DD & " " & Bits(DD)
  Dim X As Double
  X = 0.1: X = X + 0.2
  WriteLine "run-time 0.1+0.2 " & Bits(X)
  X = 1E+308: X = X * 10 / 10
  WriteLine "run-time R " & X
End Sub
