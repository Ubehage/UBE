Attribute VB_Name = "Module2"
Option Explicit

Public Function Triple(ByVal N As Long) As Long
  Triple = N * 3
End Function

Public Function TripleAddress() As LongPtr
  TripleAddress = AddressOf Triple
End Function
