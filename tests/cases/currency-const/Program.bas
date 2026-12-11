Option Explicit
'Currency constants, an Optional Currency's default, Enum members and array bounds with @ numbers (T19.6d).
'(K + 0.00001) shows the type: a Currency keeps K, a Double does not.
Const K1@ = 1.5
Const K2 As Currency = 1 / 3
Const K3 = 2.5@
Const K4 = K3 * 2
Const K5 = K3 * 1.5
Const K6 = K3 / 2
Const K7 = K3 \ 1
Const K8 = 3.5@ Mod 2
Const K9 = -K3
Const K10 = K3 + 1
Const K11 As Long = 2.5@
Const K12 As Double = 0.1@
Const K13 As Boolean = 0.0001@
Const K14 As Currency = 0.00005
Const K17 = 1.00005@
Const K19 = (0.1@ = 0.1)
Const K20 = (2.5@ > 2.49999)
Const K21 = 1.5@ & "x"
Const K23 As Currency = True
Const K24 = 0.0003@ * 0.5
Const K25 = 0.0003@ * 0.5@
Const K26 = 12345.6789@ * 98765.4321@
Const K27@ = 922337203685477.5807@
Const K28 = -K27 - 0.0001@
Const K29 = 2.5@ ^ 2
Const K31 = K3 + 0.1!
Const K32 = K3 - 1#
Const K33 As Currency = 1E-05
Const K34 As Integer = 3.5@
Const K35 As Single = 0.1@
Const K36 = 7@
Const K37 As Currency = 2147483648#
Const K38 = K1 * K3 * K1
Const K39 = 5 + K1
Const K40 = 1E+300 * 1@
Const K41 = "<" & -K27 - 0.0001@ & ">"
Const K42 = K3 And 7
Const K43 As Currency = &H7FFFFFFF
Enum E
  E1 = 1.5@
  E2 = 2.5@
End Enum

Sub Opt(Optional ByVal C As Currency = 2.5, Optional ByVal D As Currency = 1 / 3, Optional ByVal F As Currency = 2.5@)
  WriteLine "Opt " & C & " " & D & " " & F & " " & (C + 0.00001)
End Sub

Sub Main()
  Dim A(2.5@) As Long
  Dim B(3.5@) As Long
  Dim T(1.5@ To 4.5@) As Long
  WriteLine "K1 " & K1 & " " & (K1 + 0.00001): WriteLine "K2 " & K2 & " " & (K2 + 0.00001): WriteLine "K3 " & K3 & " " & (K3 + 0.00001)
  WriteLine "K4 " & K4 & " " & (K4 + 0.00001): WriteLine "K5 " & K5 & " " & (K5 + 0.00001): WriteLine "K6 " & K6 & " " & (K6 + 0.00001)
  WriteLine "K7 " & K7 & " " & (K7 + 0.00001): WriteLine "K8 " & K8: WriteLine "K9 " & K9 & " " & (K9 + 0.00001): WriteLine "K10 " & K10 & " " & (K10 + 0.00001)
  WriteLine "K11 " & K11 & " " & (K11 + 0.00001): WriteLine "K12 " & K12 & " " & (K12 + 0.00001): WriteLine "K13 " & K13: WriteLine "K14 " & K14 & " " & (K14 + 0.00001)
  WriteLine "K17 " & K17 & " " & (K17 + 0.00001): WriteLine "K19 " & K19: WriteLine "K20 " & K20: WriteLine "K21 " & K21
  WriteLine "K23 " & K23 & " " & (K23 + 0.00001): WriteLine "K24 " & K24: WriteLine "K25 " & K25 & " " & (K25 + 0.00001): WriteLine "K26 " & K26 & " " & (K26 + 0.00001)
  WriteLine "K27 " & K27: WriteLine "K28 " & K28: WriteLine "K29 " & K29: WriteLine "K31 " & K31 & " " & (K31 + 0.00001): WriteLine "K32 " & K32 & " " & (K32 + 0.00001)
  WriteLine "K33 " & K33: WriteLine "K34 " & K34 & " " & (K34 + 0.00001): WriteLine "K35 " & K35: WriteLine "K36 " & K36 & " " & (K36 + 0.00001)
  WriteLine "K37 " & K37: WriteLine "K38 " & K38 & " " & (K38 + 0.00001): WriteLine "K39 " & K39 & " " & (K39 + 0.00001): WriteLine "K40 " & K40
  WriteLine "K41 " & K41: WriteLine "K42 " & K42: WriteLine "K43 " & K43
  WriteLine "E1 " & E1 & " E2 " & E2
  WriteLine "A " & UBound(A) & " B " & UBound(B) & " T " & LBound(T) & " " & UBound(T)
  Opt
  Opt 1.25@
  Select Case 2.5@
    Case K1
      WriteLine "case K1"
    Case K3
      WriteLine "case K3"
  End Select
End Sub
