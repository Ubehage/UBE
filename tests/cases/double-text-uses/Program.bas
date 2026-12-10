Option Explicit
Type Holder
  S As String
  D As Double
  F As Single
End Type
Dim ModS As String
Function Half(ByVal D As Double) As String
  Half = D / 2
End Function
Function Twice(ByVal S As String) As String
  Twice = S & S
End Function
Function AsDouble(ByVal D As Double) As Double
  AsDouble = D
End Function
Function AsSingle(ByVal F As Single) As Single
  AsSingle = F
End Function
Sub Show(ByVal S As String)
  WriteLine "[" & S & "]"
End Sub
Sub Main()
  Dim D As Double
  Dim F As Single
  Dim L As Long
  Dim S As String
  Dim T(1 To 3) As String
  Dim U() As String
  Dim H As Holder
  Dim Ds(0 To 1) As Double
  D = 1.5
  F = 0.1
  L = 7
  WriteLine "D is " & D
  WriteLine D & " and " & F
  WriteLine "x" & 1 / 3
  WriteLine "x" & 1.5 * 2
  WriteLine "x" & -D & "y" & L / 2 & "z" & F * 2
  WriteLine CStr(2.5 * 2) & CStr(F) & CStr(D / 3)
  WriteLine CStr(F + F) & " " & CStr(F + 0.1) & " " & CStr(F * 3)
  S = F
  WriteLine S
  S = D * 1E+20
  WriteLine S
  S = 1 / 7
  WriteLine S
  ModS = -D / 1000000
  WriteLine ModS
  T(2) = D
  WriteLine T(2)
  ReDim U(0 To 1)
  U(1) = F / 3
  WriteLine U(1)
  H.S = 2 / 3
  WriteLine H.S
  H.D = "2"
  H.F = "-3"
  WriteLine H.D & " " & H.F
  Ds(1) = "12"
  WriteLine Ds(1) / 5
  WriteLine Half(L)
  WriteLine Half("5")
  WriteLine Twice(F)
  WriteLine AsDouble("4") / 8
  WriteLine AsSingle("1") / 3
  Show D / 4
  Show 1E+16
  Show 123456789012345#
  WriteLine D
  WriteLine F
  WriteLine 1#
  WriteLine 0.000015
  WriteLine 1E-15 * 1.5
  WriteLine (D = 1.5) & " " & (F < D)
  Err.Description = D * 2
  WriteLine Err.Description
  WriteLine Len(CStr(D)) & " " & Len(D & "")
  WriteLine Left$(D & "", 2) & Mid$(1 / 4 & "", 2)
End Sub
