' A Public Type with a Variant member (0.0.104), used by another module: a variable, an array of them,
' a Function's record and a record parameter.
Option Explicit
Public Type Item
  Name As String
  Value As Variant
End Type

Public Shared As Item

Sub Main()
  Console.Show
  Dim Local(1 To 2) As Item
  Shared.Value = 41
  Module2.Bump Shared
  Console.WriteLine "Shared: " & Shared.Value & " " & TypeName(Shared.Value)
  Local(1) = Module2.MakeItem("one", 1.5)
  Local(2) = Local(1)
  Local(2).Value = Null
  Console.WriteLine Local(1).Name & " " & Local(1).Value & " " & TypeName(Local(1).Value) & " " & IsNull(Local(2).Value)
  Console.WriteLine "Len: " & Len(Shared) & " " & Module2.Described()
End Sub
