Attribute VB_Name = "Module1"
Option Explicit
Public Enum Color
  Red
  Green
  Blue = 5
  Cyan
  Neg = -3
  AfterNeg
  Big = 2147483647
End Enum
Private Enum Other
  OA = Red + 10
  OB = OA * 2
  OC = &HFF
  OD
  OE = OD \ 2 Mod 7
  OF = &H80000000
  OG = 40000
End Enum
Const K As Long = Blue * 100
Enum FromConst
  FC = K + 1
End Enum
Public Type R
  E As Color
  L As Long
End Type

Function Pick(ByVal X As Color) As Color
  Pick = X + 1
End Function

Sub TakeLong(L As Long)
  L = L + 100
End Sub

Sub TakeColor(C As Color)
  C = C + 1000
End Sub

Function Main() As Long
  Dim C As Color
  Dim T As R
  Dim L As Long
  WriteLine Red & " " & Green & " " & Blue & " " & Cyan & " " & Neg & " " & AfterNeg & " " & Big
  WriteLine OA & " " & OB & " " & OC & " " & OD & " " & OE & " " & OF & " " & OG
  WriteLine FC & " " & K
  WriteLine Color.Blue & " " & Module1.Cyan & " " & Module1.Color.Neg & " " & Other.OB
  C = 99
  WriteLine C
  C = Big
  C = C + 1
  WriteLine Err.Number & " " & C
  WriteLine Len(C) & " " & LenB(T) & " " & Len(T)
  WriteLine Pick(Blue) & " " & Pick(1234)
  C = Blue
  TakeLong C
  WriteLine C
  L = 5
  TakeColor L
  WriteLine L
  T.E = Cyan
  WriteLine T.E
  Select Case C
    Case Blue + 100
      WriteLine "select ok"
    Case Else
      WriteLine "select else"
  End Select
  WriteLine Blue Or Green
End Function
