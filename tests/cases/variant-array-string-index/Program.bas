' A String as an index of the array a Variant holds is refused: a String becomes a number only when stored
' (owner, 2026-12-09); VB6 would read it as a number when the program runs.
Option Explicit
Sub Main()
  Dim V As Variant, S As String
  V = Array(10, 11, 12)
  S = "1"
  Console.WriteLine CStr(V(S))
End Sub
