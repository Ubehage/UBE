' A program's own procedures named Trim and Space are used instead of UBE's (0.0.107), as in VB6.
Option Explicit
Private Function Trim(ByVal S As String) As String
  Trim = "own Trim of [" & S & "]"
End Function

Sub Main()
  Console.Show
  Dim Space As Long
  Space = 7
  Console.WriteLine Trim(" x ")
  Console.WriteLine "Space is " & Space & ", UCase$ " & UCase$("y")
End Sub
