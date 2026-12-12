Attribute VB_Name = "Module1"
Option Explicit
Sub Main()
  Console.Show
  Dim V
  V = Twice(21)
  Console.WriteLine TypeName(V) & " " & TypeName(Shared)
  Fill V
  Console.WriteLine TypeName(V)
  Shared = V
  Console.WriteLine TypeName(Shared)
End Sub
