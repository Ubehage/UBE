Type TS
  S As String
End Type

Function Main() As Long
  Dim R(1) As TS
  Main = R(1).S
End Function
