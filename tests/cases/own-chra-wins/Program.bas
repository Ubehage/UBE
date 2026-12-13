' A program's own procedure named ChrA and a variable named AscA are used instead of UBE's (0.0.136).
Option Explicit
Private Function ChrA(ByVal N As Long) As String
  ChrA = "own ChrA of " & N
End Function

Sub Main()
  Console.Show
  Dim AscA As Long
  AscA = 7
  Console.WriteLine ChrA(65)
  Console.WriteLine "AscA is " & AscA & ", Chr " & Chr(66) & ", Asc " & Asc("C")
End Sub
