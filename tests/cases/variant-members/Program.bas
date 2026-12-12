Option Explicit
Sub Main()
  Dim V As Variant
  On Error Resume Next
  Console.WriteLine V.Kind
  Console.WriteLine "err " & Err.Number
End Sub
