' A program's own procedures named Replace and StrReverse are used instead of UBE's (0.0.135), as in VB6.
Option Explicit
Private Function Replace(ByVal S As String, ByVal A As String, ByVal B As String) As String
  Replace = "own Replace of [" & S & "]"
End Function

Sub Main()
  Console.Show
  Dim StrReverse As Long
  StrReverse = 7
  Console.WriteLine Replace("abc", "b", "x")
  Console.WriteLine "StrReverse is " & StrReverse & ", InStrRev " & InStrRev("abcb", "b")
End Sub
