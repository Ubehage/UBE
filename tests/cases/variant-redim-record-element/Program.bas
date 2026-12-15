Option Explicit
Private Type Holder
  V As Variant
End Type
Sub Main()
  Dim H(1 To 2) As Holder
  ReDim H(2).V(3)
End Sub
