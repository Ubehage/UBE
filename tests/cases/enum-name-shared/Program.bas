Dim E As Long
Enum E
  A = 3
End Enum
Enum S
  B = 5
End Enum
Type T
  A As Long
End Type

Sub S()
  WriteLine "S"
End Sub

Sub Main()
  Dim F As T
  E = 8
  F.A = 9
  S
  WriteLine A & " " & E & " " & F.A & " " & B
  Other
End Sub

Sub Other()
  Dim E As T
  E.A = 10
  WriteLine E.A
End Sub
