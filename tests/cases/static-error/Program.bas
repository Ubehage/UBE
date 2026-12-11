Option Explicit
Sub Fail()
  Static N As Long
  Static B As Byte
  Dim V As Long
  N = N + 1
  On Error Resume Next
  V = 300
  B = V
  Console.WriteLine "Fail " & N & " " & B & " " & Err.Number
End Sub
Sub Main()
  Fail
  Fail
End Sub
